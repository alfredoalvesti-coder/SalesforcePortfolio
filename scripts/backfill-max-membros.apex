List<Grupo__c> rows = [SELECT Id, MaxMembros__c, Name FROM Grupo__c WHERE MaxMembros__c = null];
for (Grupo__c g : rows) {
  g.MaxMembros__c = 20;
}
if (!rows.isEmpty()) {
  update rows;
}
System.debug('Backfilled=' + rows.size());
for (Grupo__c g : [SELECT Name, MaxMembros__c, Ativo__c FROM Grupo__c]) {
  System.debug('G=' + g.Name + ' max=' + g.MaxMembros__c + ' ativo=' + g.Ativo__c);
}
