# Fase 3 — Grupos e organizadores

**Status:** Autorizada e deployada na vscodeOrg (site publicado).

## Escopo entregue

### Objetos

- `Grupo__c` — Name (texto), `Descricao__c`, `Ativo__c`, `CodigoConvite__c` (External Id único), `CriadoPorJogador__c`.
- `MembroGrupo__c` — Master-Detail `Grupo__c`, Lookup `Jogador__c`, `Papel__c` (Membro / Organizador), `Ativo__c`, `GrupoJogadorKey__c` (único).

OWD de `Grupo__c`: Public Read/Write (MVP). Endurecimento previsto na Fase 7.

### Apex

- `GaleraDaRedeGroupService` — criar, listar, entrar por código, sair, papéis, renovar convite.
- `GaleraDaRedeGroupController` — AuraEnabled para LWC.
- Trigger `GaleraDaRedeMembroGrupoTrigger` — sincroniza `GrupoJogadorKey__c`.
- Testes: `GaleraDaRedeGroupServiceTest`, `GaleraDaRedeGroupControllerTest`.

### LWC

- `galeraDaRedeGroups` — listar / criar / entrar / detalhe / membros / papéis / sair.
- Integrado na `galeraDaRedeHome` (substitui “Em breve” de grupos).

### Permissões

- Permission Set `GaleraDaRede_Jogador`: CRUD Grupo/MembroGrupo (sem delete), FLS dos campos, `GaleraDaRedeGroupController`.

## Regras

- Criador vira **Organizador**.
- Código de convite de 8 caracteres; só organizador vê/renova.
- Último organizador não pode sair nem ser rebaixado sem outro org.
- Saída = `Ativo__c = false` (soft).

## Homologação (após deploy)

1. Criar grupo na Home autenticada.
2. Copiar código e entrar com outro usuário comunitário.
3. Promover/rebaixar membro.
4. Renovar código; código antigo deve falhar.
5. Tentativa de sair sendo único org deve falhar.
