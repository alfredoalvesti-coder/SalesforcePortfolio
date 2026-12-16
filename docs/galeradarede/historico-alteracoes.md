# Histórico de alterações

## 2026-12-16

- Análise técnica do projeto (`analise-tecnica.md`): inventário, pontos fortes, riscos e scripts.
- Docs atualizados: campos de posição do jogador, avaliação livre, Platform Events, onboarding automático, limpeza de lixeira, OWD e regras do sorteio `rede-v2`.
- Código do projeto passou a ser versionado no repositório.

## 2026-11-04

- Sorteio `rede-v2`: times de 4 com prioridade de rede, equilíbrio, funções e lados; reservas justas via histórico de titularizações do grupo; trocas locais; persistência com Savepoint (novo antes de anular).
- UI do resultado: médias, alertas, badge de rede, seção “fora deste rodízio”.
- Testes dedicados `GaleraDaRedeDrawServiceTest`; docs `fases/fase-06-sorteio.md` atualizadas.

## 2026-11-02

- Fase 0: diagnóstico do site LWR GaleraDaRede, login e ausência de objetos de domínio.
- Documentação inicial criada em `docs/galeradarede/`.
- Fase 1: objetos `Jogador__c` e `Habilidade__c`, Apex de integridade/seed e testes no repositório.
- Deploy Fase 1 em `vscodeOrg`: objetos/campos, Permission Set `GaleraDaRede_Jogador` (FLS), Apex/trigger/testes (6 passing), seed de 6 habilidades.
- Aprendizado: campos customizados novos precisam de FLS liberada (permset/perfil); sem isso a API responde “No such column”.
- Fase 2 autorizada: Home/perfil LWC + controller/service (foto ContentDocument) + catálogo de habilidades.
- Deploy Fase 2 na vscodeOrg (Apex/LWC/permset; testes Apex OK).
- Home LWR atualizada com `c:galeraDaRedeHome` e site publicado.
- Fase 3 autorizada (implementação): `Grupo__c` / `MembroGrupo__c`, Apex GroupService/Controller + testes, LWC `galeraDaRedeGroups` na Home, FLS no permset. Deploy na org ainda não autorizado.
- Deploy Fase 3 na vscodeOrg: objetos, Apex/LWC/permset, testes Apex 21/21, site GaleraDaRede publicado.
- Fases 4–7 implementadas no repositório (sem deploy): Partida/Participacao, Avaliacao/Pontuacao, Sorteio/Time/Integrante, MatchHub Apex+LWC, Home integrada, docs/checklist.
- Deploy Fases 4–7 na vscodeOrg: objetos, Apex/triggers/LWC/permset, testes 25/25, site publicado.
- Autoatribuição de `GaleraDaRede_Jogador` em User comunitário novo (trigger + @future anti Mixed DML).
