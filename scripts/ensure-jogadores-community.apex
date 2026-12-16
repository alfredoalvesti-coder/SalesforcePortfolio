Id permsetId = [SELECT Id FROM PermissionSet WHERE Name = 'GaleraDaRede_Jogador' LIMIT 1].Id;

List<User> community = [
  SELECT Id, Username, Name, FirstName, LastName, ContactId, IsActive, UserType
  FROM User
  WHERE IsActive = true
    AND UserType IN ('CspLitePortal', 'CustomerSuccess', 'PowerCustomerSuccess')
  ORDER BY CreatedDate DESC
];

Set<Id> userIds = new Set<Id>();
for (User u : community) {
  userIds.add(u.Id);
}

Map<Id, Jogador__c> jogadorByUser = new Map<Id, Jogador__c>();
for (Jogador__c j : [
  SELECT Id, User__c, Ativo__c, Apelido__c, Name
  FROM Jogador__c
  WHERE User__c IN :userIds
]) {
  jogadorByUser.put(j.User__c, j);
}

Set<Id> withPs = new Set<Id>();
for (PermissionSetAssignment psa : [
  SELECT AssigneeId
  FROM PermissionSetAssignment
  WHERE PermissionSetId = :permsetId AND AssigneeId IN :userIds
]) {
  withPs.add(psa.AssigneeId);
}

List<Jogador__c> toCreate = new List<Jogador__c>();
Integer semJogador = 0;
Integer semPermset = 0;

for (User u : community) {
  Boolean hasPs = withPs.contains(u.Id);
  Jogador__c j = jogadorByUser.get(u.Id);
  Boolean hasJ = j != null;
  if (!hasPs) {
    semPermset++;
  }
  if (!hasJ) {
    semJogador++;
    String apelido = String.isNotBlank(u.FirstName)
      ? u.FirstName
      : (String.isNotBlank(u.Name) ? u.Name.left(80) : 'Jogador');
    toCreate.add(
      new Jogador__c(
        Apelido__c = apelido,
        NomeCompleto__c = u.Name,
        User__c = u.Id,
        Contact__c = u.ContactId,
        LadoPreferido__c = 'Ambos',
        Ativo__c = true
      )
    );
    System.debug('CREATE_JOGADOR ' + u.Username + ' apelido=' + apelido);
  } else {
    System.debug(
      'OK ' +
        u.Username +
        ' | permset=' +
        hasPs +
        ' | jogador=' +
        j.Name +
        '/' +
        j.Apelido__c
    );
  }
}

if (!toCreate.isEmpty()) {
  insert toCreate;
}

System.debug(
  'PortalUsers=' +
    community.size() +
    ' SemPermset=' +
    semPermset +
    ' SemJogador=' +
    semJogador +
    ' JogadoresCriados=' +
    toCreate.size()
);
