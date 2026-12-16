# Modelo de dados

## Objetos padrão

- `User`, `Contact`, `Account` (comunidade).
- `ContentDocument` / `ContentVersion` (foto).

## Fase 1 — Identidade

### Jogador__c

| Campo | Tipo | Notas |
| --- | --- | --- |
| Name | Auto Number / Text | |
| Apelido__c | Text(80) obrigatório | |
| NomeCompleto__c | Text(120) | |
| User__c | Lookup(User) | |
| UserKey__c | Text External Id | |
| Contact__c | Lookup(Contact) | |
| LadoPreferido__c | Picklist | Esquerdo / Direito / Meio / Ambos (Qualquer, default) |
| FuncaoPrincipal__c | Picklist | Levantador (rede) / Ponteiro (atacante) / Meio / Libero (Líbero / Defensor) |
| Funcoes__c | Multiselect | Mesmos valores de `FuncaoPrincipal__c` |
| JogaFixoRede__c | Checkbox | Prioriza o jogador na cobertura de rede do sorteio |
| Ativo__c | Checkbox | |
| FotoDocumentId__c | Text(18) | |

### Habilidade__c

Catálogo: Saque, Recepção, Levantamento, Ataque, Bloqueio, Defesa.

## Fase 3 — Grupos

`Grupo__c` (Descricao, CodigoConvite, MaxMembros, CriadoPorJogador, Ativo) e `MembroGrupo__c` (MD Grupo + Jogador, Papel Membro/Organizador, Ativo, `GrupoJogadorKey__c`).

## Fase 4 — Partidas

### Partida__c

Grupo, Local, DataHora, DataHoraFim, Status (Rascunho/Aberta/Encerrada/Cancelada), MaxJogadores, CriadoPorJogador, Observacoes.

### Participacao__c

MD Partida + Jogador; Status Inscrito/Presente/Ausente/Cancelado; `PartidaJogadorKey__c`.

## Fase 5 — Avaliações

### Avaliacao__c

Partida (opcional) + Avaliador + Avaliado; Ativo; `AvaliacaoKey__c`. Avaliação livre usa chave Avaliador+Avaliado; avaliações antigas vinculadas a partida mantêm a chave antiga.

### PontuacaoHabilidade__c

MD Avaliacao + Habilidade + Nota (1–5); `PontuacaoKey__c`.

## Fase 6 — Sorteio

### Sorteio__c

Partida; Status Gerado/Confirmado/Anulado.

### Time__c / IntegranteTime__c

Times de 4 (`Ordem__c`) com integrantes (`Ordem__c`, `TimeJogadorKey__c`). Sorteio, Time e Integrante excluídos vão para a lixeira, que é esvaziada por um job.

## Platform Events

| Evento | Campos | Uso |
| --- | --- | --- |
| `GaleraDaRede_Refresh__e` | Tipo, GrupoId, PartidaId | Atualização em tempo real da UI |
| `GaleraDaRedeUserReady__e` | UserId | Bootstrap de usuário após self-reg |

## Compartilhamento (OWD)

- `ReadWrite`: Jogador, Grupo, Partida, Sorteio, Avaliacao, Habilidade.
- `ControlledByParent`: MembroGrupo, Participacao, PontuacaoHabilidade, Time, IntegranteTime.
