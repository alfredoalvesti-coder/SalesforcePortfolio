Id permsetId = [SELECT Id FROM PermissionSet WHERE Name = 'GaleraDaRede_Jogador' LIMIT 1].Id;
List<User> missing = [
  SELECT Id, Username
  FROM User
  WHERE IsActive = true
    AND UserType IN ('CspLitePortal', 'CustomerSuccess', 'PowerCustomerSuccess')
    AND Id NOT IN (
      SELECT AssigneeId
      FROM PermissionSetAssignment
      WHERE PermissionSetId = :permsetId
    )
];
List<PermissionSetAssignment> rows = new List<PermissionSetAssignment>();
for (User u : missing) {
  rows.add(new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = permsetId));
}
if (!rows.isEmpty()) {
  insert rows;
}
System.debug('Assigned=' + rows.size());
for (User u : missing) {
  System.debug(' + ' + u.Username);
}
