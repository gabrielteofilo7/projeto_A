# Estúdio de Desenvolvimento de Jogos — Equipe de 24 Agentes

Esta configuração implementa a estrutura operacional da edição v1.2 do manual, com:

- 1 coordenadora: Helena Prado
- 23 agentes especialistas
- Roteamento por único responsável
- Entrevista SCEP e brief confirmado
- Definition of Ready/Done
- Validação independente
- Gates de QA e Segurança
- Aprovação humana para escopo, custo e publicação

## Arquivos

- [Prompt único consolidado](PROMPT_UNICO_ESTUDIO_JOGOS_V1.2.md)
- [Perfis dos agentes](.github/agents/)
- [Agente 24 — Ferramentas, Repositórios e Integrações](.github/agents/agente-24-ferramentas-integracoes.agent.md)
- [Instruções compartilhadas dos agentes](.github/copilot-instructions.md)
- [Memória Central do Projeto (MCP)](.github/mcp/README.md)
- [Brief do protótipo vertical](docs/BRIEF_PROTOCLO_CAMPINA_DOS_VENTOS.md)
- [Skill de instrução passo a passo](.github/skills/step-by-step-instructor/SKILL.md)

## Uso no VS Code / Copilot

Os arquivos em `.github/agents/` são perfis separados e podem ser selecionados como agentes personalizados. `Helena Prado` deve permanecer a interface central: agentes especialistas recebem trabalho pela coordenadora e devolvem entregas no formato operacional definido no manual.

Se a plataforma disponível operar apenas um agente/conversa, use o [prompt único consolidado](PROMPT_UNICO_ESTUDIO_JOGOS_V1.2.md) como orquestrador.

Todos os agentes devem consultar a [Memória Central do Projeto](.github/mcp/README.md)
antes de iniciar tarefas. Inicialize o banco persistente uma vez por checkout
com `py -3 tools/mcp_memory.py init`.

## Protótipo vertical — Campina dos Ventos

- Brief: [docs/BRIEF_PROTOCLO_CAMPINA_DOS_VENTOS.md](docs/BRIEF_PROTOCLO_CAMPINA_DOS_VENTOS.md)
- Engine: Godot 4.8.4 (4.8-stable)
- Plataforma: Windows
- Câmera: perspectiva 3/4
- Classe inicial: Guerreiro

### Executar

```powershell
Godot_v4.8-stable_win64.exe --path .
```

### Smoke test

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --quit-after 180
```

## Controles do protótipo

- Clique esquerdo no chão: mover o Guerreiro
- Clique esquerdo em inimigo: selecionar alvo
- Clique curto com o botão direito: ataque básico
- Arrastar com o botão direito: orbitar a câmera; arrastar para baixo eleva a câmera
- Teclas `1`–`9` ou botões na barra: habilidades nos espaços disponíveis; espaços vazios ficam inativos
- Botão `Movimento: Clique/WASD` no HUD: escolha o modo de locomoção; o padrão é clique
- Aproxime-se do guarda e pressione `E` para aceitar/entregar a missão
- Botão Mochila: consultar os fragmentos coletados
- Missão atual: derrotar inimigo, coletar 1 loot e voltar à Vila dos Ventos

## Conteúdo atual do slice

- Campina de 40 x 40 m com relevo procedural suave, trilha legível e terreno com variação de grama/terra.
- Vila dos Ventos com ferraria, mercado, guarda, árvores e acampamento iluminado.
- Três inimigos (goblin, lobo e rato) patrulham, perseguem e atacam; derrotados deixam loot e reaparecem.
- HUD de vida, foco, experiência, nível, alvo, missão, minimapa, registro de combate, mochila e barra de habilidades.
- O jogo permanece offline e os números de dano, custos e recargas são provisórios para balanceamento.

### Cena principal e cenas de teste

O projeto inicia em `scenes/main.tscn`, conforme `project.godot`. Cenas auxiliares de teste ficam em `scenes/archive/`; os smoke tests continuam carregando-as pelos caminhos arquivados.

### Teste de movimento

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/movement_smoke.gd
```

### Teste de combate

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/combat_smoke.gd
```

### Teste da área

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/area_smoke.gd
```

### Teste da missão

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/mission_smoke.gd
```

### Teste dos assets

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/assets_smoke.gd
```

### Teste dos controles do mouse

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/mouse_controls_smoke.gd
```

Detalhes e resultado da etapa: [docs/ETAPA_CAMERA_ORBITAL.md](docs/ETAPA_CAMERA_ORBITAL.md)

### Teste de animação e orientação

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/animation_smoke.gd
```

### Testes do slice jogável

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/rpg_interface_smoke.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/world_smoke.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/enemy_respawn_smoke.gd
```

Registro da entrega: [docs/ETAPA_VERTICAL_SLICE.md](docs/ETAPA_VERTICAL_SLICE.md)

### Testes da Memória Central

```powershell
py -3 -m unittest -v tests.test_mcp_memory
```

## Build Windows

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --export-release "Windows Desktop" export/A_Torre_Windows.exe
```

Build validada: [export/A_Torre_Windows.exe](export/A_Torre_Windows.exe)
