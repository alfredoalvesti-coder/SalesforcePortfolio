Id grupoId = [
  SELECT Id
  FROM Grupo__c
  WHERE Ativo__c = TRUE
  ORDER BY CreatedDate ASC
  LIMIT 1
]
.Id;

Grupo__c grupo = [
  SELECT Id, Name, MaxMembros__c
  FROM Grupo__c
  WHERE Id = :grupoId
];

List<Jogador__c> jogadores = [
  SELECT Id, Name, Apelido__c
  FROM Jogador__c
  WHERE Ativo__c = TRUE
];

Map<Id, MembroGrupo__c> membroByJogador = new Map<Id, MembroGrupo__c>();
for (MembroGrupo__c m : [
  SELECT Id, Jogador__c, Ativo__c, Papel__c
  FROM MembroGrupo__c
  WHERE Grupo__c = :grupoId AND Jogador__c IN :jogadores
]) {
  membroByJogador.put(m.Jogador__c, m);
}

Integer ativosAntes = [
  SELECT COUNT()
  FROM MembroGrupo__c
  WHERE Grupo__c = :grupoId AND Ativo__c = TRUE
];

Integer precisamos = jogadores.size();
Decimal maxAtual = grupo.MaxMembros__c == null ? 20 : grupo.MaxMembros__c;
if (precisamos > maxAtual) {
  update new Grupo__c(Id = grupoId, MaxMembros__c = precisamos);
  System.debug('MaxMembros ajustado para ' + precisamos);
}

List<MembroGrupo__c> toInsert = new List<MembroGrupo__c>();
List<MembroGrupo__c> toUpdate = new List<MembroGrupo__c>();
Integer jaAtivos = 0;
Integer reativados = 0;
Integer criados = 0;

for (Jogador__c j : jogadores) {
  MembroGrupo__c existente = membroByJogador.get(j.Id);
  if (existente != null) {
    if (existente.Ativo__c == true) {
      jaAtivos++;
      continue;
    }
    toUpdate.add(
      new MembroGrupo__c(
        Id = existente.Id,
        Ativo__c = true,
        Papel__c = String.isBlank(existente.Papel__c)
          ? 'Membro'
          : existente.Papel__c
      )
    );
    reativados++;
  } else {
    toInsert.add(
      new MembroGrupo__c(
        Grupo__c = grupoId,
        Jogador__c = j.Id,
        Papel__c = 'Membro',
        Ativo__c = true
      )
    );
    criados++;
  }
}

if (!toUpdate.isEmpty()) {
  update toUpdate;
}
if (!toInsert.isEmpty()) {
  insert toInsert;
}

Integer ativosDepois = [
  SELECT COUNT()
  FROM MembroGrupo__c
  WHERE Grupo__c = :grupoId AND Ativo__c = TRUE
];

System.debug(
  'Grupo=' +
    grupo.Name +
    ' | Jogadores=' +
    jogadores.size() +
    ' | Antes=' +
    ativosAntes +
    ' | JaAtivos=' +
    jaAtivos +
    ' | Reativados=' +
    reativados +
    ' | Criados=' +
    criados +
    ' | Depois=' +
    ativosDepois
);
