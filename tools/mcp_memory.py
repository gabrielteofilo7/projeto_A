#!/usr/bin/env python3
"""Append-only project memory for the studio agents (MCP: Memoria Central do Projeto)."""

from __future__ import annotations

import argparse
import base64
import binascii
import datetime as dt
import hashlib
import json
import re
import sqlite3
import sys
import unicodedata
import uuid
from contextlib import closing
from pathlib import Path
from typing import Any


PROJECT_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_DB = PROJECT_ROOT / ".github" / "mcp" / "project_memory.sqlite3"
REGISTERS = (
    "PROJECT_STATE",
    "APPROVED_DECISIONS",
    "TASK_REGISTRY",
    "DELIVERABLES_REGISTRY",
    "CHANGE_HISTORY",
    "AGENT_LEARNINGS",
    "PROTECTED_BASELINE",
)
TASK_STATES = (
    "RECEBIDA",
    "ESCLARECIMENTO",
    "PRONTA",
    "EM_EXECUÇÃO",
    "BLOQUEADA",
    "EM_REVISÃO",
    "CONCLUÍDA",
    "CANCELADA",
    "SUPERADA",
    "REABERTA",
)
TASK_REQUIRED_FIELDS = {
    "owner",
    "objective",
    "scope",
    "dependencies",
    "acceptance_criteria",
    "evidence",
    "reviewer",
    "resources",
}
SCHEMA_VERSION = 1


SCHEMA = """
CREATE TABLE IF NOT EXISTS schema_meta (
    version INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS records (
    register TEXT NOT NULL CHECK (register IN (
        'PROJECT_STATE', 'APPROVED_DECISIONS', 'TASK_REGISTRY',
        'DELIVERABLES_REGISTRY', 'CHANGE_HISTORY', 'AGENT_LEARNINGS',
        'PROTECTED_BASELINE'
    )),
    id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    state TEXT NOT NULL,
    title TEXT NOT NULL,
    details_json TEXT NOT NULL CHECK (json_valid(details_json)),
    source_ref TEXT NOT NULL,
    actor TEXT NOT NULL,
    parent_id TEXT,
    supersedes_id TEXT,
    approval_ref TEXT,
    request_key TEXT,
    PRIMARY KEY (register, id),
    FOREIGN KEY (register, supersedes_id)
        REFERENCES records(register, id)
);

CREATE UNIQUE INDEX IF NOT EXISTS unique_root_task_request
    ON records(request_key)
    WHERE register = 'TASK_REGISTRY'
      AND request_key IS NOT NULL
      AND supersedes_id IS NULL;

CREATE INDEX IF NOT EXISTS records_created_at
    ON records(register, created_at);

CREATE TABLE IF NOT EXISTS memory_events (
    id TEXT PRIMARY KEY,
    occurred_at TEXT NOT NULL,
    actor TEXT NOT NULL,
    action TEXT NOT NULL,
    register TEXT NOT NULL,
    record_id TEXT NOT NULL,
    payload_json TEXT NOT NULL CHECK (json_valid(payload_json)),
    FOREIGN KEY (register, record_id)
        REFERENCES records(register, id)
);

CREATE TRIGGER IF NOT EXISTS records_are_append_only_update
BEFORE UPDATE ON records
BEGIN
    SELECT RAISE(ABORT, 'MCP records are append-only; append a linked revision');
END;

CREATE TRIGGER IF NOT EXISTS records_are_append_only_delete
BEFORE DELETE ON records
BEGIN
    SELECT RAISE(ABORT, 'MCP records are append-only; deletion is prohibited');
END;

CREATE TRIGGER IF NOT EXISTS events_are_append_only_update
BEFORE UPDATE ON memory_events
BEGIN
    SELECT RAISE(ABORT, 'MCP history is append-only');
END;

CREATE TRIGGER IF NOT EXISTS events_are_append_only_delete
BEFORE DELETE ON memory_events
BEGIN
    SELECT RAISE(ABORT, 'MCP history is append-only');
END;
"""


def _now() -> str:
    return dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds")


def _json_text(value: Any) -> str:
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def _normalize_request(title: str) -> str:
    normalized = unicodedata.normalize("NFKC", title).casefold()
    return re.sub(r"[^\w]+", " ", normalized, flags=re.UNICODE).strip()


def _connect(db_path: Path) -> sqlite3.Connection:
    if not db_path.is_file():
        raise FileNotFoundError(
            f"MCP database not found at {db_path}. Initialize it with the 'init' command."
        )
    connection = sqlite3.connect(db_path, timeout=10.0)
    connection.row_factory = sqlite3.Row
    connection.execute("PRAGMA foreign_keys = ON")
    connection.execute("PRAGMA busy_timeout = 10000")
    return connection


