# Regras de negócio

## Identidade (Fase 1)

- RN-J01: Cada `User` ativo da comunidade pode ter no máximo um `Jogador__c`.
- RN-J02: `User__c` em `Jogador__c` é obrigatório e único.
- RN-J03: `Contact__c` é preenchido a partir do Contact do User quando disponível.
- RN-J04: Habilidades do catálogo são ativadas/desativadas por dados (`Ativo__c`), sem deploy de código.

## Partidas (Fase 4)

- Só organizador cria/abre/encerra/cancela e marca presença.
- Inscrição só com status Aberta; lotação respeita MaxJogadores.

## Avaliações (Fase 5)

- Nota inteira 1–5 por habilidade; sem autoavaliação; ao menos uma nota.
- **Avaliação livre (atual):** qualquer jogador ativo avalia qualquer outro, sem precisar de partida. Uma avaliação ativa por (avaliador, avaliado); notas fazem upsert.
- Legado: avaliações por partida (Encerrada, ambos Presente) continuam válidas.

## Sorteio (Fase 6) — `rede-v2`

- Só organizador; partida Aberta ou Encerrada; só jogadores Presente.
- Mínimo 8 presentes → times de 4; os excedentes ficam fora do rodízio, com rodízio justo pelo histórico dos últimos 30 sorteios do grupo.
- Prioridade: cobertura de rede (`JogaFixoRede__c` ou Levantador) → equilíbrio de médias (alvo: diferença ≤ 0,30) → funções → lados.
- Sem avaliação: média provisória 3,0.
- Jogadores com média < 2 (não provisória) são distribuídos, no máximo um por time.
- Restrições de afinidade (pares que não devem cair juntos) estão hoje **codificadas por nome** no Apex; ver [análise técnica](./analise-tecnica.md).

## Grupos (Fase 3)

- Grupo tem limite de membros (`MaxMembros__c`), ajustável pelo organizador.

- Criador do grupo é organizador.
- Entrada por `CodigoConvite__c`.
- Papéis: Membro / Organizador; só org promove/rebaixa.
- Grupo precisa manter ao menos um organizador ativo.
- Saída desativa a membresia (`Ativo__c = false`).
