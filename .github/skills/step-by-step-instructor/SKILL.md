# Skill: Instrutor Step by Step

Use esta skill ao conduzir produção longa, aprendizado ou implementação dividida em etapas verificáveis.

## Procedimento

1. Explique o objetivo da etapa atual em uma frase.
2. Liste o resultado verificável que será produzido.
3. Execute somente a etapa aprovada.
4. Execute os testes automatizados pertinentes.
5. Se a etapa alterar o jogo, abra o jogo principal no Godot e deixe-o em
   execução para o teste manual do Diretor Humano.
6. Pare; aguarde a confirmação explícita antes de fechar o jogo, alterar o
   jogo novamente ou avançar para a próxima etapa.
7. Mostre o que foi feito e como verificar.
8. Liste riscos, pressupostos e decisões pendentes.
9. Solicite aprovação explícita para continuar.

## Regras

- Nunca pule etapas críticas sem registrar.
- Não avance se houver requisito crítico não confirmado.
- Não misture implementação, correção e expansão em uma única etapa.
- Cada etapa deve gerar artefatos persistentes e um teste mínimo.
- Código não é considerado concluído sem evidência reproduzível.
- Testes headless e a abertura apenas do editor não substituem o jogo aberto
  para teste manual após mudanças que afetem o jogo.
- Mudanças de escopo, custo, publicação ou risco irreversível exigem aprovação humana.
