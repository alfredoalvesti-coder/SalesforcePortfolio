@IsTest
private class GaleraDaRedeAuthControllerTest {
  @IsTest
  static void sanitizeStartUrl_acceptsRelativePaths() {
    System.assertEquals(
      '/home',
      GaleraDaRedeAuthController.sanitizeStartUrl('/home')
    );
    System.assertEquals('/', GaleraDaRedeAuthController.sanitizeStartUrl(null));
    System.assertEquals('/', GaleraDaRedeAuthController.sanitizeStartUrl('   '));
    System.assertEquals(
      '/',
      GaleraDaRedeAuthController.sanitizeStartUrl('https://evil.example')
    );
    System.assertEquals(
      '/',
      GaleraDaRedeAuthController.sanitizeStartUrl('//evil.example')
    );
    System.assertEquals(
      '/SelfRegister',
      GaleraDaRedeAuthController.sanitizeStartUrl('/SelfRegister')
    );
  }

  @IsTest
  static void login_requiresUsername() {
    Boolean threw = false;
    try {
      GaleraDaRedeAuthController.login('', 'secret', '/');
    } catch (AuraHandledException e) {
      threw = true;
    }
    System.assert(threw, 'Expected AuraHandledException for blank username');
  }

  @IsTest
  static void login_requiresPassword() {
    Boolean threw = false;
    try {
      GaleraDaRedeAuthController.login('jogador@example.com', '', '/');
    } catch (AuraHandledException e) {
      threw = true;
    }
    System.assert(threw, 'Expected AuraHandledException for blank password');
  }

  @IsTest
  static void login_withCredentials_returnsHandledFailureOutsideSiteContext() {
    Boolean threw = false;
    try {
      GaleraDaRedeAuthController.login(
        'jogador@example.com',
        'SenhaForte1',
        '/home'
      );
    } catch (AuraHandledException e) {
      threw = true;
    }
    // Em contexto de teste, Site.login normalmente falha; o controller
    // deve converter isso em AuraHandledException amigável.
    System.assert(
      threw,
      'Expected AuraHandledException when Site.login is unavailable'
    );
  }
}