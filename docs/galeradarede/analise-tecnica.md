# Análise técnica — GaleraDaRede

> Levantamento do estado do código em 2026-12-16 (org `vscodeOrg`).

## Visão geral

| Item | Quantidade |
| --- | --- |
| Objetos customizados | 11 + 2 Platform Events |
| Classes Apex `GaleraDaRede*` | 44 (incl. testes) — ~9,9 mil linhas no total de `classes/` |
| Métodos de teste (`@IsTest`) | ~111 |
| Triggers | 10 |
| LWC `galeraDaRede*` | 16 |
| Permission Sets | 2 (`GaleraDaRede_Jogador`, `GaleraDaRede_Guest`) |
| Site | LWR `GaleraDaRede1` + network `GaleraDaRede` |

## Inventário por camada

### Controllers (`@AuraEnabled`)

| Classe | Responsabilidade |
| --- | --- |
| `GaleraDaRedeAuthController` | Login (`Site.login`) — único Apex exposto ao Guest |
| `GaleraDaRedePlayerController` | Home payload, salvar perfil e foto |
| `GaleraDaRedeGroupController` | Grupos: listar, criar, excluir, entrar por código, membros paginados, papéis, limite de membros, renovar convite |
| `GaleraDaRedeMatchHubController` | Partidas, inscrições, presença, avaliação na partida, sorteio (gerar / limpar) |
| `GaleraDaRedeRatingController` | Avaliação livre entre jogadores: lista paginada, pendentes, salvar notas |

### Services

| Classe | Sharing | Responsabilidade |
| --- | --- | --- |
| `GaleraDaRedePlayerService` | with | Perfil, foto, vínculo User/Contact |
| `GaleraDaRedeGroupService` | **without** | Grupos, convite, papéis (checagens de papel em Apex) |
| `GaleraDaRedeMatchService` | with | Ciclo de vida da partida e participações (DML `as user`) |
| `GaleraDaRedeRatingService` | with | Avaliações e pontuações 1–5 |
| `GaleraDaRedeDrawService` | with | Sorteio 4x4 `rede-v2` |

### Infraestrutura

| Classe | Papel |
| --- | --- |
| `GaleraDaRedeRefreshBus` | Publica `GaleraDaRede_Refresh__e` (Tipo, Grupo, Partida) após mudanças; falha não bloqueia o negócio |
| `GaleraDaRedeUserTriggerHandler` / `UserPermsetService` / `UserBootstrapQueueable` | Self-reg → publica `GaleraDaRedeUserReady__e` (SYSTEM_MODE) → Automated Process atribui permset e cria `Jogador__c` |
| `GaleraDaRedeKeySync` | Mantém chaves compostas únicas (`PartidaJogadorKey__c`, `AvaliacaoKey__c`, `PontuacaoKey__c`, `TimeJogadorKey__c`) |
| `GaleraDaRedeRecycleBinService` / `RecycleBinCleanupSched` | Esvazia a lixeira de Sorteio/Time/Integrante (Queueable + job diário às 3h) para economizar storage |
| `GaleraDaRedeHabilidadeSeed` | Carga do catálogo de habilidades |

### LWC

| Componente | Uso |
| --- | --- |
| `galeraDaRedeLogin` | Tela de login |
| `galeraDaRedeNav` | Navegação |
| `galeraDaRedeHome` | Home autenticada |
| `galeraDaRedeProfilePage` / `PlayerProfile` / `PlayerCard` / `SkillsCatalog` | Perfil, foto, posições, habilidades |
| `galeraDaRedeGroups` / `GroupDetail` | Grupos e membros |
| `galeraDaRedeMatchesPage` / `Matches` / `MatchDetail` | Partidas, presença, sorteio |
| `galeraDaRedeRatingsPage` / `Ratings` / `RatingsPending` | Avaliar jogadores (busca, filtros, paginação) e contador de pendências |
| `galeraDaRedeLiveRefresh` | Atualização em tempo real: `lightning/empApi` no evento de refresh + polling de fallback |

## Pontos fortes

- Camadas claras (Controller → Service) e prefixo isolado do portfólio.
- Regras críticas no Apex, não só na UI (organizador, autoavaliação, notas 1–5, lotação).
- Chaves externas compostas garantem unicidade sem depender de concorrência na UI.
- Sorteio persiste o novo resultado antes de anular o anterior (Savepoint + `FOR UPDATE`).
- Self-reg resolvido de forma robusta: Platform Event em SYSTEM_MODE contorna a falta de permissão do Guest.
- Boa cobertura de testes por serviço.

## Riscos e dívida técnica

| # | Item | Impacto | Recomendação |
| --- | --- | --- | --- |
| 1 | `GaleraDaRedeDrawService` tem **regras de afinidade por nome de jogador** (pares que não devem cair no mesmo time, comparando apelido/nome com textos fixos) | Quebra se alguém mudar o apelido ou entrar alguém com o mesmo nome; expõe nomes reais no código-fonte | Criar objeto `RestricaoSorteio__c` (Jogador A, Jogador B, Peso) ou campo de lookup, e carregar no sorteio |
| 2 | `GaleraDaRedeGroupService` roda `without sharing` | Toda a autorização depende das checagens manuais de papel | Manter testes de acesso negado; avaliar `with sharing` + `inherited` nos pontos de leitura |
| 3 | OWD `ReadWrite` em `Jogador__c`, `Grupo__c`, `Partida__c`, `Sorteio__c`, `Avaliacao__c` | Qualquer membro pode editar registros de outros via API | Avaliar `Private` + sharing por grupo |
| 4 | Sorteio permitido em partida **Encerrada** | Pode alterar times após o jogo | Decisão de produto pendente |
| 5 | `Funcoes__c` (multiselect) + `FuncaoPrincipal__c` + `JogaFixoRede__c` se sobrepõem | Dados inconsistentes (ex.: “joga fixo na rede” sem função) | Validar na UI/trigger: função principal ∈ funções |
| 6 | Scripts de manutenção em `scripts/` e `.tmp/` fazem correções manuais de dados | Correções que não ficam registradas em lugar nenhum | Transformar recorrentes em Apex com teste; manter dados pessoais fora do repositório |
| 7 | Dois static resources `GaleraDaRedeHero.jpeg` e `.jpg` | Arquivo duplicado | Remover o que não é referenciado pelo `.resource-meta.xml` |

## Scripts de manutenção (`scripts/`)

| Script | Finalidade |
| --- | --- |
| `audit-*.apex` | Auditorias: membros do site, permsets, último sorteio, users × site |
| `backfill-*.apex` | Correções em massa: permset, `MaxMembros__c`, `NomeCompleto__c` |
| `ensure-jogadores-community.apex` | Garante `Jogador__c` para todo usuário comunitário |
| `add-all-to-group.apex` | Adiciona todos os jogadores ao grupo ativo |
| `regen-draw.apex` | Regera o último sorteio |
| `cleanup-temp-org-member.apex` | Remove membership do usuário da CLI |
| `check-orgs.apex` | Diagnóstico da org |
| `apex/testCommunityUser.apex` | Cria usuário comunitário de teste |

Executar com `sf apex run -o vscodeOrg -f scripts/<arquivo>.apex`.
