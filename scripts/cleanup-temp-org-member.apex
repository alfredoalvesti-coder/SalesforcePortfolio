Jogador__c me = [
  SELECT Id, Apelido__c, User__r.Username
  FROM Jogador__c
  WHERE User__c = :UserInfo.getUserId()
  LIMIT 1
];
System.debug('ME=' + me.Apelido__c + ' user=' + me.User__r.Username);

// Remove memberships do usuário interno da CLI (não é portal).
List<MembroGrupo__c> mems = [
  SELECT Id, Grupo__r.Name, Papel__c
  FROM MembroGrupo__c
  WHERE Jogador__c = :me.Id AND Ativo__c = TRUE
];
for (MembroGrupo__c m : mems) {
  System.debug('DEACTIVATE=' + m.Grupo__r.Name + ' papel=' + m.Papel__c);
  m.Ativo__c = false;
}
if (!mems.isEmpty()) {
  update mems;
}
