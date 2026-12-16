/**
 * Autenticação nativa do Experience Cloud via Site.login.
 * Não armazena senhas; delega ao mecanismo padrão da plataforma.
 */
public without sharing class GaleraDaRedeAuthController {
  /**
   * Autentica o usuário no Experience Cloud e devolve a URL de redirecionamento.
   * @param username E-mail ou nome de usuário da comunidade
   * @param password Senha (transmitida apenas nesta chamada; não é persistida)
   * @param startUrl Caminho relativo pós-login (ex.: /)
   */
  @AuraEnabled
  public static String login(
    String username,
    String password,
    String startUrl
  ) {
    if (String.isBlank(username) || String.isBlank(password)) {
      throw new AuraHandledException(
        'Informe e-mail (ou usuário) e senha para continuar.'
      );
    }

    try {
      System.PageReference loginRef = Site.login(
        username.trim(),
        password,
        sanitizeStartUrl(startUrl)
      );
      if (loginRef == null) {
        throw new AuraHandledException(
          'Não foi possível entrar. Verifique seus dados e tente novamente.'
        );
      }
      return loginRef.getUrl();
    } catch (AuraHandledException e) {
      throw e;
    } catch (Exception e) {
      throw new AuraHandledException(
        'Não foi possível entrar. Verifique seus dados e tente novamente.'
      );
    }
  }

  @TestVisible
  private static String sanitizeStartUrl(String startUrl) {
    if (String.isBlank(startUrl)) {
      return '/';
    }
    String trimmed = startUrl.trim();
    if (
      trimmed.startsWith('/') &&
      !trimmed.startsWith('//') &&
      !trimmed.contains('://')
    ) {
      return trimmed;
    }
    return '/';
  }
}