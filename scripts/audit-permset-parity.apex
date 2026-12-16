Id permsetId = [SELECT Id FROM PermissionSet WHERE Name = 'GaleraDaRede_Jogador' LIMIT 1].Id;

List<PermissionSetLicenseAssign> unused;

List<User> community = [
  SELECT Id, Username, Name, IsActive, UserType, Profile.Name
  FROM User
  WHERE IsActive = true
    AND UserType IN ('CspLitePortal', 'CustomerSuccess', 'PowerCustomerSuccess')
  ORDER BY Username
];

Set<Id> userIds = new Set<Id>();
for (User u : community) {
  userIds.add(u.Id);
}

// Todas as PSAs desses users
Map<Id, Set<String>> psByUser = new Map<Id, Set<String>>();
for (Id uid : userIds) {
  psByUser.put(uid, new Set<String>());
}
for (PermissionSetAssignment psa : [
  SELECT AssigneeId, PermissionSet.Name, PermissionSet.Label, PermissionSet.IsOwnedByProfile
  FROM PermissionSetAssignment
  WHERE AssigneeId IN :userIds AND PermissionSet.IsOwnedByProfile = false
]) {
  psByUser.get(psa.AssigneeId).add(psa.PermissionSet.Name);
}

Map<Id, Jogador__c> jogadorByUser = new Map<Id, Jogador__c>();
for (Jogador__c j : [
  SELECT Id, Name, Apelido__c, User__c, Ativo__c
  FROM Jogador__c
  WHERE User__c IN :userIds
]) {
  jogadorByUser.put(j.User__c, j);
}

Id grupoId = [
  SELECT Id FROM Grupo__c WHERE Ativo__c = TRUE ORDER BY CreatedDate ASC LIMIT 1
].Id;
Set<Id> jogadorIds = new Set<Id>();
for (Jogador__c j : jogadorByUser.values()) {
  jogadorIds.add(j.Id);
}
Set<Id> membrosGrupo = new Set<Id>();
for (MembroGrupo__c m : [
  SELECT Jogador__c
  FROM MembroGrupo__c
  WHERE Grupo__c = :grupoId AND Ativo__c = TRUE AND Jogador__c IN :jogadorIds
]) {
  membrosGrupo.add(m.Jogador__c);
}

// Conjunto de referência = união de todos os permsets não-profile
Set<String> expected = new Set<String>();
for (Set<String> names : psByUser.values()) {
  expected.addAll(names);
}
System.debug('ExpectedPermsets=' + expected);

Integer okAll = 0;
Integer missingPs = 0;
Integer missingJogador = 0;
Integer missingGrupo = 0;

for (User u : community) {
  Set<String> have = psByUser.get(u.Id);
  Set<String> lack = new Set<String>(expected);
  lack.removeAll(have);
  Jogador__c j = jogadorByUser.get(u.Id);
  Boolean inGrupo = j != null && membrosGrupo.contains(j.Id);
  Boolean hasGdr = have.contains('GaleraDaRede_Jogador');

  if (!lack.isEmpty()) {
    missingPs++;
  }
  if (j == null || j.Ativo__c != true) {
    missingJogador++;
  }
  if (!inGrupo) {
    missingGrupo++;
  }
  if (lack.isEmpty() && j != null && j.Ativo__c == true && inGrupo) {
    okAll++;
  }

  System.debug(
    'U=' +
      u.Username +
      ' | GDR_Jogador=' +
      hasGdr +
      ' | permsets=' +
      have +
      ' | faltando=' +
      lack +
      ' | jogador=' +
      (j == null ? 'NONE' : j.Name + '/' + j.Apelido__c) +
      ' | noGrupo=' +
      inGrupo
  );
}

System.debug(
  'RESUMO users=' +
    community.size() +
    ' okCompletos=' +
    okAll +
    ' faltandoAlgumPermset=' +
    missingPs +
    ' semJogador=' +
    missingJogador +
    ' foraGrupo=' +
    missingGrupo
);
