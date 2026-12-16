# Decisões arquiteturais

## ADR-001 — Jogador__c separado de Contact

**Decisão:** Perfil esportivo em `Jogador__c` 1:1 com `User`/`Contact`, não só campos no Contact.

**Motivo:** Domínio rico (skills, partidas, sorteio) sem poluir Contact padrão da comunidade.

## ADR-002 — Catálogo Habilidade__c

**Decisão:** Habilidades como registros (não picklist fixa).

**Motivo:** Novas skills sem deploy de código.

## ADR-003 — Login nativo

**Decisão:** Manter `Site.login` / self-reg Experience Cloud.

**Motivo:** Segurança e licenciamento padrão Salesforce.

## ADR-004 — Isolamento do portfólio

**Decisão:** Não reutilizar LWCs `portfolio*` no domínio GaleraDaRede.
