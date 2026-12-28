# Memoria Central do Projeto (MCP)

MCP aqui significa **Memoria Central do Projeto**; nao e uma alegacao de
integracao com o protocolo externo Model Context Protocol.

## Fonte e persistencia

- Banco persistente: `.github/mcp/project_memory.sqlite3`.
- Esquema/CLI: `tools/mcp_memory.py`, implementado somente com a biblioteca
  padrao do Python (SQLite).
- Instrucoes obrigatorias: `.github/copilot-instructions.md` e os 24 prompts em
  `.github/agents/`.
- Inicialize uma vez por checkout: `py -3 tools/mcp_memory.py init`.
- O arquivo SQLite sobrevive a reinicializacoes de conversa e do VS Code,
  enquanto permanecer no mesmo diretorio de projeto.

O SQLite usa WAL, transacoes `BEGIN IMMEDIATE`, espera de bloqueio e chaves
unicas. Isso serializa escritas concorrentes que apontam para **o mesmo arquivo
de banco** e impede substituicao silenciosa de IDs/tarefas iguais. Nao e um
servico distribuido: worktrees, clones e maquinas diferentes tem copias
separadas. O arquivo binario SQLite nao deve ser mesclado por merge textual;
escolha um checkout canonico e sincronize escritas em sequencia. O repositorio
atualmente nao possui commits, entao o banco ainda nao tem historico Git.

## Registros

Os sete registros compartilham ID, timestamp UTC, estado, titulo, detalhes JSON,
referencia de origem, autor, relacoes e/ou referencia de aprovacao:

1. `PROJECT_STATE` — estado atual comprovado do projeto.
2. `APPROVED_DECISIONS` — decisoes aprovadas, com referencia de aprovacao.
3. `TASK_REGISTRY` — solicitacoes, responsaveis, dependencias, estados e relacoes.
4. `DELIVERABLES_REGISTRY` — artefatos, versoes e evidencias.
5. `CHANGE_HISTORY` — alteracoes, autorizacoes, responsaveis e impactos.
6. `AGENT_LEARNINGS` — aprendizados verificaveis e referencias.
7. `PROTECTED_BASELINE` — hashes dos arquivos protegidos e aprovacao de captura.

Os registros e o log `memory_events` sao append-only: nao ha comandos de update
ou delete e o SQLite rejeita alteracao/exclusao direta de linhas. Para corrigir,
acrescente um registro com novo ID e relacione-o com `supersedes_id`; tarefas
de melhoria/correcao tambem apontam para a tarefa original usando `parent_id`.
A conclusao de tarefa, o estado oficial e a captura de baseline sao reservados
a Helena. O CLI rejeita chave repetida para tarefas-raiz; Helena ainda deve
pesquisar pedidos semanticamente equivalentes antes de registrar.

Para registrar uma tarefa, `details` precisa conter `owner`, `objective`,
`scope`, `dependencies`, `acceptance_criteria`, `evidence`, `reviewer` e
`resources`. Uma decisao `APROVADA` exige `approval_ref`, `justification` e
`version`.

## Uso diario

Rode a partir da raiz do repositorio:

```powershell
py -3 tools/mcp_memory.py status
py -3 tools/mcp_memory.py list PROJECT_STATE
py -3 tools/mcp_memory.py list APPROVED_DECISIONS
py -3 tools/mcp_memory.py search "termo distintivo" --register TASK_REGISTRY
py -3 tools/mcp_memory.py list DELIVERABLES_REGISTRY
py -3 tools/mcp_memory.py list CHANGE_HISTORY
py -3 tools/mcp_memory.py list AGENT_LEARNINGS
py -3 tools/mcp_memory.py list PROTECTED_BASELINE
py -3 tools/mcp_memory.py verify-baseline
```

`search` faz busca textual por substring no titulo e nos detalhes JSON; nao e
busca semantica. Pesquise termos importantes separadamente e examine os
resultados antes de decidir que uma solicitacao e nova. Tarefas aceitam os
estados `RECEBIDA`, `ESCLARECIMENTO`, `PRONTA`, `EM_EXECUÇÃO`, `BLOQUEADA`,
`EM_REVISÃO`, `CONCLUÍDA`, `CANCELADA`, `SUPERADA` e `REABERTA`.

Exemplo de registro de entrega PowerShell (use IDs unicos e caminhos/evidencias
reais; Base64 evita perda de aspas ao passar JSON a um executavel nativo):

```powershell
$details = @{ files = @("docs/example.md"); tests = @("evidencia executada") } | ConvertTo-Json -Compress
$detailsBase64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($details))
py -3 tools/mcp_memory.py add DELIVERABLES_REGISTRY --id "deliverable-unique-id" --state "VERIFIED" --title "Entrega verificada" --details-base64 $detailsBase64 --source-ref "docs/example.md" --actor "Nome do especialista"
```

Somente Helena registra conclusao de tarefa (`CONCLUÍDA`) ou modifica os
registros oficiais de decisao, estado e baseline. Uma decisao marcada
`APROVADA` exige `approval_ref`. Nao registre historia sem evidencia local ou
referencia explicita do Diretor.

## Baseline e alteracoes protegidas

Consulte os arquivos oficiais e execute `verify-baseline` antes de editar. Uma
divergencia ou arquivo ausente bloqueia o fluxo ate Helena verificar causa,
autorizacao, impacto e plano de restauracao. Hashes permitem **detectar** drift,
mas nao sao controle de acesso do sistema operacional: nao impedem uma pessoa
ou ferramenta fora do protocolo de editar um arquivo. Instrucoes compartilhadas
e os prompts dos agentes exigem parar antes de integrar mudanca nao autorizada.

Depois de autorizacao expressa, apenas Helena captura uma nova versao:

```powershell
py -3 tools/mcp_memory.py capture-baseline --id "baseline-unique-id" --title "Baseline apos aprovacao" --approval-ref "Referencia verificavel da aprovacao do Diretor" --include ".github/agents/*.agent.md" --include "scripts/*.gd" --include "scenes/*.tscn" --include "tests/*.gd"
```

A captura gera SHA-256 por arquivo e preserva a versao anterior. Inclua todos os
arquivos protegidos pertinentes; nao use uma captura parcial para substituir a
baseline completa.

## Backup, restauracao e validacao

Crie o backup fora de uma pasta temporaria e nao sobrescreva backups anteriores:

```powershell
py -3 tools/mcp_memory.py backup "C:/caminho-seguro/project-memory-backup.sqlite3"
py -3 tools/mcp_memory.py restore "C:/caminho-seguro/project-memory-backup.sqlite3" --to "C:/caminho-seguro/project-memory-restored.sqlite3"
py -3 -m unittest -v tests.test_mcp_memory
```

`backup` executa a API SQLite de backup e valida integridade; `restore` tambem
valida o arquivo e grava uma **copia nova**, recusando sobrescrever qualquer
destino. Inspecione e valide a copia antes de qualquer troca manual do banco
oficial, mantenha o banco anterior e registre a restauracao em
`CHANGE_HISTORY`. Testes: duplicidade, vinculacao de melhoria, autoridade de
Helena, baseline e imutabilidade, persistencia entre processos, concorrencia,
integridade apos escrita nao relacionada e backup/restauracao.

## Limites e dados iniciais

O banco nao consegue reconstruir conversas antigas indisponiveis. Popule
historico apenas a partir de arquivos, testes ou instrucoes explicitas e cite a
fonte; registro desconhecido fica vazio ou marcado como nao confirmado. Nao
armazene credenciais, segredos ou dados pessoais no banco.
