# Etapa — Órbita da câmera pelo botão direito

## Controles

- Clique esquerdo no chão: mover o Guerreiro.
- Clique curto com o botão direito: ataque básico.
- Arrastar com o botão direito: orbitar a câmera horizontal e verticalmente.
- O eixo vertical é invertido: arrastar para baixo eleva a câmera.
- A inclinação vertical fica limitada entre 8° e 65° para manter a câmera acima do terreno.

O ataque só é acionado ao soltar o botão direito quando o arrasto não ultrapassa
o limiar de movimento. A câmera mantém a distância atual do Guerreiro, e o
movimento por clique continua projetando o cursor pela câmera ativa.

## Verificação

Executado com Godot 4.8.stable:

- `mouse_controls_smoke.gd`: passou; movimento por clique, ataque em clique curto,
  órbita sem ataque acidental, eixo vertical invertido e limites de inclinação.
- `combat_smoke.gd`: passou; três cliques curtos derrotaram o inimigo e geraram
  loot.
- `movement_smoke.gd`: passou.
- `mission_smoke.gd`: passou.
- Build Windows exportada em `export/A_Torre_Windows.exe`.

Validação visual final do arrasto, do clique e do sentido vertical confirmada
pelo Diretor Humano.
