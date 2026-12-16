/**
 * Serviço de identidade do jogador GaleraDaRede.
 */
public with sharing class GaleraDaRedePlayerService {
  public class PlayerServiceException extends Exception {
  }

  public static final String FUNCAO_LEVANTADOR = 'Levantador';
  public static final String FUNCAO_PONTEIRO = 'Ponteiro';
  public static final String FUNCAO_LIBERO = 'Libero';
  public static final Set<String> FUNCOES_VALIDAS = new Set<String>{
    FUNCAO_LEVANTADOR,
    FUNCAO_PONTEIRO,
    FUNCAO_LIBERO
  };

  /**
   * Garante um Jogador__c para o usuário informado (idempotente).
   */
  public static Jogador__c ensureJogadorForUser(Id userId) {
    if (userId == null) {
      throw new PlayerServiceException('Usuário inválido.');
    }

    // Bootstrap de identidade em SYSTEM_MODE: self-reg pode chegar aqui
    // antes do permset (atribuído via Platform Event assíncrono).
    List<Jogador__c> existentes = [
      SELECT
        Id,
        Name,
        Apelido__c,
        NomeCompleto__c,
        User__c,
        Contact__c,
        LadoPreferido__c,
        Funcoes__c,
        FuncaoPrincipal__c,
        JogaFixoRede__c,
        Ativo__c,
        FotoDocumentId__c
      FROM Jogador__c
      WHERE User__c = :userId
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    if (!existentes.isEmpty()) {
      return existentes[0];
    }

    User usuario = [
      SELECT Id, Name, FirstName, LastName, ContactId
      FROM User
      WHERE Id = :userId
      WITH SYSTEM_MODE
      LIMIT 1
    ];

    String apelido = resolveApelido(usuario);
    Jogador__c novo = new Jogador__c(
      Apelido__c = apelido,
      NomeCompleto__c = usuario.Name,
      User__c = usuario.Id,
      Contact__c = usuario.ContactId,
      LadoPreferido__c = 'Ambos',
      JogaFixoRede__c = false,
      Ativo__c = true
    );
    insert as system novo;

    return [
      SELECT
        Id,
        Name,
        Apelido__c,
        NomeCompleto__c,
        User__c,
        Contact__c,
        LadoPreferido__c,
        Funcoes__c,
        FuncaoPrincipal__c,
        JogaFixoRede__c,
        Ativo__c,
        FotoDocumentId__c
      FROM Jogador__c
      WHERE Id = :novo.Id
      WITH SYSTEM_MODE
      LIMIT 1
    ];
  }

  public static Jogador__c ensureJogadorForCurrentUser() {
    GaleraDaRedeUserPermsetService.ensureCurrentUserHasJogadorPermset();
    return syncFotoFromLinks(ensureJogadorForUser(UserInfo.getUserId()));
  }

  /**
   * Atualiza perfil do jogador do usuário corrente.
   */
  public static Jogador__c updateCurrentProfile(
    String apelido,
    String nomeCompleto,
    String ladoPreferido,
    List<String> funcoes,
    String funcaoPrincipal,
    Boolean jogaFixoRede
  ) {
    Jogador__c jogador = ensureJogadorForCurrentUser();
    if (String.isBlank(apelido)) {
      throw new PlayerServiceException('Informe o apelido.');
    }
    String apelidoLimpo = apelido.trim();
    if (apelidoLimpo.length() > 80) {
      throw new PlayerServiceException('Apelido deve ter no máximo 80 caracteres.');
    }

    Set<String> ladosValidos = new Set<String>{
      'Esquerdo',
      'Direito',
      'Meio',
      'Ambos'
    };
    String lado = String.isBlank(ladoPreferido) ? 'Ambos' : ladoPreferido.trim();
    if (!ladosValidos.contains(lado)) {
      throw new PlayerServiceException('Lado preferido inválido.');
    }

    String nomeLimpo = nomeCompleto == null ? null : nomeCompleto.trim();
    if (nomeLimpo != null && nomeLimpo.length() > 120) {
      throw new PlayerServiceException(
        'Nome completo deve ter no máximo 120 caracteres.'
      );
    }

    Set<String> funcoesLimpas = normalizeFuncoes(funcoes);
    if (funcoesLimpas.isEmpty()) {
      throw new PlayerServiceException(
        'Selecione pelo menos uma função em quadra.'
      );
    }
    String principal = String.isBlank(funcaoPrincipal)
      ? null
      : funcaoPrincipal.trim();
    if (String.isBlank(principal)) {
      throw new PlayerServiceException('Informe a função principal.');
    }
    if (!FUNCOES_VALIDAS.contains(principal)) {
      throw new PlayerServiceException('Função principal inválida.');
    }
    if (!funcoesLimpas.contains(principal)) {
      throw new PlayerServiceException(
        'A função principal deve estar entre as funções selecionadas.'
      );
    }

    List<String> funcoesOrdered = new List<String>();
    for (String codigo : new List<String>{
      FUNCAO_LEVANTADOR,
      FUNCAO_PONTEIRO,
      FUNCAO_LIBERO
    }) {
      if (funcoesLimpas.contains(codigo)) {
        funcoesOrdered.add(codigo);
      }
    }

    jogador.Apelido__c = apelidoLimpo;
    jogador.NomeCompleto__c = nomeLimpo;
    jogador.LadoPreferido__c = lado;
    jogador.Funcoes__c = String.join(funcoesOrdered, ';');
    jogador.FuncaoPrincipal__c = principal;
    jogador.JogaFixoRede__c = jogaFixoRede == true;
    update as user jogador;

    return ensureJogadorForCurrentUser();
  }

  public static List<String> parseFuncoes(String funcoesRaw) {
    List<String> result = new List<String>();
    if (String.isBlank(funcoesRaw)) {
      return result;
    }
    for (String token : funcoesRaw.split(';')) {
      String limpo = token == null ? '' : token.trim();
      if (FUNCOES_VALIDAS.contains(limpo) && !result.contains(limpo)) {
        result.add(limpo);
      }
    }
    return result;
  }

  public static String labelFuncao(String codigo) {
    if (codigo == FUNCAO_LEVANTADOR) {
      return 'Levantador (rede)';
    }
    if (codigo == FUNCAO_PONTEIRO) {
      return 'Ponteiro (atacante)';
    }
    if (codigo == FUNCAO_LIBERO) {
      return 'Líbero / Defensor';
    }
    return codigo;
  }

  private static Set<String> normalizeFuncoes(List<String> funcoes) {
    Set<String> limpas = new Set<String>();
    if (funcoes == null) {
      return limpas;
    }
    for (String raw : funcoes) {
      if (String.isBlank(raw)) {
        continue;
      }
      String limpo = raw.trim();
      if (!FUNCOES_VALIDAS.contains(limpo)) {
        throw new PlayerServiceException('Função inválida: ' + limpo);
      }
      limpas.add(limpo);
    }
    return limpas;
  }

  /**
   * Associa uma foto (ContentDocument) ao jogador corrente.
   * Confia no Id retornado pelo lightning-file-upload (sem exigir SOQL em ContentDocument).
   */
  public static Jogador__c setFotoForCurrentUser(Id contentDocumentId) {
    if (contentDocumentId == null) {
      throw new PlayerServiceException('Arquivo de foto inválido.');
    }

    Jogador__c jogador = ensureJogadorForUser(UserInfo.getUserId());
    jogador.FotoDocumentId__c = String.valueOf(contentDocumentId);
    update as user jogador;

    ensureContentLinkedToJogador(jogador.Id, contentDocumentId);
    shareContentWithNetwork(contentDocumentId);
    return syncFotoFromLinks(ensureJogadorForUser(UserInfo.getUserId()));
  }

  public static List<Habilidade__c> listActiveHabilidades() {
    return [
      SELECT Id, Name, Codigo__c, Ordem__c, Ativo__c, Descricao__c
      FROM Habilidade__c
      WHERE Ativo__c = TRUE
      WITH USER_MODE
      ORDER BY Ordem__c ASC NULLS LAST, Name ASC
    ];
  }

  /**
   * URL de rendition para &lt;img&gt; em Experience Cloud.
   */
  public static String buildFotoUrl(String fotoDocumentId) {
    if (String.isBlank(fotoDocumentId)) {
      return null;
    }
    Id docId;
    try {
      docId = Id.valueOf(fotoDocumentId);
    } catch (Exception e) {
      return null;
    }

    List<ContentVersion> versions = [
      SELECT Id
      FROM ContentVersion
      WHERE ContentDocumentId = :docId AND IsLatest = TRUE
      LIMIT 1
    ];
    if (!versions.isEmpty()) {
      return '/sfc/servlet.shepherd/version/renditionDownload?rendition=THUMB720BY480&versionId=' +
        String.valueOf(versions[0].Id);
    }
    return '/sfc/servlet.shepherd/document/download/' + String.valueOf(docId);
  }

  /**
   * Se o upload criou o File no registro mas o campo ainda está vazio, sincroniza.
   */
  private static Jogador__c syncFotoFromLinks(Jogador__c jogador) {
    if (jogador == null) {
      return null;
    }
    if (String.isNotBlank(jogador.FotoDocumentId__c)) {
      return jogador;
    }

    List<ContentDocumentLink> links = [
      SELECT ContentDocumentId
      FROM ContentDocumentLink
      WHERE LinkedEntityId = :jogador.Id
      ORDER BY SystemModstamp DESC
      LIMIT 1
    ];
    if (links.isEmpty()) {
      return jogador;
    }

    jogador.FotoDocumentId__c = String.valueOf(links[0].ContentDocumentId);
    update as user jogador;
    shareContentWithNetwork(links[0].ContentDocumentId);
    return ensureJogadorForUser(UserInfo.getUserId());
  }

  private static void ensureContentLinkedToJogador(
    Id jogadorId,
    Id contentDocumentId
  ) {
    List<ContentDocumentLink> existentes = [
      SELECT Id
      FROM ContentDocumentLink
      WHERE ContentDocumentId = :contentDocumentId AND LinkedEntityId = :jogadorId
      LIMIT 1
    ];
    if (!existentes.isEmpty()) {
      return;
    }
    insert as user new ContentDocumentLink(
      ContentDocumentId = contentDocumentId,
      LinkedEntityId = jogadorId,
      ShareType = 'V',
      Visibility = 'AllUsers'
    );
  }

  private static void shareContentWithNetwork(Id contentDocumentId) {
    Id networkId = Network.getNetworkId();
    if (networkId == null) {
      List<Network> redes = [
        SELECT Id
        FROM Network
        WHERE Name = 'GaleraDaRede'
        LIMIT 1
      ];
      if (redes.isEmpty()) {
        return;
      }
      networkId = redes[0].Id;
    }

    List<ContentDocumentLink> existentes = [
      SELECT Id
      FROM ContentDocumentLink
      WHERE ContentDocumentId = :contentDocumentId AND LinkedEntityId = :networkId
      LIMIT 1
    ];
    if (!existentes.isEmpty()) {
      return;
    }
    try {
      insert new ContentDocumentLink(
        ContentDocumentId = contentDocumentId,
        LinkedEntityId = networkId,
        ShareType = 'V',
        Visibility = 'AllUsers'
      );
    } catch (DmlException e) {
      // Rede/arquivo já compartilhado ou permissão insuficiente — não bloqueia o perfil.
    }
  }

  @TestVisible
  private static String resolveApelido(User usuario) {
    if (String.isNotBlank(usuario.FirstName)) {
      return usuario.FirstName.trim();
    }
    if (String.isNotBlank(usuario.LastName)) {
      return usuario.LastName.trim();
    }
    if (String.isNotBlank(usuario.Name)) {
      return usuario.Name.trim().left(80);
    }
    return 'Jogador';
  }
}