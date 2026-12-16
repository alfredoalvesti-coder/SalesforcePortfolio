List<Sorteio__c> ss = [
  SELECT Id, Name, Status__c, Observacoes__c, CreatedDate, Partida__r.Name
  FROM Sorteio__c
  WHERE Status__c != 'Anulado'
  ORDER BY CreatedDate DESC
  LIMIT 3
];
for (Sorteio__c s : ss) {
  List<Time__c> times = [
    SELECT Id, Name, Ordem__c
    FROM Time__c
    WHERE Sorteio__c = :s.Id
    ORDER BY Ordem__c
  ];
  System.debug(
    'SORTEIO=' +
      s.Name +
      ' obs=' +
      s.Observacoes__c +
      ' created=' +
      s.CreatedDate +
      ' times=' +
      times.size()
  );
  for (Time__c t : times) {
    Integer c = [SELECT COUNT() FROM IntegranteTime__c WHERE Time__c = :t.Id];
    System.debug(
      '  TIME=' + t.Name + ' ordem=' + t.Ordem__c + ' membros=' + c
    );
  }
}
