# Fase 4 — Partidas e inscrições

**Status:** Deployada na vscodeOrg.

## Entregáveis

- Objetos `Partida__c` e `Participacao__c`
- `GaleraDaRedeMatchService` + hub controller
- LWC `galeraDaRedeMatches` (criar, abrir, entrar/sair, presença, encerrar)

## Fluxo

1. Organizador cria partida (Rascunho) no grupo.
2. Organizador abre inscrições (Aberta).
3. Membros entram/saem.
4. Organizador marca Presente/Ausente.
5. Organizador encerra (Encerrada) → libera Fase 5.
