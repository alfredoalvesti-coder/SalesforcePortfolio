Id accountId = [SELECT Id FROM Account WHERE Name = 'GaleraDaRede Membros' LIMIT 1].Id;
String stamp = String.valueOf(Datetime.now().getTime());
String email = 'jogador.teste.' + stamp + '@example.com';

Contact c = new Contact(
  FirstName = 'Jogador',
  LastName = 'Teste',
  Email = email,
  AccountId = accountId
);
insert c;

Profile p = [
  SELECT Id
  FROM Profile
  WHERE Name = 'External Apps Login User'
  LIMIT 1
];

User u = new User(
  Username = email,
  Email = email,
  LastName = 'Teste',
  FirstName = 'Jogador',
  Alias = 'jteste',
  TimeZoneSidKey = 'America/Sao_Paulo',
  LocaleSidKey = 'pt_BR',
  EmailEncodingKey = 'UTF-8',
  LanguageLocaleKey = 'pt_BR',
  ProfileId = p.Id,
  ContactId = c.Id
);

try {
  insert u;
  System.debug('USER_OK=' + u.Id + ' EMAIL=' + email);
} catch (Exception e) {
  System.debug('USER_FAIL=' + e.getMessage());
}
