List<Jogador__c> rows = [
  SELECT Id, Apelido__c, NomeCompleto__c, User__c, User__r.Name, User__r.FirstName, User__r.LastName
  FROM Jogador__c
  WHERE User__c != null
];
List<Jogador__c> updates = new List<Jogador__c>();
for (Jogador__c j : rows) {
  String first = (j.User__r.FirstName == null ? '' : j.User__r.FirstName.trim());
  String last = (j.User__r.LastName == null ? '' : j.User__r.LastName.trim());
  String composed = (first + ' ' + last).trim();
  if (String.isBlank(composed)) {
    composed = j.User__r.Name;
  }
  if (String.isBlank(composed)) {
    continue;
  }
  String current = j.NomeCompleto__c == null ? '' : j.NomeCompleto__c.trim();
  // Atualiza se vazio, igual ao apelido, ou só um token (sem sobrenome)
  Boolean needs =
    String.isBlank(current) ||
    current.equalsIgnoreCase(j.Apelido__c) ||
    !current.contains(' ');
  if (needs && !composed.equals(current)) {
    j.NomeCompleto__c = composed.left(255);
    updates.add(j);
    System.debug('FIX ' + j.Apelido__c + ' -> ' + j.NomeCompleto__c);
  } else {
    System.debug('OK ' + j.Apelido__c + ' = ' + current);
  }
}
if (!updates.isEmpty()) {
  update updates;
}
System.debug('Updated=' + updates.size());
