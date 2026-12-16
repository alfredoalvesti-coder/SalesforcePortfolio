Grupo__c g = [SELECT Id, Name FROM Grupo__c WHERE Ativo__c = TRUE ORDER BY CreatedDate ASC LIMIT 1];
for (MembroGrupo__c m : [
  SELECT Papel__c, Ativo__c, Jogador__r.Apelido__c, Jogador__r.User__r.Username
  FROM MembroGrupo__c
  WHERE Grupo__c = :g.Id AND Papel__c = 'Organizador'
  ORDER BY Ativo__c DESC
]) {
  System.debug(
    'ORG ativo=' +
      m.Ativo__c +
      ' | ' +
      m.Jogador__r.Apelido__c +
      ' | ' +
      m.Jogador__r.User__r.Username
  );
}

for (Time__c t : [
  SELECT Name, Ordem__c, Sorteio__r.Name, Sorteio__r.Status__c, Sorteio__r.Observacoes__c
  FROM Time__c
  WHERE Sorteio__r.Status__c != 'Anulado'
  ORDER BY Sorteio__r.CreatedDate DESC, Ordem__c
  LIMIT 10
]) {
  Integer c = [
    SELECT COUNT()
    FROM IntegranteTime__c
    WHERE Time__c = :t.Id
  ];
  System.debug(
    t.Sorteio__r.Name +
      ' | ' +
      t.Name +
      ' | membros=' +
      c +
      ' | ' +
      t.Sorteio__r.Observacoes__c
  );
}
