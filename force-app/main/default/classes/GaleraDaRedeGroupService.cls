/**
 * Serviço de grupos e organizadores GaleraDaRede.
 */
public with sharing class GaleraDaRedeGroupService {
  public class GroupServiceException extends Exception {
  }

  public static final String PAPEL_MEMBRO = 'Membro';
  public static final String PAPEL_ORGANIZADOR = 'Organizador';
  public static final Integer DEFAULT_MAX_MEMBROS = 20;
  public static final Integer MIN_MAX_MEMBROS = 2;
  public static final Integer HARD_MAX_MEMBROS = 200;

  public static Grupo__c createGrupo(String nome, String descricao) {
    return createGrupo(nome, descricao, null);
  }

  public static Grupo__c createGrupo(
    String nome,
    String descricao,
    Decimal maxMembros
  ) {
    Jogador__c jogador = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    String nomeLimpo = requireNome(nome);

    String descricaoLimpa = normalizeDescricao(descricao);
    Grupo__c grupo = new Grupo__c(
      Name = nomeLimpo,
      Descricao__c = descricaoLimpa,
      Ativo__c = true,
      MaxMembros__c = normalizeMaxMembros(maxMembros),
      CodigoConvite__c = generateInviteCode(),
      CriadoPorJogador__c = jogador.Id
    );
    insert as user grupo;

    insert as user new MembroGrupo__c(
      Grupo__c = grupo.Id,
      Jogador__c = jogador.Id,
      Papel__c = PAPEL_ORGANIZADOR,
      Ativo__c = true
    );

    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_GRUPO,
      grupo.Id,
      null
    );
    return queryGrupo(grupo.Id);
  }

  public static List<MembroGrupo__c> listMinhasMembresias() {
    Jogador__c jogador = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    return [
      SELECT
        Id,
        Papel__c,
        Ativo__c,
        Grupo__c,
        Grupo__r.Name,
        Grupo__r.Descricao__c,
        Grupo__r.Ativo__c,
        Grupo__r.MaxMembros__c,
        Grupo__r.CodigoConvite__c,
        Grupo__r.CriadoPorJogador__c
      FROM MembroGrupo__c
      WHERE Jogador__c = :jogador.Id AND Ativo__c = TRUE AND Grupo__r.Ativo__c = TRUE
      WITH SYSTEM_MODE
      ORDER BY Grupo__r.Name ASC
    ];
  }

  public static List<Grupo__c> listActiveGrupos() {
    GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    return [
      SELECT
        Id,
        Name,
        Descricao__c,
        Ativo__c,
        MaxMembros__c,
        CodigoConvite__c,
        CriadoPorJogador__c
      FROM Grupo__c
      WHERE Ativo__c = TRUE
      WITH SYSTEM_MODE
      ORDER BY Name ASC
      LIMIT 2000
    ];
  }

  public static Map<Id, MembroGrupo__c> mapMinhaMembresiaByGrupo(
    Set<Id> grupoIds
  ) {
    Map<Id, MembroGrupo__c> byGrupo = new Map<Id, MembroGrupo__c>();
    if (grupoIds == null || grupoIds.isEmpty()) {
      return byGrupo;
    }
    Jogador__c jogador = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    for (MembroGrupo__c membro : [
      SELECT Id, Papel__c, Ativo__c, Grupo__c
      FROM MembroGrupo__c
      WHERE
        Jogador__c = :jogador.Id
        AND Grupo__c IN :grupoIds
        AND Ativo__c = TRUE
      WITH SYSTEM_MODE
    ]) {
      byGrupo.put(membro.Grupo__c, membro);
    }
    return byGrupo;
  }

  public static Grupo__c getGrupo(Id grupoId) {
    GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    return requireActiveGrupo(grupoId);
  }

  public static Boolean isCurrentUserMember(Id grupoId) {
    try {
      requireMyMembership(grupoId);
      return true;
    } catch (GroupServiceException e) {
      return false;
    }
  }

  public static List<MembroGrupo__c> listMembros(Id grupoId) {
    return listMembrosPaged(grupoId, null, 1, 200).records;
  }

  public static Integer countMembrosAtivos(Id grupoId) {
    if (grupoId == null) {
      return 0;
    }
    return [
      SELECT COUNT()
      FROM MembroGrupo__c
      WHERE Grupo__c = :grupoId AND Ativo__c = TRUE
      WITH SYSTEM_MODE
    ];
  }

  public static Map<Id, Integer> countMembrosByGrupo(Set<Id> grupoIds) {
    Map<Id, Integer> result = new Map<Id, Integer>();
    if (grupoIds == null || grupoIds.isEmpty()) {
      return result;
    }
    for (Id gId : grupoIds) {
      result.put(gId, 0);
    }
    for (AggregateResult ar : [
      SELECT Grupo__c gId, COUNT(Id) cnt
      FROM MembroGrupo__c
      WHERE Grupo__c IN :grupoIds AND Ativo__c = TRUE
      WITH SYSTEM_MODE
      GROUP BY Grupo__c
    ]) {
      result.put((Id) ar.get('gId'), Integer.valueOf(ar.get('cnt')));
    }
    return result;
  }

  public class MemberPage {
    public List<MembroGrupo__c> records;
    public Integer totalCount;
    public Integer pageNumber;
    public Integer pageSize;
    public Boolean hasMore;
  }

  public static MemberPage listMembrosPaged(
    Id grupoId,
    String searchTerm,
    Integer pageNumber,
    Integer pageSize
  ) {
    requireActiveGrupo(grupoId);
    Integer size = normalizePageSize(pageSize);
    Integer page = pageNumber == null || pageNumber < 1 ? 1 : pageNumber;
    String likeTerm = buildLikeTerm(searchTerm);

    List<MembroGrupo__c> allRows;
    if (likeTerm == null) {
      allRows = [
        SELECT
          Id,
          Papel__c,
          Ativo__c,
          Jogador__c,
          Jogador__r.Name,
          Jogador__r.Apelido__c,
          Jogador__r.NomeCompleto__c,
          Jogador__r.FotoDocumentId__c
        FROM MembroGrupo__c
        WHERE Grupo__c = :grupoId AND Ativo__c = TRUE
        WITH SYSTEM_MODE
        ORDER BY Papel__c DESC, Jogador__r.Apelido__c ASC
        LIMIT 2000
      ];
    } else {
      allRows = [
        SELECT
          Id,
          Papel__c,
          Ativo__c,
          Jogador__c,
          Jogador__r.Name,
          Jogador__r.Apelido__c,
          Jogador__r.NomeCompleto__c,
          Jogador__r.FotoDocumentId__c
        FROM MembroGrupo__c
        WHERE
          Grupo__c = :grupoId
          AND Ativo__c = TRUE
          AND (
            Jogador__r.Apelido__c LIKE :likeTerm
            OR Jogador__r.NomeCompleto__c LIKE :likeTerm
          )
        WITH SYSTEM_MODE
        ORDER BY Papel__c DESC, Jogador__r.Apelido__c ASC
        LIMIT 2000
      ];
    }

    MemberPage result = new MemberPage();
    result.totalCount = allRows.size();
    result.pageNumber = page;
    result.pageSize = size;
    result.records = sliceList(allRows, page, size);
    result.hasMore = (page - 1) * size + result.records.size() < result.totalCount;
    return result;
  }

  private static Integer normalizePageSize(Integer pageSize) {
    if (pageSize == null || pageSize < 1) {
      return 12;
    }
    return Math.min(pageSize, 50);
  }

  private static String buildLikeTerm(String searchTerm) {
    if (String.isBlank(searchTerm)) {
      return null;
    }
    String cleaned = searchTerm.trim().replace('%', '').replace('_', '');
    if (cleaned.length() > 80) {
      cleaned = cleaned.substring(0, 80);
    }
    if (String.isBlank(cleaned)) {
      return null;
    }
    return '%' + cleaned + '%';
  }

  private static List<MembroGrupo__c> sliceList(
    List<MembroGrupo__c> rows,
    Integer page,
    Integer size
  ) {
    List<MembroGrupo__c> pageRows = new List<MembroGrupo__c>();
    Integer offsetRows = (page - 1) * size;
    for (Integer i = offsetRows; i < rows.size() && pageRows.size() < size; i++) {
      pageRows.add(rows[i]);
    }
    return pageRows;
  }

  public static MembroGrupo__c joinByCodigo(String codigo) {
    String codigoLimpo = sanitizeInviteCode(codigo);
    if (String.isBlank(codigoLimpo)) {
      throw new GroupServiceException('Informe o código de convite.');
    }

    // OWD externo de Grupo__c é Private: with sharing / USER_MODE escondem
    // o grupo do convidado. O código é o segredo; lookup + membership + share
    // rodam sem sharing.
    InviteAccess access = new InviteAccess();
    Grupo__c grupo = access.findActiveByCode(codigoLimpo);
    if (grupo == null) {
      throw new GroupServiceException('Código de convite inválido.');
    }

    Jogador__c jogador = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();

    MembroGrupo__c existente = access.findMembership(grupo.Id, jogador.Id);
    if (existente != null) {
      if (existente.Ativo__c) {
        throw new GroupServiceException('Você já faz parte deste grupo.');
      }
      assertHasMemberCapacity(grupo);
      existente.Ativo__c = true;
      existente.Papel__c = PAPEL_MEMBRO;
      access.saveMembership(existente);
      GaleraDaRedeRefreshBus.publish(
        GaleraDaRedeRefreshBus.TIPO_MEMBRO,
        grupo.Id,
        null
      );
      return existente;
    }

    assertHasMemberCapacity(grupo);
    MembroGrupo__c novo = new MembroGrupo__c(
      Grupo__c = grupo.Id,
      Jogador__c = jogador.Id,
      Papel__c = PAPEL_MEMBRO,
      Ativo__c = true
    );
    access.saveMembership(novo);
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_MEMBRO,
      grupo.Id,
      null
    );
    return novo;
  }

  public static Grupo__c updateMaxMembros(Id grupoId, Decimal maxMembros) {
    MembroGrupo__c eu = requireMyMembership(grupoId);
    if (!isOrganizador(eu)) {
      throw new GroupServiceException(
        'Apenas organizadores podem alterar o máximo de membros.'
      );
    }
    Grupo__c grupo = requireActiveGrupo(grupoId);
    Integer novoMax = normalizeMaxMembros(maxMembros);
    Integer atuais = countMembrosAtivos(grupoId);
    if (novoMax < atuais) {
      throw new GroupServiceException(
        'Já existem ' +
          atuais +
          ' membros. Defina um máximo igual ou maior.'
      );
    }
    grupo.MaxMembros__c = novoMax;
    update as user grupo;
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_GRUPO,
      grupo.Id,
      null
    );
    return queryGrupo(grupo.Id);
  }

  public static void leaveGrupo(Id grupoId) {
    MembroGrupo__c meu = requireMyMembership(grupoId);
    if (isOrganizador(meu) && countOrganizadoresAtivos(grupoId) <= 1) {
      throw new GroupServiceException(
        'É preciso ter outro organizador antes de sair do grupo.'
      );
    }
    update as user new MembroGrupo__c(Id = meu.Id, Ativo__c = false);
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_MEMBRO,
      grupoId,
      null
    );
  }

  public static MembroGrupo__c setPapel(Id membroId, String papel) {
    if (membroId == null) {
      throw new GroupServiceException('Membro inválido.');
    }
    String papelLimpo = papel == null ? '' : papel.trim();
    if (papelLimpo != PAPEL_MEMBRO && papelLimpo != PAPEL_ORGANIZADOR) {
      throw new GroupServiceException('Papel inválido.');
    }

    MembroGrupo__c alvo = [
      SELECT Id, Grupo__c, Jogador__c, Papel__c, Ativo__c
      FROM MembroGrupo__c
      WHERE Id = :membroId
      WITH USER_MODE
      LIMIT 1
    ];
    if (!alvo.Ativo__c) {
      throw new GroupServiceException('Membro inativo.');
    }

    MembroGrupo__c eu = requireMyMembership(alvo.Grupo__c);
    if (!isOrganizador(eu)) {
      throw new GroupServiceException(
        'Apenas organizadores podem alterar papéis.'
      );
    }

    if (
      isOrganizador(alvo) &&
      papelLimpo == PAPEL_MEMBRO &&
      countOrganizadoresAtivos(alvo.Grupo__c) <= 1
    ) {
      throw new GroupServiceException(
        'O grupo precisa de pelo menos um organizador.'
      );
    }

    MembroGrupo__c atualizado = new MembroGrupo__c(
      Id = alvo.Id,
      Papel__c = papelLimpo
    );
    update as user atualizado;
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_MEMBRO,
      alvo.Grupo__c,
      null
    );
    return atualizado;
  }

  public static String regenerateInviteCode(Id grupoId) {
    MembroGrupo__c eu = requireMyMembership(grupoId);
    if (!isOrganizador(eu)) {
      throw new GroupServiceException(
        'Apenas organizadores podem renovar o código.'
      );
    }
    String novoCodigo = generateInviteCode();
    update as user new Grupo__c(Id = grupoId, CodigoConvite__c = novoCodigo);
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_GRUPO,
      grupoId,
      null
    );
    return novoCodigo;
  }

  public static Boolean isCurrentUserOrganizador(Id grupoId) {
    try {
      return isOrganizador(requireMyMembership(grupoId));
    } catch (GroupServiceException e) {
      return false;
    }
  }

  public static Boolean isCurrentUserCriador(Id grupoId) {
    try {
      Grupo__c grupo = queryGrupo(grupoId);
      Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
      return grupo.CriadoPorJogador__c == me.Id;
    } catch (Exception e) {
      return false;
    }
  }

  public static void excluirGrupo(Id grupoId) {
    assertActiveMembership(grupoId);
    Grupo__c grupo = queryGrupo(grupoId);
    Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    if (grupo.CriadoPorJogador__c != me.Id) {
      throw new GroupServiceException(
        'Apenas quem criou o grupo pode excluí-lo.'
      );
    }
    update as system new Grupo__c(Id = grupo.Id, Ativo__c = false);
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_GRUPO,
      grupo.Id,
      null
    );
  }

  private static void assertActiveMembership(Id grupoId) {
    requireMyMembership(grupoId);
  }

  private static Grupo__c requireActiveGrupo(Id grupoId) {
    if (grupoId == null) {
      throw new GroupServiceException('Grupo inválido.');
    }
    List<Grupo__c> rows = [
      SELECT
        Id,
        Name,
        Descricao__c,
        Ativo__c,
        MaxMembros__c,
        CodigoConvite__c,
        CriadoPorJogador__c
      FROM Grupo__c
      WHERE Id = :grupoId AND Ativo__c = TRUE
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    if (rows.isEmpty()) {
      throw new GroupServiceException('Grupo inválido.');
    }
    return rows[0];
  }

  private static MembroGrupo__c requireMyMembership(Id grupoId) {
    if (grupoId == null) {
      throw new GroupServiceException('Grupo inválido.');
    }
    Jogador__c jogador = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    List<MembroGrupo__c> membros = [
      SELECT Id, Grupo__c, Jogador__c, Papel__c, Ativo__c
      FROM MembroGrupo__c
      WHERE
        Grupo__c = :grupoId
        AND Jogador__c = :jogador.Id
        AND Ativo__c = TRUE
      WITH USER_MODE
      LIMIT 1
    ];
    if (membros.isEmpty()) {
      throw new GroupServiceException('Você não faz parte deste grupo.');
    }
    return membros[0];
  }

  private static Boolean isOrganizador(MembroGrupo__c membro) {
    return membro != null && membro.Papel__c == PAPEL_ORGANIZADOR;
  }

  private static Integer countOrganizadoresAtivos(Id grupoId) {
    return [
      SELECT COUNT()
      FROM MembroGrupo__c
      WHERE
        Grupo__c = :grupoId
        AND Ativo__c = TRUE
        AND Papel__c = :PAPEL_ORGANIZADOR
      WITH SYSTEM_MODE
    ];
  }

  private static Grupo__c queryGrupo(Id grupoId) {
    return [
      SELECT
        Id,
        Name,
        Descricao__c,
        Ativo__c,
        MaxMembros__c,
        CodigoConvite__c,
        CriadoPorJogador__c
      FROM Grupo__c
      WHERE Id = :grupoId
      WITH USER_MODE
      LIMIT 1
    ];
  }

  public static Integer resolveMaxMembros(Decimal maxMembros) {
    return normalizeMaxMembros(maxMembros);
  }

  private static Integer normalizeMaxMembros(Decimal maxMembros) {
    if (maxMembros == null) {
      return DEFAULT_MAX_MEMBROS;
    }
    Integer value = Integer.valueOf(maxMembros);
    if (value < MIN_MAX_MEMBROS || value > HARD_MAX_MEMBROS) {
      throw new GroupServiceException(
        'Máximo de membros deve ser entre ' +
          MIN_MAX_MEMBROS +
          ' e ' +
          HARD_MAX_MEMBROS +
          '.'
      );
    }
    return value;
  }

  private static void assertHasMemberCapacity(Grupo__c grupo) {
    if (grupo == null) {
      throw new GroupServiceException('Grupo inválido.');
    }
    Integer maxAllowed = normalizeMaxMembros(grupo.MaxMembros__c);
    Integer atuais = countMembrosAtivos(grupo.Id);
    if (atuais >= maxAllowed) {
      throw new GroupServiceException(
        'Este grupo já está cheio (' + maxAllowed + ' membros).'
      );
    }
  }

  private static String requireNome(String nome) {
    if (String.isBlank(nome)) {
      throw new GroupServiceException('Informe o nome do grupo.');
    }
    String nomeLimpo = nome.trim();
    if (nomeLimpo.length() > 80) {
      throw new GroupServiceException(
        'Nome do grupo deve ter no máximo 80 caracteres.'
      );
    }
    return nomeLimpo;
  }

  private static String normalizeDescricao(String descricao) {
    if (descricao == null) {
      return null;
    }
    String limpa = descricao.trim();
    if (limpa.length() == 0) {
      return null;
    }
    return limpa.left(1000);
  }

  @TestVisible
  private static String sanitizeInviteCode(String codigo) {
    if (codigo == null) {
      return '';
    }
    // Remove espaços/colagens estranhas e normaliza maiúsculas.
    return codigo.trim().replaceAll('[^A-Za-z0-9]', '').toUpperCase();
  }

  @TestVisible
  private static String generateInviteCode() {
    String alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    String code = '';
    Integer attempts = 0;
    while (attempts < 8) {
      code = '';
      while (code.length() < 8) {
        Integer idx = Math.mod(
          Math.abs(Crypto.getRandomInteger()),
          alphabet.length()
        );
        code += alphabet.substring(idx, idx + 1);
      }
      if (!(new InviteAccess().codeExists(code))) {
        return code;
      }
      attempts++;
    }
    return code;
  }

  /**
   * API 68+ roda SOQL/DML em user mode por padrão (aplica sharing mesmo em
   * without sharing). Convite exige SYSTEM_MODE + without sharing.
   */
  private without sharing class InviteAccess {
    Grupo__c findActiveByCode(String codigoLimpo) {
      List<Grupo__c> grupos = [
        SELECT
          Id,
          Name,
          Ativo__c,
          MaxMembros__c,
          CodigoConvite__c,
          Descricao__c
        FROM Grupo__c
        WHERE CodigoConvite__c = :codigoLimpo AND Ativo__c = TRUE
        WITH SYSTEM_MODE
        LIMIT 1
      ];
      return grupos.isEmpty() ? null : grupos[0];
    }

    Boolean codeExists(String code) {
      return [
          SELECT COUNT()
          FROM Grupo__c
          WHERE CodigoConvite__c = :code
          WITH SYSTEM_MODE
        ] > 0;
    }

    MembroGrupo__c findMembership(Id grupoId, Id jogadorId) {
      List<MembroGrupo__c> membros = [
        SELECT Id, Ativo__c, Papel__c, Grupo__c, Jogador__c
        FROM MembroGrupo__c
        WHERE Grupo__c = :grupoId AND Jogador__c = :jogadorId
        WITH SYSTEM_MODE
        LIMIT 1
      ];
      return membros.isEmpty() ? null : membros[0];
    }

    Grupo__c queryGrupo(Id grupoId) {
      return [
        SELECT
          Id,
          Name,
          Descricao__c,
          Ativo__c,
          MaxMembros__c,
          CodigoConvite__c
        FROM Grupo__c
        WHERE Id = :grupoId
        WITH SYSTEM_MODE
        LIMIT 1
      ];
    }

    void saveMembership(MembroGrupo__c membro) {
      if (membro.Id == null) {
        insert as system membro;
      } else {
        // Só Id + campos mutáveis: Grupo/Jogador (M-D) não são graváveis no update.
        update as system new MembroGrupo__c(
          Id = membro.Id,
          Ativo__c = membro.Ativo__c,
          Papel__c = membro.Papel__c
        );
      }
    }
  }

  /** Após join: lê o grupo sem depender do USER_MODE do convidado. */
  public static Grupo__c getGrupoForJoin(Id grupoId) {
    return new InviteAccess().queryGrupo(grupoId);
  }
}