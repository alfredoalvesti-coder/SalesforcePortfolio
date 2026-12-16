# Arquitetura

## Experience Cloud

- Site LWR `GaleraDaRede` (`AUTHENTICATED_WITH_PUBLIC_ACCESS_ENABLED`).
- Login: `c:galeraDaRedeLogin` + `GaleraDaRedeAuthController` (`Site.login`).
- Self-reg: perfil `External Apps Login User`, Account `GaleraDaRede Membros`.

## Camadas (alvo)

```text
LWC → *Controller (AuraEnabled) → *Service → *Selector → SObjects
```

## Fase 1

- Objetos `Jogador__c`, `Habilidade__c`.
- `GaleraDaRedePlayerService` / trigger de integridade.
- `GaleraDaRedeHabilidadeSeed` para catálogo inicial.

## Fase 2

- `GaleraDaRedePlayerController` → service (perfil + foto + skills).
- LWC: `galeraDaRedeHome`, `galeraDaRedePlayerCard`, `galeraDaRedePlayerProfile`, `galeraDaRedeSkillsCatalog`.
- Foto: `lightning-file-upload` + `FotoDocumentId__c`.

## Fases 4–6

- `GaleraDaRedeMatchService` / `RatingService` / `DrawService`.
- `GaleraDaRedeMatchHubController` (AuraEnabled unificado).
- LWC `galeraDaRedeMatches` na Home (partidas + presença + avaliação + sorteio).

## Avaliações livres

- `GaleraDaRedeRatingController` + `GaleraDaRedeRatingService`: qualquer jogador ativo avalia outro, sem depender de partida.
- LWC `galeraDaRedeRatingsPage` / `galeraDaRedeRatings` (busca, filtros Todos/Pendentes/Avaliados, paginação de 12, máximo 50) e `galeraDaRedeRatingsPending`.

## Tempo real

```text
Service (DML) → GaleraDaRedeRefreshBus → GaleraDaRede_Refresh__e → galeraDaRedeLiveRefresh (empApi + polling) → recarrega o LWC
```

## Onboarding de usuário

```text
Self-reg (Guest) → User trigger → publica GaleraDaRedeUserReady__e (SYSTEM_MODE)
  → trigger do evento (Automated Process) → GaleraDaRedeUserBootstrapQueueable
  → atribui permset GaleraDaRede_Jogador + cria Jogador__c
```

No login, `ensureCurrentUserHasJogadorPermset` publica o evento de novo se o usuário ainda estiver sem o permset.

## Manutenção

- `GaleraDaRedeRecycleBinService` (Queueable) + `GaleraDaRedeRecycleBinCleanupSched` (diário 3h) esvaziam a lixeira de sorteios.
- `GaleraDaRedeKeySync` mantém as chaves compostas nos triggers.

Detalhes e riscos: [Análise técnica](./analise-tecnica.md).

## Separação de produtos

Código do portfólio (`portfolio*`) permanece isolado; GaleraDaRede usa prefixo `galera*` / `GaleraDaRede*`.
