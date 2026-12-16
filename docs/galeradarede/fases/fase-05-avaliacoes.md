# Fase 5 — Avaliações e pontuações

**Status:** Deployada na vscodeOrg.

## Entregáveis

- `Avaliacao__c` + `PontuacaoHabilidade__c`
- `GaleraDaRedeRatingService` (notas 1–5 por habilidade)
- UI de avaliar no hub de partidas

## Evolução — avaliação livre

- `GaleraDaRedeRatingController` + página `galeraDaRedeRatingsPage`: avaliar qualquer jogador ativo, sem partida.
- Chave `AvaliacaoKey__c` = Avaliador+Avaliado; contador de pendentes na Home.

## Regras (fluxo original, por partida)

- Só após partida **Encerrada**
- Avaliador e avaliado precisam estar **Presente**
- Sem autoavaliação
- Uma avaliação ativa por (partida, avaliador, avaliado); notas upsert por habilidade
