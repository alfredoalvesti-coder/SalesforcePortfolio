# Segurança

## Princípios

- Autenticação apenas via Experience Cloud / `Site.login`.
- CRUD/FLS e sharing em toda query/DML de serviço.
- Validações críticas de negócio no Apex (fases futuras de avaliação/partida).

## Estado atual

- Guest: acesso a `GaleraDaRedeAuthController` para login.
- Membros: perfil `External Apps Login User`.
- Owner da Account de self-reg precisa de **Role** (já aplicado na org de estudo).

## Fase 1

- Permission Set `GaleraDaRede_Jogador` com acesso a `Jogador__c` e `Habilidade__c` (leitura; create/edit de Jogador próprio via sharing futuro).
- Trigger impede segundo Jogador para o mesmo User (independente da UI).

## Estado atual (2026-12)

- `GaleraDaRede_Jogador` é atribuído automaticamente via Platform Event (`GaleraDaRedeUserReady__e`) publicado em SYSTEM_MODE. Isso resolve o caso em que o Guest não consegue atribuir o permset no self-reg.
- `GaleraDaRede_Guest`: só `GaleraDaRedeAuthController` + create no evento `GaleraDaRedeUserReady__e`.
- Classes `without sharing`: Auth, GroupService, HabilidadeSeed, RefreshBus, RecycleBin*, SorteioTriggerHandler, User*. A autorização nessas classes é feita por checagem explícita em Apex.
- DML de partida usa `as user`; várias queries usam `WITH USER_MODE`.

## Pendências

- Sharing rules / OWD definitivos: hoje vários objetos estão `ReadWrite` (ver [modelo de dados](./modelo-dados.md)).
- Revisar `GaleraDaRedeGroupService` `without sharing`.
- Scripts com dados pessoais (e-mails) não devem ser versionados.
- Atribuição do Permission Set ao perfil/comunidade no deploy autorizado.
