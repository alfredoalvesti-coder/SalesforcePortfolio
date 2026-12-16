# Fase 2 — Home e perfil

**Status:** Deployado e publicado na vscodeOrg  
**Autorização:** implementação e deploy autorizados em 2026-11-02  
**Deploy:** executado na vscodeOrg; Home com `c:galeraDaRedeHome` publicada

## Escopo entregue

- `GaleraDaRedePlayerController` (payload home, salvar perfil, salvar foto)
- Extensões em `GaleraDaRedePlayerService` (update perfil, foto, listar habilidades)
- LWC `galeraDaRedeHome` (dashboard autenticado)
- LWC `galeraDaRedePlayerCard` (cartão do jogador)
- LWC `galeraDaRedePlayerProfile` (edição + upload de foto)
- LWC `galeraDaRedeSkillsCatalog` (catálogo read-only)
- Permission Set: acesso Apex dos controllers
- Testes Apex + Jest

## Critérios de aceite

- [x] Deploy + Home com `GaleraDaRede Home` publicada
- [ ] Homologação visual logado (jogador + habilidades)
- [ ] Perfil edita apelido, nome completo e lado preferido
- [ ] Foto via Files/`ContentDocument` persiste em `FotoDocumentId__c`
- [ ] Responsivo em mobile

## Builder

Home LWR já contém `c:galeraDaRedeHome` (publicado). Confirmar Permission Set `GaleraDaRede_Jogador` nos usuários da comunidade.

## Pendências

- Deploy na org
- Sharing/OWD para diretório público de jogadores (fase futura)
- Avaliações por habilidade (Fase 5)
