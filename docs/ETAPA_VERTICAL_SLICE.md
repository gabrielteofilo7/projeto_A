# Etapa — Slice jogável da Campina dos Ventos

## Objetivo

Transformar a área de teste em um pequeno RPG de ação offline com combate,
objetivos e interface legíveis. O exemplo de MMORPG fornecido serviu apenas como
referência de composição e leitura; a interface e os nomes deste protótipo são
originais.

## Entrega

- Terreno 40 x 40 m, gerado com relevo suave, colisão trimesh e trilha nivelada
  entre o campo e a Vila dos Ventos.
- Ferraria, mercado, guarda, árvores CC0 e acampamento com luz.
- Goblin, lobo e rato com patrulha, perseguição, ataques, vida e reaparecimento
  após 8 segundos.
- Guerreiro com vida, foco regenerável, derrota e retorno ao ponto inicial.
- Clique esquerdo move pelo terreno e seleciona inimigos; clique curto direito
  ataca; arrastar direito orbita a câmera acima do chão.
- Falar com o guarda usando `E` aceita uma missão; retornar com os objetivos
  concluídos e falar novamente entrega a missão e concede a recompensa.
- HUD com vida, foco, experiência/nível, alvo, objetivos, minimapa, mochila,
  registro de combate e hotbar clicável.
- Cinco habilidades funcionais: Golpe (dano próximo), Redemoinho (área e foco),
  Ruptura (golpe pesado), Brado de Guerra (cura) e Investida (aproxima e golpeia).
- Loot, experiência, subida de nível e conclusão da missão da Campina.

## Validação automatizada

Executado com Godot 4.8.stable:

- `movement_smoke.gd`: deslocamento real e contato com terreno.
- `mouse_controls_smoke.gd`: clique no terreno, ataque curto, arrasto de câmera,
  sentido vertical e limites.
- `combat_smoke.gd`: três ataques derrotam o goblin e geram loot.
- `mission_smoke.gd`: prompt de interação aparece perto do guarda, `E` aceita
  a missão e uma segunda interação entrega os objetivos e concede XP.
- `rpg_interface_smoke.gd`: painéis, seleção, atalho, recarga, área, custo,
  cura, alcance, investida e subida de nível.
- `world_smoke.gd`: relevo, trilha, marcos, três tipos, agressividade, chão e
  retorno após derrota do jogador.
- `enemy_respawn_smoke.gd`: inimigo derrotado sai do mundo e volta com vida cheia.
- `area_smoke.gd`, `assets_smoke.gd` e `animation_smoke.gd`: área, assets e
  animações.

Assets importados de 3dassets.dev e documentados em `assets/ASSET_SELECTION.json`;
licença CC0 1.0 em `assets/LICENSE_CC0.json`.

## Limites atuais

- Protótipo single-player offline; não há rede, persistência de personagem ou
  economia compartilhada.
- Há uma única área conectada (Campina e Vila); a missão usa interação direta
  com o guarda, sem diálogo ramificado ou persistência entre sessões.
- Valores de combate/XP são provisórios; falta balanceamento e playtest visual
  prolongado.
