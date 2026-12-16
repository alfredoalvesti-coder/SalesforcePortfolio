Id permsetId = [SELECT Id FROM PermissionSet WHERE Name = 'GaleraDaRede_Jogador' LIMIT 1].Id;

List<User> community = [
  SELECT Id, Username, Name, UserType, Profile.Name, IsActive
  FROM User
  WHERE IsActive = true
    AND (
      UserType IN ('CspLitePortal', 'CustomerSuccess', 'PowerCustomerSuccess')
      OR Profile.Name LIKE '%External%'
      OR Profile.Name LIKE '%Login%'
      OR Profile.Name LIKE '%Community%'
      OR Profile.Name LIKE '%Customer%'
      OR Profile.Name LIKE '%Partner%'
    )
  ORDER BY CreatedDate DESC
];

Set<Id> hasPs = new Set<Id>();
for (PermissionSetAssignment psa : [
  SELECT AssigneeId
  FROM PermissionSetAssignment
  WHERE PermissionSetId = :permsetId AND AssigneeId IN :community
]) {
  hasPs.add(psa.AssigneeId);
}

List<PermissionSetAssignment> toInsert = new List<PermissionSetAssignment>();
Integer missing = 0;
for (User u : community) {
  Boolean ok = hasPs.contains(u.Id);
  System.debug(
    'USER ' +
      u.Username +
      ' | type=' +
      u.UserType +
      ' | profile=' +
      u.Profile.Name +
      ' | permset=' +
      ok
  );
  if (!ok) {
    missing++;
    toInsert.add(
      new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = permsetId)
    );
  }
}

if (!toInsert.isEmpty()) {
  insert toInsert;
}
System.debug('CommunityUsers=' + community.size() + ' AssignedNow=' + toInsert.size() + ' WereMissing=' + missing);
