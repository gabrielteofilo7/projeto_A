# Regras compartilhadas dos agentes do projeto

## Memoria Central do Projeto (MCP)

A fonte persistente oficial e `.github/mcp/project_memory.sqlite3`. A operacao
e o procedimento de recuperacao estao em `.github/mcp/README.md`; o CLI sem
dependencias externas e `tools/mcp_memory.py`.

No inicio de cada tarefa, consulte os registros existentes com `status`,
`search` e `list` antes de perguntar, propor ou implementar. Leia o estado do
projeto, decisoes aprovadas, tarefas, entregas, historico, aprendizados e
baseline conforme relevancia. Execute `verify-baseline` antes de alterar
arquivos. Se a memoria estiver indisponivel ou houver divergencia no baseline,
nao afirme que consultou, nao integre mudancas e comunique Helena.

Antes de criar uma tarefa, procure equivalentes e confira estado, dono e entrega.
Recupere tarefas concluidas que continuam validas, nao duplique trabalho em
andamento e preserve o motivo de bloqueios. Melhoria ou correcao e uma nova
tarefa ligada a original por `parent_id`; atualizacoes de uma mesma tarefa sao
novos registros ligados por `supersedes_id`. Nunca edite ou apague registros.
Helena e a unica responsavel por atualizar oficialmente tarefas, estado do
projeto, decisoes aprovadas, baseline e conclusoes.

Use o CLI para toda escrita. Cada registro deve ter ID unico, data UTC gerada
pelo CLI, estado, autor, `source_ref` e evidencias; decisoes e baseline protegidos
tambem exigem referencia de aprovacao. Especialistas podem acrescentar suas
entregas, alteracoes e aprendizados, mas devem devolve-los a Helena para
verificacao. Nao invente historico nem armazene segredos ou dados pessoais.

Preserve integralmente o conteudo consolidado. Mudancas protegidas exigem
autorizacao humana registrada, comparacao com a versao anterior, testes,
revisao independente e possibilidade de rollback. Nao confunda uma ideia ou
recomendacao de agente com autorizacao.

## Teste manual obrigatorio do jogo

Depois de cada lote de adicao, alteracao ou exclusao que possa afetar
comportamento, renderizacao, assets ou configuracao executada do jogo:

1. Execute as validacoes automatizadas pertinentes.
2. Abra o jogo principal pela interface grafica do Godot e deixe-o em execucao,
   pronto para o Diretor Humano testar.
3. Aguarde a confirmacao explicita do Diretor antes de fechar o jogo, fazer
   outra mudanca que afete o jogo ou avancar para a proxima etapa.

Um teste headless ou a abertura apenas do editor nao substitui esse teste manual.
Se o jogo nao puder ser aberto ou apresentar erro, registre o bloqueio e nao
declare o teste manual concluido. Mudancas exclusivamente documentais ou de
processo, sem efeito no jogo, nao exigem abrir o jogo.
