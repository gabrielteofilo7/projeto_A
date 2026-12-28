# Etapa 1 — Base do projeto Godot

## Objetivo

Criar e validar uma cena 3D mínima com câmera de 3/4.

## Artefatos

- `project.godot`
- `icon.svg`
- `scenes/main.tscn`
- `scripts/main.gd`

## Verificação

Comando:

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --quit-after 180
```

Resultado:

- Cena principal carregada;
- Câmera 3D presente;
- Chão 3D presente;
- Processo terminou com código 0.

Saídas observadas:

- `SMOKE_PASS: main scene loaded`
- `SMOKE_PASS: 3D camera present=true`
- `SMOKE_PASS: ground present=true`

## Estado

Etapa 1 concluída e pronta para revisão.

## Próxima etapa proposta

Criar movimentação do Guerreiro em 3/4 com teclado e mouse, incluindo colisão básica com o chão e controles documentados.