def _record_dict(row: sqlite3.Row) -> dict[str, Any]:
    result = dict(row)
    result["details"] = json.loads(result.pop("details_json"))
    return result


def _emit(value: Any) -> None:
    print(json.dumps(value, ensure_ascii=False, indent=2))


def _append_record(
    connection: sqlite3.Connection,
    record: dict[str, Any],
    *,
    allow_protected_baseline: bool = False,
) -> None:
    if (
        record["register"] in {"PROJECT_STATE", "TASK_REGISTRY"}
        and record["actor"].casefold() != "helena prado"
    ):
        raise ValueError(f"Only Helena Prado may update {record['register']}.")
    if record["register"] == "TASK_REGISTRY":
        if record["state"] not in TASK_STATES:
            raise ValueError(f"Unsupported task state: {record['state']}")
        details = json.loads(record["details_json"])
        missing_fields = sorted(TASK_REQUIRED_FIELDS - details.keys())
        if missing_fields:
            raise ValueError(
                "Task details are missing required fields: "
                + ", ".join(missing_fields)
            )
        if (
            record["state"] == "CONCLUÍDA"
            and record["actor"].casefold() != "helena prado"
        ):
            raise ValueError("Only Helena Prado may register a task as CONCLUÍDA.")
        if record["parent_id"] and connection.execute(
            "SELECT 1 FROM records WHERE register = 'TASK_REGISTRY' AND id = ?",
            (record["parent_id"],),
        ).fetchone() is None:
            raise ValueError(f"Parent task does not exist: {record['parent_id']}")
    elif record["register"] == "APPROVED_DECISIONS":
        if record["actor"].casefold() != "helena prado":
            raise ValueError("Only Helena Prado may register approved decisions.")
        if record["state"] == "APROVADA" and not record["approval_ref"]:
            raise ValueError("An approved decision requires an approval_ref.")
        if record["state"] == "APROVADA":
            details = json.loads(record["details_json"])
            if not details.get("justification") or not details.get("version"):
                raise ValueError(
                    "An approved decision requires justification and version."
                )
    elif record["register"] == "PROTECTED_BASELINE":
        if not allow_protected_baseline:
            raise ValueError("Use capture-baseline to create protected baseline records.")
        if record["actor"].casefold() != "helena prado" or not record["approval_ref"]:
            raise ValueError("A protected baseline requires Helena and an approval reference.")

    if record["supersedes_id"]:
        previous = connection.execute(
            "SELECT request_key FROM records WHERE register = ? AND id = ?",
            (record["register"], record["supersedes_id"]),
        ).fetchone()
        if previous is None:
            raise ValueError(
                f"Record to supersede does not exist: {record['supersedes_id']}"
            )
        if connection.execute(
            "SELECT 1 FROM records WHERE register = ? AND supersedes_id = ?",
            (record["register"], record["supersedes_id"]),
        ).fetchone():
            raise ValueError("That record already has a revision; do not create a fork.")
        if (
            record["register"] == "TASK_REGISTRY"
            and previous["request_key"] != record["request_key"]
        ):
            raise ValueError("A task revision must keep the original request key.")

    connection.execute(
        """
        INSERT INTO records (
            register, id, created_at, state, title, details_json, source_ref,
            actor, parent_id, supersedes_id, approval_ref, request_key
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        (
            record["register"],
            record["id"],
            record["created_at"],
            record["state"],
            record["title"],
            record["details_json"],
            record["source_ref"],
            record["actor"],
            record["parent_id"],
            record["supersedes_id"],
            record["approval_ref"],
            record["request_key"],
        ),
    )
    connection.execute(
        """
        INSERT INTO memory_events (
            id, occurred_at, actor, action, register, record_id, payload_json
        ) VALUES (?, ?, ?, 'RECORD_APPENDED', ?, ?, ?)
        """,
        (
            str(uuid.uuid4()),
            record["created_at"],
            record["actor"],
            record["register"],
            record["id"],
            _json_text(record),
        ),
    )


def command_init(args: argparse.Namespace) -> None:
    args.db.parent.mkdir(parents=True, exist_ok=True)
    connection = sqlite3.connect(args.db, timeout=10.0)
    try:
        connection.execute("PRAGMA journal_mode = WAL")
        connection.execute("PRAGMA foreign_keys = ON")
        connection.executescript(SCHEMA)
        versions = connection.execute("SELECT version FROM schema_meta").fetchall()
        if not versions:
            connection.execute(
                "INSERT INTO schema_meta(version) VALUES (?)", (SCHEMA_VERSION,)
            )
        elif any(row[0] > SCHEMA_VERSION for row in versions):
            raise ValueError("This MCP tool is older than the database schema.")
        elif any(row[0] != SCHEMA_VERSION for row in versions):
            raise ValueError("Unsupported MCP database schema version.")
        connection.commit()
    finally:
        connection.close()
    _emit({"database": str(args.db), "schema_version": SCHEMA_VERSION, "initialized": True})


def command_status(args: argparse.Namespace) -> None:
    with closing(_connect(args.db)) as connection:
        counts = {
            register: connection.execute(
                "SELECT COUNT(*) FROM records WHERE register = ?", (register,)
            ).fetchone()[0]
            for register in REGISTERS
        }
        event_count = connection.execute(
            "SELECT COUNT(*) FROM memory_events"
        ).fetchone()[0]
    _emit({"database": str(args.db), "records": counts, "events": event_count})


def command_list(args: argparse.Namespace) -> None:
    with closing(_connect(args.db)) as connection:
        rows = connection.execute(
            """
            SELECT * FROM records WHERE register = ?
            ORDER BY created_at DESC, rowid DESC LIMIT ?
            """,
            (args.register, args.limit),
        ).fetchall()
    _emit([_record_dict(row) for row in rows])


def command_get(args: argparse.Namespace) -> None:
    with closing(_connect(args.db)) as connection:
        row = connection.execute(
            "SELECT * FROM records WHERE register = ? AND id = ?",
            (args.register, args.id),
        ).fetchone()
    if row is None:
        raise ValueError(f"Memory record not found: {args.register}/{args.id}")
    _emit(_record_dict(row))


def command_search(args: argparse.Namespace) -> None:
    registers = [args.register] if args.register else REGISTERS
    query = args.query.casefold()
    matches: list[dict[str, Any]] = []
    with closing(_connect(args.db)) as connection:
        for register in registers:
            rows = connection.execute(
                "SELECT * FROM records WHERE register = ? ORDER BY created_at DESC",
                (register,),
            ).fetchall()
            for row in rows:
                record = _record_dict(row)
                searchable = f"{record['title']} {_json_text(record['details'])}".casefold()
                if query in searchable:
                    matches.append(record)
                    if len(matches) >= args.limit:
                        break
            if len(matches) >= args.limit:
                break
    _emit(matches)


def command_add(args: argparse.Namespace) -> None:
    if args.details_base64:
        try:
            details_text = base64.b64decode(
                args.details_base64, validate=True
            ).decode("utf-8")
        except (binascii.Error, UnicodeDecodeError) as error:
            raise ValueError("--details-base64 must contain UTF-8 JSON encoded as Base64.") from error
    else:
        details_text = args.details
    details = json.loads(details_text)
    if not isinstance(details, dict):
        raise ValueError("--details must decode to a JSON object.")
    if not args.id.strip() or not args.title.strip() or not args.source_ref.strip():
        raise ValueError("id, title, and source_ref must be non-empty.")
    request_key = args.request_key
    if args.register == "TASK_REGISTRY":
        request_key = _normalize_request(request_key or args.title)
        if not request_key:
            raise ValueError("A task needs a non-empty request key or title.")
    record = {
        "register": args.register,
        "id": args.id.strip(),
        "created_at": _now(),
        "state": args.state.strip(),
        "title": args.title.strip(),
        "details_json": _json_text(details),
        "source_ref": args.source_ref.strip(),
        "actor": args.actor.strip(),
        "parent_id": args.parent_id,
        "supersedes_id": args.supersedes_id,
        "approval_ref": args.approval_ref,
        "request_key": request_key,
    }
    with closing(_connect(args.db)) as connection:
        connection.execute("BEGIN IMMEDIATE")
        try:
            _append_record(connection, record)
            connection.commit()
        except sqlite3.IntegrityError as error:
            connection.rollback()
            raise ValueError(
                f"Record was not written (duplicate ID or request key): {error}"
            ) from error
        except ValueError:
            connection.rollback()
            raise
    record["details"] = details
    record.pop("details_json")
    _emit(record)


def _safe_project_path(root: Path, relative_path: str) -> Path:
    candidate = (root / relative_path).resolve()
    try:
        candidate.relative_to(root.resolve())
    except ValueError as error:
        raise ValueError(f"Path is outside the project root: {relative_path}") from error
    return candidate


def _sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def command_capture_baseline(args: argparse.Namespace) -> None:
    if not args.approval_ref.strip():
        raise ValueError("Capturing a protected baseline requires --approval-ref.")
    if args.actor.casefold() != "helena prado":
        raise ValueError("Only Helena Prado may capture an official protected baseline.")
    root = args.project_root.resolve()
    files: dict[str, str] = {}
    for pattern in args.include:
        if Path(pattern).is_absolute() or ".." in Path(pattern).parts:
            raise ValueError(f"Baseline pattern must stay inside the project: {pattern}")
        for match in root.glob(pattern):
            if not match.is_file():
                continue
            resolved = _safe_project_path(root, str(match.relative_to(root)))
            relative = resolved.relative_to(root).as_posix()
            files[relative] = _sha256(resolved)
    if not files:
        raise ValueError("No files matched the requested baseline patterns.")

    record = {
        "register": "PROTECTED_BASELINE",
        "id": args.id,
        "created_at": _now(),
        "state": "PROTECTED",
        "title": args.title,
        "details_json": _json_text(
            {"files": [{"path": name, "sha256": value} for name, value in sorted(files.items())]}
        ),
        "source_ref": args.approval_ref.strip(),
        "actor": args.actor.strip(),
        "parent_id": None,
        "supersedes_id": None,
        "approval_ref": args.approval_ref.strip(),
        "request_key": None,
    }
    with closing(_connect(args.db)) as connection:
        connection.execute("BEGIN IMMEDIATE")
        try:
            previous = connection.execute(
                """
                SELECT id FROM records
                WHERE register = 'PROTECTED_BASELINE'
                ORDER BY created_at DESC, rowid DESC LIMIT 1
                """
            ).fetchone()
            if previous:
                record["supersedes_id"] = previous["id"]
            _append_record(connection, record, allow_protected_baseline=True)
            connection.commit()
        except sqlite3.IntegrityError as error:
            connection.rollback()
            raise ValueError(f"Baseline was not written: {error}") from error
        except ValueError:
            connection.rollback()
            raise
    _emit(_record_dict_from_memory(record))


def _record_dict_from_memory(record: dict[str, Any]) -> dict[str, Any]:
    result = dict(record)
    result["details"] = json.loads(result.pop("details_json"))
    return result


def command_verify_baseline(args: argparse.Namespace) -> int:
    with closing(_connect(args.db)) as connection:
        row = connection.execute(
            """
            SELECT * FROM records WHERE register = 'PROTECTED_BASELINE'
            ORDER BY created_at DESC, rowid DESC LIMIT 1
            """
        ).fetchone()
    if row is None:
        raise ValueError("No protected baseline has been captured.")
    record = _record_dict(row)
    root = args.project_root.resolve()
    mismatches = []
    for item in record["details"].get("files", []):
        path = _safe_project_path(root, item["path"])
        if not path.is_file():
            mismatches.append({"path": item["path"], "problem": "missing"})
        else:
            actual = _sha256(path)
            if actual != item["sha256"]:
                mismatches.append(
                    {"path": item["path"], "problem": "hash_mismatch", "actual": actual}
                )
    _emit({"baseline_id": record["id"], "verified": not mismatches, "mismatches": mismatches})
    return 1 if mismatches else 0


def command_history(args: argparse.Namespace) -> None:
    with closing(_connect(args.db)) as connection:
        rows = connection.execute(
            """
            SELECT * FROM memory_events
            ORDER BY occurred_at DESC, rowid DESC LIMIT ?
            """,
            (args.limit,),
        ).fetchall()
    result = []
    for row in rows:
        item = dict(row)
        item["payload"] = json.loads(item.pop("payload_json"))
        result.append(item)
    _emit(result)


def _check_database(path: Path) -> None:
    if not path.is_file():
        raise FileNotFoundError(f"SQLite backup not found: {path}")
    connection = sqlite3.connect(path)
    try:
        check = connection.execute("PRAGMA integrity_check").fetchone()[0]
        if check != "ok":
            raise ValueError(f"SQLite integrity check failed for {path}: {check}")
        tables = {
            row[0]
            for row in connection.execute(
                "SELECT name FROM sqlite_master WHERE type = 'table'"
            )
        }
        if not {"schema_meta", "records", "memory_events"}.issubset(tables):
            raise ValueError(f"Not an MCP database: {path}")
        versions = connection.execute("SELECT version FROM schema_meta").fetchall()
        if len(versions) != 1 or versions[0][0] != SCHEMA_VERSION:
            raise ValueError(f"Unsupported or malformed MCP schema in {path}")
    finally:
        connection.close()


def command_backup(args: argparse.Namespace) -> None:
    destination = args.destination.resolve()
    if destination.exists():
        raise FileExistsError(f"Refusing to overwrite backup: {destination}")
    destination.parent.mkdir(parents=True, exist_ok=True)
    source_connection = _connect(args.db)
    target_connection = sqlite3.connect(destination)
    try:
        source_connection.backup(target_connection)
    finally:
        target_connection.close()
        source_connection.close()
    _check_database(destination)
    _emit({"backup": str(destination), "verified": True})


def command_restore(args: argparse.Namespace) -> None:
    source = args.backup.resolve()
    destination = args.destination.resolve()
    if source == destination:
        raise ValueError("Restore destination must differ from the backup file.")
    if destination.exists():
        raise FileExistsError(f"Refusing to overwrite restore destination: {destination}")
    _check_database(source)
    destination.parent.mkdir(parents=True, exist_ok=True)
    source_connection = sqlite3.connect(source)
    target_connection = sqlite3.connect(destination)
    try:
        source_connection.backup(target_connection)
    finally:
        target_connection.close()
        source_connection.close()
    _check_database(destination)
    _emit({"restored_copy": str(destination), "verified": True})


def _build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--db", type=Path, default=DEFAULT_DB, help="MCP SQLite database path")
    parser.add_argument(
        "--project-root", type=Path, default=PROJECT_ROOT, help="Project root for baseline checks"
    )
    commands = parser.add_subparsers(dest="command", required=True)

    commands.add_parser("init", help="Create the database schema if needed")
    commands.add_parser("status", help="Count records in each register")

    list_parser = commands.add_parser("list", help="List records in one register")
    list_parser.add_argument("register", choices=REGISTERS)
    list_parser.add_argument("--limit", type=int, default=100)

    get_parser = commands.add_parser("get", help="Read one register record")
    get_parser.add_argument("register", choices=REGISTERS)
    get_parser.add_argument("id")

    search_parser = commands.add_parser("search", help="Search titles and JSON details")
    search_parser.add_argument("query")
    search_parser.add_argument("--register", choices=REGISTERS)
    search_parser.add_argument("--limit", type=int, default=100)

    add_parser = commands.add_parser("add", help="Append an immutable register record")
    add_parser.add_argument("register", choices=REGISTERS)
    add_parser.add_argument("--id", required=True)
    add_parser.add_argument("--state", required=True)
    add_parser.add_argument("--title", required=True)
    details_group = add_parser.add_mutually_exclusive_group(required=True)
    details_group.add_argument("--details", help="JSON object")
    details_group.add_argument(
        "--details-base64", help="UTF-8 JSON object encoded as Base64 (PowerShell-safe)"
    )
    add_parser.add_argument("--source-ref", required=True)
    add_parser.add_argument("--actor", required=True)
    add_parser.add_argument("--parent-id")
    add_parser.add_argument("--supersedes-id")
    add_parser.add_argument("--approval-ref")
    add_parser.add_argument("--request-key")

    baseline_parser = commands.add_parser(
        "capture-baseline", help="Hash files into a human-authorized protected baseline"
    )
    baseline_parser.add_argument("--id", required=True)
    baseline_parser.add_argument("--title", required=True)
    baseline_parser.add_argument("--approval-ref", required=True)
    baseline_parser.add_argument("--actor", default="Helena Prado")
    baseline_parser.add_argument("--include", action="append", required=True)

    commands.add_parser("verify-baseline", help="Check files against the latest baseline")

    history_parser = commands.add_parser("history", help="Read append-only memory events")
    history_parser.add_argument("--limit", type=int, default=100)

    backup_parser = commands.add_parser("backup", help="Create and validate a SQLite backup")
    backup_parser.add_argument("destination", type=Path)

    restore_parser = commands.add_parser(
        "restore", help="Restore a backup to a new file without overwriting existing memory"
    )
    restore_parser.add_argument("backup", type=Path)
    restore_parser.add_argument("--to", dest="destination", type=Path, required=True)

    return parser


def main(argv: list[str] | None = None) -> int:
    parser = _build_parser()
    args = parser.parse_args(argv)
    if getattr(args, "limit", 1) < 1:
        parser.error("--limit must be positive.")
    handlers = {
        "init": command_init,
        "status": command_status,
        "list": command_list,
        "get": command_get,
        "search": command_search,
        "add": command_add,
        "capture-baseline": command_capture_baseline,
        "verify-baseline": command_verify_baseline,
        "history": command_history,
        "backup": command_backup,
        "restore": command_restore,
    }
    try:
        result = handlers[args.command](args)
        return result if isinstance(result, int) else 0
    except (FileExistsError, FileNotFoundError, ValueError, sqlite3.Error) as error:
        print(f"MCP error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
