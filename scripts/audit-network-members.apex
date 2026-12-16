List<Network> nets = [SELECT Id, Name, UrlPathPrefix FROM Network ORDER BY Name];
System.debug('Networks=' + nets.size());
for (Network n : nets) {
  System.debug('NET ' + n.Name + ' id=' + n.Id + ' path=' + n.UrlPathPrefix);
}

Id netId = null;
for (Network n : nets) {
  if (n.Name != null && n.Name.toLowerCase().contains('galera')) {
    netId = n.Id;
    break;
  }
}
if (netId == null && !nets.isEmpty()) {
  netId = nets[0].Id;
}

List<NetworkMember> members = [
  SELECT Id, MemberId, Member.Username, Member.Name, Member.IsActive,
         Member.UserType, CreatedDate
  FROM NetworkMember
  WHERE NetworkId = :netId
  ORDER BY CreatedDate DESC
];
System.debug('NetworkMembers=' + members.size() + ' networkId=' + netId);

Set<Id> memberUserIds = new Set<Id>();
for (NetworkMember m : members) {
  memberUserIds.add(m.MemberId);
  System.debug(
    'NM=' + m.Member.Username +
    ' | active=' + m.Member.IsActive +
    ' | type=' + m.Member.UserType
  );
}

List<User> portal = [
  SELECT Id, Username, IsActive
  FROM User
  WHERE IsActive = true
    AND UserType IN ('CspLitePortal', 'CustomerSuccess', 'PowerCustomerSuccess')
];
System.debug('PortalUsers=' + portal.size());
for (User u : portal) {
  if (!memberUserIds.contains(u.Id)) {
    System.debug('NOT_IN_NETWORK ' + u.Username);
  }
}

// Membros do único grupo ativo
for (Grupo__c g : [SELECT Id, Name FROM Grupo__c WHERE Ativo__c = TRUE]) {
  List<MembroGrupo__c> mg = [
    SELECT Jogador__r.Apelido__c, Jogador__r.User__r.Username, Papel__c, Ativo__c
    FROM MembroGrupo__c
    WHERE Grupo__c = :g.Id
    ORDER BY CreatedDate
  ];
  System.debug('GRUPO ' + g.Name + ' membros=' + mg.size());
  for (MembroGrupo__c m : mg) {
    System.debug(
      '  M=' + m.Jogador__r.Apelido__c +
      ' | user=' + m.Jogador__r.User__r.Username +
      ' | papel=' + m.Papel__c +
      ' | ativo=' + m.Ativo__c
    );
  }
}
