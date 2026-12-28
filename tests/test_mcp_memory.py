import base64
import json
import sqlite3
import subprocess
import sys
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]
MEMORY_TOOL = PROJECT_ROOT / "tools" / "mcp_memory.py"


class ProjectMemoryTests(unittest.TestCase):
    def setUp(self):
        self.temporary_directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary_directory.cleanup)
        self.root = Path(self.temporary_directory.name) / "project"
        self.root.mkdir()
        self.database = self.root / ".github" / "mcp" / "project_memory.sqlite3"
        self.run_cli("init")

    def run_cli(self, *arguments):
        return subprocess.run(
            [
                sys.executable,
                str(MEMORY_TOOL),
                "--db",
                str(self.database),
                "--project-root",
                str(self.root),
                *arguments,
            ],
            capture_output=True,
            text=True,
            encoding="utf-8",
            timeout=30,
            check=False,
        )

    def add_task(self, record_id, title, *, parent_id=None, supersedes_id=None):
        details = {
            "owner": "Test owner",
            "objective": title,
            "scope": title,
            "dependencies": [],
            "acceptance_criteria": ["Task record is accepted"],
            "evidence": ["Test output"],
            "reviewer": "Test reviewer",
            "resources": [],
        }
        arguments = [
            "add",
            "TASK_REGISTRY",
            "--id",
            record_id,
            "--state",
            "RECEBIDA",
            "--title",
            title,
            "--details",
            json.dumps(details, ensure_ascii=False),
            "--source-ref",
            "test/request.md",
            "--actor",
            "Helena Prado",
        ]
        if parent_id:
            arguments.extend(["--parent-id", parent_id])
        if supersedes_id:
            arguments.extend(["--supersedes-id", supersedes_id])
        return self.run_cli(*arguments)

    def add_learning(self, record_id="learn-1"):
        return self.run_cli(
            "add",
            "AGENT_LEARNINGS",
            "--id",
            record_id,
            "--state",
            "RECORDED",
            "--title",
            "Test learning",
            "--details",
            '{"finding":"verified"}',
            "--source-ref",
            "test/source.py",
            "--actor",
            "Lucas Santos",
        )

    def capture_baseline(self):
        return self.run_cli(
            "capture-baseline",
            "--id",
            "baseline-test",
            "--title",
            "Temporary test baseline",
            "--approval-ref",
            "test-only authorization",
            "--include",
            "scripts/**/*.gd",
        )

    def test_exact_duplicate_task_request_is_rejected(self):
        first = self.add_task("task-first", "Build village guard interaction")
        duplicate = self.add_task("task-second", "Build village guard interaction")
        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertNotEqual(duplicate.returncode, 0)
        self.assertIn("request key", duplicate.stderr)

    def test_improvement_is_linked_to_original_task(self):
        original = self.add_task("task-original", "Implement guard quest")
        improvement = self.add_task(
            "task-improvement",
            "Improve guard quest prompt",
            parent_id="task-original",
        )
        self.assertEqual(original.returncode, 0, original.stderr)
        self.assertEqual(improvement.returncode, 0, improvement.stderr)
        record = json.loads(improvement.stdout)
        self.assertEqual(record["parent_id"], "task-original")

    def test_task_completion_is_reserved_for_helena(self):
        result = self.run_cli(
            "add",
            "TASK_REGISTRY",
            "--id",
            "task-unapproved-completion",
            "--state",
            "CONCLUÍDA",
            "--title",
            "Complete task",
            "--details",
            json.dumps(
                {
                    "owner": "Lucas Santos",
                    "objective": "Complete task",
                    "scope": "Test",
                    "dependencies": [],
                    "acceptance_criteria": ["Pass"],
                    "evidence": ["Output"],
                    "reviewer": "Patricia Souza",
                    "resources": [],
                }
            ),
            "--source-ref",
            "test/request.md",
            "--actor",
            "Lucas Santos",
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Only Helena Prado", result.stderr)

    def test_task_ready_fields_are_required(self):
        result = self.run_cli(
            "add",
            "TASK_REGISTRY",
            "--id",
            "task-incomplete",
            "--state",
            "RECEBIDA",
            "--title",
            "Incomplete task brief",
            "--details",
            '{"objective":"Only objective"}',
            "--source-ref",
            "test/request.md",
            "--actor",
            "Helena Prado",
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("missing required fields", result.stderr)

    def test_approved_decision_requires_human_reference_and_rationale(self):
        base_arguments = [
            "add",
            "APPROVED_DECISIONS",
            "--id",
            "decision-test",
            "--state",
            "APROVADA",
            "--title",
            "Test approved decision",
            "--source-ref",
            "test/director-message.md",
            "--actor",
            "Helena Prado",
        ]
        missing_reference = self.run_cli(
            *base_arguments, "--details", '{"justification":"reason","version":"1"}'
        )
        self.assertNotEqual(missing_reference.returncode, 0)
        self.assertIn("approval_ref", missing_reference.stderr)

        missing_rationale = self.run_cli(
            *base_arguments,
            "--details",
            "{}",
            "--approval-ref",
            "test-director-approval",
        )
        self.assertNotEqual(missing_rationale.returncode, 0)
        self.assertIn("justification and version", missing_rationale.stderr)

        complete = self.run_cli(
            *base_arguments,
            "--details",
            '{"justification":"Approved in test","version":"1"}',
            "--approval-ref",
            "test-director-approval",
        )
        self.assertEqual(complete.returncode, 0, complete.stderr)

    def test_protected_baseline_detects_changes_and_memory_rows_are_immutable(self):
        source = self.root / "scripts" / "sample.gd"
        source.parent.mkdir()
        source.write_text("extends Node\n", encoding="utf-8")
        captured = self.capture_baseline()
        self.assertEqual(captured.returncode, 0, captured.stderr)
        verified = self.run_cli("verify-baseline")
        self.assertEqual(verified.returncode, 0, verified.stderr)

        source.write_text("extends Node\n# unauthorized change\n", encoding="utf-8")
        changed = self.run_cli("verify-baseline")
        self.assertEqual(changed.returncode, 1)
        self.assertIn('"verified": false', changed.stdout)

        connection = sqlite3.connect(self.database)
        with self.assertRaises(sqlite3.IntegrityError):
            connection.execute(
                "UPDATE records SET title = 'rewritten' "
                "WHERE register = 'PROTECTED_BASELINE'"
            )
        connection.rollback()
        connection.close()

    def test_memory_persists_between_separate_processes(self):
        added = self.add_learning()
        self.assertEqual(added.returncode, 0, added.stderr)
        listed = self.run_cli("list", "AGENT_LEARNINGS")
        self.assertEqual(listed.returncode, 0, listed.stderr)
        self.assertEqual(json.loads(listed.stdout)[0]["id"], "learn-1")

    def test_base64_details_argument_preserves_json_for_powershell(self):
        details = base64.b64encode(
            '{"finding":"PowerShell-safe JSON"}'.encode("utf-8")
        ).decode("ascii")
        result = self.run_cli(
            "add",
            "AGENT_LEARNINGS",
            "--id",
            "learning-base64",
            "--state",
            "RECORDED",
            "--title",
            "Base64 argument",
            "--details-base64",
            details,
            "--source-ref",
            "test/source.py",
            "--actor",
            "Lucas Santos",
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout)["details"]["finding"], "PowerShell-safe JSON")

    def test_concurrent_duplicate_writes_do_not_overwrite(self):
        with ThreadPoolExecutor(max_workers=2) as executor:
            results = list(
                executor.map(
                    lambda record_id: self.add_task(
                        record_id, "Concurrent shared memory update"
                    ),
                    ("concurrent-a", "concurrent-b"),
                )
            )
        self.assertEqual(sum(result.returncode == 0 for result in results), 1)
        records = json.loads(self.run_cli("list", "TASK_REGISTRY").stdout)
        self.assertEqual(len(records), 1)

    def test_unrelated_memory_write_leaves_protected_project_file_unchanged(self):
        source = self.root / "scripts" / "gameplay.gd"
        source.parent.mkdir()
        original = "extends Node\nfunc existing_feature():\n\treturn true\n"
        source.write_text(original, encoding="utf-8")
        captured = self.capture_baseline()
        self.assertEqual(captured.returncode, 0, captured.stderr)

        learning = self.add_learning()
        verified = self.run_cli("verify-baseline")
        self.assertEqual(learning.returncode, 0, learning.stderr)
        self.assertEqual(verified.returncode, 0, verified.stderr)
        self.assertEqual(source.read_text(encoding="utf-8"), original)

    def test_backup_restore_creates_verified_copy_and_preserves_history(self):
        first = self.add_task("task-before-backup", "Task before backup")
        self.assertEqual(first.returncode, 0, first.stderr)
        backup = self.root / "backup.sqlite3"
        backed_up = self.run_cli("backup", str(backup))
        self.assertEqual(backed_up.returncode, 0, backed_up.stderr)

        later = self.add_task("task-after-backup", "Task after backup")
        self.assertEqual(later.returncode, 0, later.stderr)
        restored = self.root / "restored.sqlite3"
        restore_result = self.run_cli("restore", str(backup), "--to", str(restored))
        self.assertEqual(restore_result.returncode, 0, restore_result.stderr)

        restored_list = subprocess.run(
            [
                sys.executable,
                str(MEMORY_TOOL),
                "--db",
                str(restored),
                "--project-root",
                str(self.root),
                "list",
                "TASK_REGISTRY",
            ],
            capture_output=True,
            text=True,
            encoding="utf-8",
            timeout=30,
            check=False,
        )
        self.assertEqual(restored_list.returncode, 0, restored_list.stderr)
        self.assertEqual(
            [item["id"] for item in json.loads(restored_list.stdout)],
            ["task-before-backup"],
        )

    def test_all_24_agent_prompts_and_shared_config_contain_mcp_rules(self):
        agent_files = sorted((PROJECT_ROOT / ".github" / "agents").glob("*.agent.md"))
        self.assertEqual(len(agent_files), 24)
        for prompt_file in agent_files:
            content = prompt_file.read_text(encoding="utf-8")
            with self.subTest(agent=prompt_file.name):
                self.assertIn("MCP", content)
                self.assertIn(".github/mcp/project_memory.sqlite3", content)
                self.assertIn("tools/mcp_memory.py", content)
                self.assertIn("Você é ", content)

        shared = (PROJECT_ROOT / ".github" / "copilot-instructions.md").read_text(
            encoding="utf-8"
        )
        master = (PROJECT_ROOT / "PROMPT_UNICO_ESTUDIO_JOGOS_V1.2.md").read_text(
            encoding="utf-8"
        )
        readme = (PROJECT_ROOT / "README.md").read_text(encoding="utf-8")
        self.assertIn(".github/mcp/project_memory.sqlite3", shared)
        self.assertIn("MEMORIA CENTRAL DO PROJETO (MCP)", master)
        self.assertIn("24 perfis especializados", master)
        self.assertIn("E. OS 23 PERFIS", master)
        self.assertIn("23. Agente 24", master)
        self.assertIn("Equipe de 24 Agentes", readme)
        agent24 = (
            PROJECT_ROOT
            / ".github"
            / "agents"
            / "agente-24-ferramentas-integracoes.agent.md"
        ).read_text(encoding="utf-8")
        for section in (
            "1. HIERARQUIA E AUTORIDADE",
            "3. PESQUISA NO GITHUB",
            "5. AUDITORIA DE LICENÇAS",
            "6. AUDITORIA DE SEGURANÇA",
            "7. AMBIENTE ISOLADO DE TESTES",
            "10. INSTALAÇÃO DE FERRAMENTAS",
            "12. INTEGRAÇÃO COM O MCP",
            "17. REGRA MÁXIMA DO AGENTE 24",
        ):
            with self.subTest(section=section):
                self.assertIn(section, agent24)


if __name__ == "__main__":
    unittest.main()
