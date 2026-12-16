# Fase 6 — Sorteio equilibrado 4x4

**Status:** Ativo (`rede-v2`) na vscodeOrg.

## Entregáveis

- `Sorteio__c`, `Time__c`, `IntegranteTime__c`
- `GaleraDaRedeDrawService` — montagem por prioridades + trocas locais
- `GaleraDaRedeDrawServiceTest`
- UI no `galeraDaRedeMatchDetail` (grid responsivo de cards, médias, alertas, reservas recolhíveis, limpar sorteio)

## Quem pode / quando

- Apenas **organizador** do grupo (Apex).
- Partida **Aberta** ou **Encerrada** (regra preservada; revisão futura pendente).
- Apenas jogadores **Presente**.
- Mínimo **8** presentes → times de **4**; excedentes ficam fora do rodízio.

## Algoritmo `rede-v2`

### Prioridades (lexicográficas)

1. Restrições: 4 por time, sem duplicar, todos titulares alocados  
2. Cobertura de rede (`JogaFixoRede` ou função Levantador / secundária)  
3. Equilíbrio técnico (médias / amplitude)  
4. Funções (evitar empilhar a mesma)  
5. Lados preferidos  
6. Aleatoriedade **só em empates** (não aceita degradação grande)

### Fases

- **A** Preparação + `FOR UPDATE` na partida  
- **B** Reservas justas (quem foi titular mais vezes recentemente tende a sair; protege rede)  
- **C** Distribui rede primeiro (1 por time quando houver), depois o restante  
- **D** Otimização por trocas entre pares (limite de rodadas, sem SOQL/DML)  
- **E** Persiste o **novo** sorteio e só então anula anteriores (Savepoint)

### Nota provisória

- Sem avaliações → média **3,0** marcada como provisória (`*`) na UI  
- Não altera avaliações persistidas  

### Histórico de reservas

- Sem objeto novo: conta titularizações em sorteios recentes do **mesmo grupo** (`IntegranteTime__c`)  
- Quem ficou de fora mais vezes tem prioridade para jogar  

## Limitações

- Não garante ótimo matemático global; usa greedy + busca local  
- Partidas com pouquíssimos de rede geram alerta e seguem o sorteio  
- Sorteio em partida Encerrada permanece permitido até decisão de produto  
