Id permsetId = [SELECT Id FROM PermissionSet WHERE Name = 'GaleraDaRede_Jogador' LIMIT 1].Id;

List<User> users = [
  SELECT Id, Username, Name, Email, IsActive, UserType, CreatedDate, LastLoginDate,
         ContactId, Profile.Name
  FROM User
  WHERE IsActive = true
    AND UserType IN ('CspLitePortal', 'CustomerSuccess', 'PowerCustomerSuccess')
  ORDER BY CreatedDate DESC
];

Set<Id> userIds = new Set<Id>();
for (User u : users) {
  userIds.add(u.Id);
}

Map<Id, Jogador__c> jogadorByUser = new Map<Id, Jogador__c>();
for (Jogador__c j : [
  SELECT Id, Name, Apelido__c, NomeCompleto__c, User__c, Ativo__c, CreatedDate
  FROM Jogador__c
  WHERE User__c IN :userIds
]) {
  jogadorByUser.put(j.User__c, j);
}

Set<Id> withPs = new Set<Id>();
for (PermissionSetAssignment psa : [
  SELECT AssigneeId FROM PermissionSetAssignment
  WHERE PermissionSetId = :permsetId AND AssigneeId IN :userIds
]) {
  withPs.add(psa.AssigneeId);
}

System.debug('=== USERS PORTAL (' + users.size() + ') ===');
Integer semJogador = 0;
Integer jogadorInativo = 0;
Integer semPermset = 0;
Integer nuncaLogou = 0;
for (User u : users) {
  Jogador__c j = jogadorByUser.get(u.Id);
  Boolean hasJ = j != null;
  Boolean jAtivo = hasJ && j.Ativo__c == true;
  Boolean hasPs = withPs.contains(u.Id);
  if (!hasJ) semJogador++;
  if (hasJ && !jAtivo) jogadorInativo++;
  if (!hasPs) semPermset++;
  if (u.LastLoginDate == null) nuncaLogou++;
  System.debug(
    'U=' + u.Username +
    ' | login=' + u.LastLoginDate +
    ' | permset=' + hasPs +
    ' | jogador=' + (hasJ ? j.Name + '/' + j.Apelido__c + '/ativo=' + j.Ativo__c : 'NONE')
  );
}

Integer totalJogadores = [SELECT COUNT() FROM Jogador__c];
Integer ativos = [SELECT COUNT() FROM Jogador__c WHERE Ativo__c = TRUE];
Integer gruposAtivos = [SELECT COUNT() FROM Grupo__c WHERE Ativo__c = TRUE];
Integer membrosAtivos = [SELECT COUNT() FROM MembroGrupo__c WHERE Ativo__c = TRUE];

System.debug('=== RESUMO ===');
System.debug('UsersPortal=' + users.size());
System.debug('SemJogador=' + semJogador);
System.debug('JogadorInativo=' + jogadorInativo);
System.debug('SemPermset=' + semPermset);
System.debug('NuncaLogou=' + nuncaLogou);
System.debug('JogadorTotal=' + totalJogadores + ' Ativos=' + ativos);
System.debug('GruposAtivos=' + gruposAtivos + ' MembrosAtivos=' + membrosAtivos);

System.debug('=== TODOS JOGADORES ===');
for (Jogador__c j : [
  SELECT Id, Name, Apelido__c, User__c, User__r.Username, Ativo__c, CreatedDate
  FROM Jogador__c
  ORDER BY CreatedDate DESC
]) {
  System.debug(
    'J=' + j.Name + '/' + j.Apelido__c +
    ' | ativo=' + j.Ativo__c +
    ' | user=' + j.User__r.Username
  );
}
