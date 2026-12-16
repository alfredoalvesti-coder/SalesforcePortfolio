# Fase 1 — Modelo de dados e identidade

**Status:** Implementado e deployado na vscodeOrg  
**Autorização:** implementação autorizada em 2026-11-02  
**Deploy:** executado na vscodeOrg (objetos, Apex, seed, permset)

## Escopo entregue

- `Jogador__c` + campos e unicidade `User__c`
- `Habilidade__c` + seed das 6 habilidades
- Trigger/handler de integridade
- `GaleraDaRedePlayerService` (ensureJogador)
- `GaleraDaRedeHabilidadeSeed`
- Permission Set `GaleraDaRede_Jogador`
- Testes Apex

## Critérios de aceite

- [ ] Metadados revisados
- [ ] Testes Apex passando (na org após deploy autorizado)
- [ ] Homologação do modelo

## Pendências

- Deploy + atribuição do Permission Set
- Foto via ContentDocument (Fase 2)
- Sharing para listagem pública de jogadores
