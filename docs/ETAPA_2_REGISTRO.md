# Etapa 2 — Movimento e câmera

## Escopo aprovado

- Personagem Guerreiro controlável com `W/A/S/D`;
- Câmera 3/4 seguindo o personagem;
- Sem combate, colisão de cenário ou arte adicional.

## Artefatos

- `scripts/guerreiro.gd`
- `scripts/main.gd`
- Atualização de `project.godot`
- Atualização de `scenes/main.tscn`

## Verificação

Comando headless planejado:

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/movement_smoke.gd
```

Resultado: aprovado.

- Cena principal carregada;
- Câmara presente;
- Guerreiro presente;
- Movimento para a direita validado;
- Distância observada: 12.18 unidades em 60 frames de física.

## Estado

Etapa 2 concluída dentro do escopo aprovado.
