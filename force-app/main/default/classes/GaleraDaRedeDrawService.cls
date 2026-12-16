/**
 * Sorteio 4x4 — um fixo de rede por time, médias próximas e variação entre sorteios.
 */
public with sharing class GaleraDaRedeDrawService {
  public class DrawServiceException extends Exception {
  }

  public static final String ALGORITMO_VERSAO = 'rede-v9';
  private static final Integer TEAM_SIZE = 4;
  private static final Integer MIN_PLAYERS = 8;
  private static final Integer MAX_SWAP_ROUNDS = 80;
  private static final Integer HISTORY_SORTEIOS = 30;
  /** Acima disso os times ainda trocam jogadores. Abaixo, o sorteio permanece. */
  private static final Decimal MAX_DIFF_MEDIAS = 0.30;

  public class PlayerSeed implements Comparable {
    public Id jogadorId;
    public String displayName;
    public String apelido;
    public Decimal rating;
    public Boolean ratingProvisional;
    public Integer ratingCount;
    public String funcaoPrincipal;
    public Set<String> funcoes;
    public String lado;
    public Boolean jogaFixoRede;
    public Integer vezesTitular;
    public Integer shuffleKey;
    public String fotoDocumentId;

    public Boolean canCoverRede() {
      if (jogaFixoRede == true) {
        return true;
      }
      if (funcaoPrincipal == GaleraDaRedePlayerService.FUNCAO_LEVANTADOR) {
        return true;
      }
      return funcoes != null &&
        funcoes.contains(GaleraDaRedePlayerService.FUNCAO_LEVANTADOR);
    }

    public Boolean casaDeUm() {
      return ratingProvisional != true && rating != null && rating < 2;
    }

    public Boolean isLudimila() {
      return normName(displayName).contains('ludimila') ||
        normName(apelido).contains('ludimila');
    }

    public Boolean isAlfredo() {
      return normName(displayName).contains('alfredo') ||
        normName(apelido).contains('alfredo');
    }

    public Boolean isSabrina() {
      return normName(displayName).contains('sabrina') ||
        normName(apelido).contains('sabrina');
    }

    public Boolean isKauane() {
      String nome = normName(displayName);
      String apelidoNorm = normName(apelido);
      return nome.contains('kauane') ||
        nome.contains('kauanne') ||
        apelidoNorm.contains('kauane') ||
        apelidoNorm.contains('kauanne');
    }

    /** Luana Mota — não entra na regra Luana × Brendo. */
    public Boolean isLuanaMota() {
      String nome = normName(displayName);
      String apelidoNorm = normName(apelido);
      return nome.contains('luana mota') ||
        apelidoNorm.contains('luana mota') ||
        (nome.contains('luana') && nome.contains('mota')) ||
        (apelidoNorm.contains('luana') && apelidoNorm.contains('mota')) ||
        (nome.contains('mota') &&
          (nome.contains('luana') || apelidoNorm.contains('luana')));
    }

    /**
     * Luana (ex.: Lu Kessia / nome "Luana"), excluindo Luana Mota.
     */
    public Boolean isLuana() {
      if (isLuanaMota()) {
        return false;
      }
      String nome = normName(displayName);
      String apelidoNorm = normName(apelido);
      return nome == 'luana' ||
        apelidoNorm == 'luana' ||
        nome.startsWith('luana') ||
        apelidoNorm.contains('lu kessia') ||
        nome.contains('lu kessia');
    }

    public Boolean isBrendo() {
      return normName(displayName).contains('brendo') ||
        normName(apelido).contains('brendo');
    }

    public Boolean isGabriel() {
      return normName(displayName).contains('gabriel') ||
        normName(apelido).contains('gabriel');
    }

    /** Samuel Fotografo — não confundir com Samuel Breno. */
    public Boolean isSamuelFotografo() {
      String nome = normName(displayName);
      String apelidoNorm = normName(apelido);
      return nome.contains('fotografo') ||
        apelidoNorm.contains('fotografo') ||
        (nome.contains('samuel') && nome.contains('foto')) ||
        (apelidoNorm.contains('samuel') && apelidoNorm.contains('foto'));
    }

    public Boolean isSeparada() {
      return isLudimila() || isSabrina() || isKauane();
    }

    /**
     * 2 = Kauane/Sabrina/Ludimila juntas, Luana×Brendo, ou Gabriel×Samuel Fotografo.
     * 1 = Alfredo com qualquer uma das separadas.
     */
    public Integer conflictWeight(PlayerSeed other) {
      if (other == null) {
        return 0;
      }
      if (isSeparada() && other.isSeparada()) {
        return 2;
      }
      if (
        (isLuana() && other.isBrendo()) ||
        (other.isLuana() && isBrendo())
      ) {
        return 2;
      }
      if (
        (isGabriel() && other.isSamuelFotografo()) ||
        (other.isGabriel() && isSamuelFotografo())
      ) {
        return 2;
      }
      if (
        (isAlfredo() && other.isSeparada()) ||
        (other.isAlfredo() && isSeparada())
      ) {
        return 1;
      }
      return 0;
    }

    public Boolean conflictsWith(PlayerSeed other) {
      return conflictWeight(other) > 0;
    }

    public Integer compareTo(Object other) {
      PlayerSeed o = (PlayerSeed) other;
      if (this.rating != o.rating) {
        return this.rating > o.rating ? -1 : 1;
      }
      if (this.shuffleKey == o.shuffleKey) {
        return 0;
      }
      return this.shuffleKey > o.shuffleKey ? -1 : 1;
    }
  }

  public class TeamBucket {
    public Integer ordem;
    public String name;
    public List<PlayerSeed> members = new List<PlayerSeed>();

    public TeamBucket(Integer ordem) {
      this.ordem = ordem;
      this.name = 'Time ' + String.fromCharArray(new List<Integer>{ 64 + ordem });
    }

    public Boolean hasRoom() {
      return members.size() < TEAM_SIZE;
    }

    public Boolean hasRede() {
      for (PlayerSeed p : members) {
        if (p.canCoverRede()) {
          return true;
        }
      }
      return false;
    }

    public Boolean hasCasaDeUm() {
      for (PlayerSeed p : members) {
        if (p.casaDeUm()) {
          return true;
        }
      }
      return false;
    }

    public Boolean conflictsWith(PlayerSeed seed) {
      for (PlayerSeed p : members) {
        if (p.conflictsWith(seed)) {
          return true;
        }
      }
      return false;
    }

    public Decimal ratingSum() {
      Decimal sum = 0;
      for (PlayerSeed p : members) {
        sum += p.rating;
      }
      return sum;
    }

    public Decimal ratingAvg() {
      if (members.isEmpty()) {
        return 0;
      }
      return ratingSum() / members.size();
    }

    public void add(PlayerSeed seed) {
      members.add(seed);
    }

    public void removeAt(Integer idx) {
      members.remove(idx);
    }
  }

  public class DrawBundle {
    public Sorteio__c sorteio;
    public List<TeamBucket> teams;
    public List<PlayerSeed> reservas;
    public List<String> alertas;
    public Decimal mediaGeral;
    public Decimal diffMedias;
    public Integer timesComRede;
  }

  public static Sorteio__c generateDraw(Id partidaId) {
    return generateDrawBundle(partidaId).sorteio;
  }

  /**
   * Remove o sorteio ativo da partida (hard delete; Times/Integrantes cascateiam).
   * Mesmas regras de permissão/status de generateDraw.
   */
  public static void clearDraw(Id partidaId) {
    Partida__c partida = lockAndLoadPartida(partidaId);
    assertPodeSortear(partida);

    List<Sorteio__c> ativos = [
      SELECT Id
      FROM Sorteio__c
      WHERE Partida__c = :partidaId AND Status__c != 'Anulado'
      WITH USER_MODE
    ];
    if (ativos.isEmpty()) {
      throw new DrawServiceException('Não há sorteio ativo para limpar.');
    }
    // Jogador não tem Delete no objeto; autorização já validada em assertPodeSortear.
    delete as system ativos;
  }

  public static DrawBundle generateDrawBundle(Id partidaId) {
    // --- Fase A: preparação ---
    Partida__c partida = lockAndLoadPartida(partidaId);
    assertPodeSortear(partida);

    List<Participacao__c> presentes = loadPresentes(partidaId);
    if (presentes.size() < MIN_PLAYERS) {
      throw new DrawServiceException(
        'É preciso ao menos ' +
          MIN_PLAYERS +
          ' jogadores presentes para formar times de 4.'
      );
    }

    Integer teamCount = presentes.size() / TEAM_SIZE;
    if (teamCount < 2) {
      throw new DrawServiceException(
        'É preciso ao menos ' +
          MIN_PLAYERS +
          ' jogadores presentes para formar times de 4.'
      );
    }
    Integer reserveCount = Math.mod(presentes.size(), TEAM_SIZE);

    List<PlayerSeed> pool = buildSeeds(presentes, partida.Grupo__c);

    // --- Fase B: reservas justas ---
    List<PlayerSeed> reservas = new List<PlayerSeed>();
    List<PlayerSeed> titulares = new List<PlayerSeed>(pool);
    if (reserveCount > 0) {
      reservas = selectReservas(titulares, reserveCount, teamCount);
    }

    // --- Fase C: distribuição ---
    List<TeamBucket> teams = new List<TeamBucket>();
    for (Integer i = 1; i <= teamCount; i++) {
      teams.add(new TeamBucket(i));
    }
    distributeCoverFirst(teams, titulares, true);
    distributeCoverFirst(teams, titulares, false);
    distributeRemaining(teams, titulares);
    assertTeamsComplete(teams);

    // --- Fase D: otimização por trocas ---
    optimizeBySwaps(teams);

    List<String> alertas = buildAlertas(teams, pool, teamCount);
    DrawBundle bundle = toBundle(null, teams, reservas, alertas);

    // --- Fase E: persistência segura (novo primeiro, depois anula anteriores) ---
    Savepoint sp = Database.setSavepoint();
    try {
      Sorteio__c sorteio = new Sorteio__c(
        Partida__c = partidaId,
        Status__c = 'Gerado',
        Observacoes__c = buildObservacoes(bundle)
      );
      insert as user sorteio;
      persistTeams(sorteio.Id, teams);
      annulPrevious(partidaId, sorteio.Id);
      bundle.sorteio = querySorteio(sorteio.Id);
      return bundle;
    } catch (Exception e) {
      Database.rollback(sp);
      throw e;
    }
  }

  private static Partida__c lockAndLoadPartida(Id partidaId) {
    if (partidaId == null) {
      throw new DrawServiceException('Partida inválida.');
    }
    List<Partida__c> rows = [
      SELECT
        Id,
        Name,
        Grupo__c,
        Status__c
      FROM Partida__c
      WHERE Id = :partidaId
      WITH SYSTEM_MODE
      FOR UPDATE
    ];
    if (rows.isEmpty()) {
      throw new DrawServiceException('Partida inválida.');
    }
    // Mantém regra de membro da partida (paridade com getPartida).
    GaleraDaRedeMatchService.getPartida(partidaId);
    return rows[0];
  }

  private static void assertPodeSortear(Partida__c partida) {
    if (
      !GaleraDaRedeGroupService.isCurrentUserOrganizador(partida.Grupo__c)
    ) {
      throw new DrawServiceException(
        'Apenas organizadores podem sortear times.'
      );
    }
    if (
      partida.Status__c != GaleraDaRedeMatchService.ST_ABERTA &&
      partida.Status__c != GaleraDaRedeMatchService.ST_ENCERRADA
    ) {
      throw new DrawServiceException(
        'Sorteio disponível para partidas abertas ou encerradas.'
      );
    }
  }

  private static List<Participacao__c> loadPresentes(Id partidaId) {
    return [
      SELECT
        Id,
        Jogador__c,
        Jogador__r.Apelido__c,
        Jogador__r.NomeCompleto__c,
        Jogador__r.FuncaoPrincipal__c,
        Jogador__r.Funcoes__c,
        Jogador__r.LadoPreferido__c,
        Jogador__r.JogaFixoRede__c,
        Jogador__r.FotoDocumentId__c
      FROM Participacao__c
      WHERE
        Partida__c = :partidaId
        AND Status__c = :GaleraDaRedeMatchService.PART_PRESENTE
      WITH USER_MODE
    ];
  }

  private static List<PlayerSeed> buildSeeds(
    List<Participacao__c> presentes,
    Id grupoId
  ) {
    Set<Id> jogadorIds = new Set<Id>();
    for (Participacao__c p : presentes) {
      jogadorIds.add(p.Jogador__c);
    }

    Map<Id, Decimal> soma = new Map<Id, Decimal>();
    Map<Id, Integer> qtd = new Map<Id, Integer>();
    for (PontuacaoHabilidade__c ph : [
      SELECT Nota__c, Avaliacao__r.Avaliado__c
      FROM PontuacaoHabilidade__c
      WHERE
        Avaliacao__r.Ativo__c = TRUE
        AND Avaliacao__r.Avaliado__c IN :jogadorIds
      WITH SYSTEM_MODE
    ]) {
      Id jId = ph.Avaliacao__r.Avaliado__c;
      Decimal s = soma.containsKey(jId) ? soma.get(jId) : 0;
      Integer c = qtd.containsKey(jId) ? qtd.get(jId) : 0;
      soma.put(jId, s + (ph.Nota__c == null ? 0 : ph.Nota__c));
      qtd.put(jId, c + 1);
    }

    Map<Id, Integer> titularHist = loadTitularHistory(grupoId, jogadorIds);

    List<PlayerSeed> seeds = new List<PlayerSeed>();
    for (Participacao__c p : presentes) {
      PlayerSeed seed = new PlayerSeed();
      seed.jogadorId = p.Jogador__c;
      seed.apelido = p.Jogador__r.Apelido__c;
      seed.displayName = String.isNotBlank(p.Jogador__r.NomeCompleto__c)
        ? p.Jogador__r.NomeCompleto__c
        : p.Jogador__r.Apelido__c;
      seed.fotoDocumentId = p.Jogador__r.FotoDocumentId__c;
      Integer count = qtd.containsKey(p.Jogador__c) ? qtd.get(p.Jogador__c) : 0;
      seed.ratingCount = count;
      seed.ratingProvisional = count == 0;
      seed.rating = seed.ratingProvisional
        ? 3
        : (soma.get(p.Jogador__c) / count);
      seed.funcaoPrincipal = p.Jogador__r.FuncaoPrincipal__c;
      seed.funcoes = new Set<String>(
        GaleraDaRedePlayerService.parseFuncoes(p.Jogador__r.Funcoes__c)
      );
      if (
        String.isBlank(seed.funcaoPrincipal) && !seed.funcoes.isEmpty()
      ) {
        seed.funcaoPrincipal = new List<String>(seed.funcoes)[0];
      }
      if (String.isBlank(seed.funcaoPrincipal)) {
        seed.funcaoPrincipal = GaleraDaRedePlayerService.FUNCAO_PONTEIRO;
      }
      seed.lado = String.isBlank(p.Jogador__r.LadoPreferido__c)
        ? 'Ambos'
        : p.Jogador__r.LadoPreferido__c;
      seed.jogaFixoRede = p.Jogador__r.JogaFixoRede__c == true;
      seed.vezesTitular = titularHist.containsKey(p.Jogador__c)
        ? titularHist.get(p.Jogador__c)
        : 0;
      seed.shuffleKey = Crypto.getRandomInteger();
      seeds.add(seed);
    }
    return seeds;
  }

  private static Map<Id, Integer> loadTitularHistory(
    Id grupoId,
    Set<Id> jogadorIds
  ) {
    Map<Id, Integer> counts = new Map<Id, Integer>();
    for (Id jId : jogadorIds) {
      counts.put(jId, 0);
    }
    if (grupoId == null || jogadorIds.isEmpty()) {
      return counts;
    }
    List<Sorteio__c> past = [
      SELECT Id
      FROM Sorteio__c
      WHERE Partida__r.Grupo__c = :grupoId
      WITH SYSTEM_MODE
      ORDER BY CreatedDate DESC
      LIMIT :HISTORY_SORTEIOS
    ];
    if (past.isEmpty()) {
      return counts;
    }
    Set<Id> sorteioIds = new Set<Id>();
    for (Sorteio__c s : past) {
      sorteioIds.add(s.Id);
    }
    for (IntegranteTime__c row : [
      SELECT Jogador__c
      FROM IntegranteTime__c
      WHERE
        Time__r.Sorteio__c IN :sorteioIds
        AND Jogador__c IN :jogadorIds
      WITH SYSTEM_MODE
    ]) {
      counts.put(row.Jogador__c, counts.get(row.Jogador__c) + 1);
    }
    return counts;
  }

  /**
   * Quem jogou mais como titular recentemente tende a ficar de fora;
   * quem cobre rede só sai se a cobertura mínima das equipes ainda for possível.
   */
  private static List<PlayerSeed> selectReservas(
    List<PlayerSeed> titulares,
    Integer reserveCount,
    Integer teamCount
  ) {
    List<PlayerSeed> ordered = new List<PlayerSeed>(titulares);
    // Mais titularizações → candidato a reserva; empate por shuffle.
    sortReserveCandidates(ordered);

    Integer redeDisponivel = 0;
    Integer casaDisponivel = 0;
    for (PlayerSeed p : ordered) {
      if (p.canCoverRede()) {
        redeDisponivel++;
      }
      if (p.casaDeUm()) {
        casaDisponivel++;
      }
    }

    List<PlayerSeed> reservas = new List<PlayerSeed>();
    List<PlayerSeed> deferred = new List<PlayerSeed>();
    for (PlayerSeed candidate : ordered) {
      if (reservas.size() >= reserveCount) {
        deferred.add(candidate);
        continue;
      }
      // Não tira a última cobertura de rede nem da casa de 1.
      Boolean protegeRede =
        candidate.canCoverRede() && (redeDisponivel - 1) < teamCount;
      Boolean protegeCasa =
        candidate.casaDeUm() && (casaDisponivel - 1) < teamCount;
      if (protegeRede || protegeCasa) {
        deferred.add(candidate);
        continue;
      }
      reservas.add(candidate);
      if (candidate.canCoverRede()) {
        redeDisponivel--;
      }
      if (candidate.casaDeUm()) {
        casaDisponivel--;
      }
    }

    List<PlayerSeed> kept = new List<PlayerSeed>();
    for (PlayerSeed p : deferred) {
      if (reservas.size() < reserveCount) {
        reservas.add(p);
      } else {
        kept.add(p);
      }
    }

    titulares.clear();
    titulares.addAll(kept);
    return reservas;
  }

  private static void sortReserveCandidates(List<PlayerSeed> items) {
    for (Integer i = 0; i < items.size(); i++) {
      Integer best = i;
      for (Integer j = i + 1; j < items.size(); j++) {
        PlayerSeed a = items[best];
        PlayerSeed b = items[j];
        Boolean bFirst =
          (b.vezesTitular > a.vezesTitular) ||
          (b.vezesTitular == a.vezesTitular && b.shuffleKey > a.shuffleKey);
        if (bFirst) {
          best = j;
        }
      }
      if (best != i) {
        PlayerSeed tmp = items[i];
        items[i] = items[best];
        items[best] = tmp;
      }
    }
  }

  /**
   * Um jogador da casa de 1 por time, depois um fixo de rede por time.
   * Quem já cobre os dois não é colocado de novo.
   */
  private static void distributeCoverFirst(
    List<TeamBucket> teams,
    List<PlayerSeed> titulares,
    Boolean casaDeUm
  ) {
    List<PlayerSeed> cover = new List<PlayerSeed>();
    List<PlayerSeed> resto = new List<PlayerSeed>();
    for (PlayerSeed p : titulares) {
      Boolean matches = casaDeUm ? p.casaDeUm() : p.canCoverRede();
      if (matches) {
        cover.add(p);
      } else {
        resto.add(p);
      }
    }
    shuffle(cover);

    List<PlayerSeed> extra = new List<PlayerSeed>();
    for (PlayerSeed p : cover) {
      TeamBucket open = null;
      for (TeamBucket team : teams) {
        if (!team.hasRoom()) {
          continue;
        }
        if (casaDeUm ? team.hasCasaDeUm() : team.hasRede()) {
          continue;
        }
        if (team.conflictsWith(p)) {
          continue;
        }
        open = team;
        break;
      }
      if (open == null) {
        extra.add(p);
      } else {
        open.add(p);
      }
    }
    titulares.clear();
    titulares.addAll(extra);
    titulares.addAll(resto);
  }

  private static void distributeRemaining(
    List<TeamBucket> teams,
    List<PlayerSeed> remaining
  ) {
    shuffle(remaining);
    Decimal alvo = poolAverage(teams, remaining);
    for (PlayerSeed seed : remaining) {
      TeamBucket best = null;
      List<Integer> bestKey = null;
      List<TeamBucket> tied = new List<TeamBucket>();
      for (TeamBucket team : teams) {
        if (!team.hasRoom()) {
          continue;
        }
        List<Integer> key = placementKey(team, seed, alvo);
        if (bestKey == null || compareKeys(key, bestKey) < 0) {
          bestKey = key;
          best = team;
          tied.clear();
          tied.add(team);
        } else if (compareKeys(key, bestKey) == 0) {
          tied.add(team);
        }
      }
      if (tied.isEmpty()) {
        throw new DrawServiceException(
          'Não foi possível montar os times com os presentes atuais.'
        );
      }
      TeamBucket chosen = tied.size() == 1
        ? tied[0]
        : tied[randomIndex(tied.size())];
      chosen.add(seed);
    }
  }

  /**
   * Chave lexicográfica (menor é melhor):
   * [0] Conflitos (separadas, Alfredo, Luana×Brendo)
   * [1] casa de 1 evita time que já tem alguém nessa faixa
   * [2] fixo de rede evita time que já tem rede
   * [3] preenche os times por igual
   * [4] média projetada mais perto da média geral
   * Empate é sorteio, para não repetir sempre os mesmos grupos.
   */
  private static List<Integer> placementKey(
    TeamBucket team,
    PlayerSeed seed,
    Decimal alvo
  ) {
    Integer conflito = 0;
    for (PlayerSeed membro : team.members) {
      conflito += membro.conflictWeight(seed);
    }
    Integer casaGap = seed.casaDeUm() && team.hasCasaDeUm() ? 1 : 0;
    Integer redeGap = seed.canCoverRede() && team.hasRede() ? 1 : 0;
    Decimal projected =
      (team.ratingSum() + seed.rating) / (team.members.size() + 1);
    Decimal distance = projected - alvo;
    if (distance < 0) {
      distance = -distance;
    }
    Integer balance = Integer.valueOf(
      (distance * 100).round(System.RoundingMode.HALF_UP)
    );
    return new List<Integer>{
      conflito,
      casaGap,
      redeGap,
      team.members.size(),
      balance
    };
  }

  private static Decimal poolAverage(
    List<TeamBucket> teams,
    List<PlayerSeed> remaining
  ) {
    Decimal sum = 0;
    Integer count = 0;
    for (TeamBucket team : teams) {
      sum += team.ratingSum();
      count += team.members.size();
    }
    for (PlayerSeed seed : remaining) {
      sum += seed.rating;
      count++;
    }
    return count == 0 ? 0 : sum / count;
  }

  private static Integer compareKeys(List<Integer> a, List<Integer> b) {
    Integer n = Math.min(a.size(), b.size());
    for (Integer i = 0; i < n; i++) {
      if (a[i] != b[i]) {
        return a[i] < b[i] ? -1 : 1;
      }
    }
    return 0;
  }

  private static void optimizeBySwaps(List<TeamBucket> teams) {
    if (teams.size() < 2) {
      return;
    }
    List<Integer> bestScore = globalScore(teams);
    Integer guard = 0;
    Boolean improved = true;
    while (improved && guard < MAX_SWAP_ROUNDS) {
      improved = false;
      guard++;
      for (Integer t1 = 0; t1 < teams.size(); t1++) {
        for (Integer t2 = t1 + 1; t2 < teams.size(); t2++) {
          TeamBucket a = teams[t1];
          TeamBucket b = teams[t2];
          for (Integer i = 0; i < a.members.size(); i++) {
            for (Integer j = 0; j < b.members.size(); j++) {
              swapMembers(a, i, b, j);
              List<Integer> score = globalScore(teams);
              if (compareKeys(score, bestScore) < 0) {
                bestScore = score;
                improved = true;
              } else {
                swapMembers(a, i, b, j); // reverte
              }
            }
          }
        }
      }
    }
  }

  private static void swapMembers(
    TeamBucket a,
    Integer i,
    TeamBucket b,
    Integer j
  ) {
    PlayerSeed tmp = a.members[i];
    a.members[i] = b.members[j];
    b.members[j] = tmp;
  }

  /**
   * Troca para cobrir rede e, se a diferença de médias passar de 0,30,
   * para aproximar os times. Dentro da folga o sorteio não é mais mexido,
   * senão as mesmas pessoas caem juntas toda vez.
   */
  private static List<Integer> globalScore(List<TeamBucket> teams) {
    Integer paresProibidos = 0;
    Integer semRede = 0;
    Integer semCasa = 0;
    Decimal minAvg = null;
    Decimal maxAvg = null;
    for (TeamBucket t : teams) {
      paresProibidos += teamConflictWeight(t);
      if (!t.hasRede()) {
        semRede++;
      }
      if (!t.hasCasaDeUm()) {
        semCasa++;
      }
      Decimal avg = t.ratingAvg();
      if (minAvg == null || avg < minAvg) {
        minAvg = avg;
      }
      if (maxAvg == null || avg > maxAvg) {
        maxAvg = avg;
      }
    }
    Decimal diff = minAvg == null ? 0 : maxAvg - minAvg;
    Integer spread = 0;
    if (diff > MAX_DIFF_MEDIAS) {
      spread = Integer.valueOf(
        (diff * 100).round(System.RoundingMode.HALF_UP)
      );
    }
    return new List<Integer>{ paresProibidos, semRede, semCasa, spread };
  }

  private static Integer teamConflictWeight(TeamBucket team) {
    Integer weight = 0;
    for (Integer i = 0; i < team.members.size(); i++) {
      for (Integer j = i + 1; j < team.members.size(); j++) {
        weight += team.members[i].conflictWeight(team.members[j]);
      }
    }
    return weight;
  }

  private static String normName(String value) {
    if (String.isBlank(value)) {
      return '';
    }
    String s = value.toLowerCase();
    s = s.replace('á', 'a').replace('à', 'a').replace('ã', 'a').replace('â', 'a');
    s = s.replace('é', 'e').replace('ê', 'e');
    s = s.replace('í', 'i');
    s = s.replace('ó', 'o').replace('õ', 'o').replace('ô', 'o');
    s = s.replace('ú', 'u');
    return s.replace('ç', 'c');
  }

  private static void assertTeamsComplete(List<TeamBucket> teams) {
    Set<Id> seen = new Set<Id>();
    for (TeamBucket t : teams) {
      if (t.members.size() != TEAM_SIZE) {
        throw new DrawServiceException(
          'Falha ao montar times de 4 jogadores.'
        );
      }
      for (PlayerSeed p : t.members) {
        if (seen.contains(p.jogadorId)) {
          throw new DrawServiceException(
            'Jogador duplicado no sorteio.'
          );
        }
        seen.add(p.jogadorId);
      }
    }
  }

  private static List<String> buildAlertas(
    List<TeamBucket> teams,
    List<PlayerSeed> pool,
    Integer teamCount
  ) {
    List<String> alertas = new List<String>();
    Integer redePool = 0;
    for (PlayerSeed p : pool) {
      if (p.canCoverRede()) {
        redePool++;
      }
    }
    Integer comRede = 0;
    Integer casaPool = 0;
    Integer comCasa = 0;
    for (PlayerSeed p : pool) {
      if (p.casaDeUm()) {
        casaPool++;
      }
    }
    for (TeamBucket t : teams) {
      if (t.hasRede()) {
        comRede++;
      }
      if (t.hasCasaDeUm()) {
        comCasa++;
      }
    }
    if (redePool < teamCount) {
      alertas.add(
        'Atenção: existem ' +
          teamCount +
          ' equipes e apenas ' +
          redePool +
          ' jogador(es) disponíveis para atuar fixos na rede.'
      );
    }
    if (comRede < teams.size()) {
      alertas.add(
        'Algumas equipes ficaram sem jogador de rede após o equilíbrio disponível.'
      );
    }
    if (casaPool < teamCount) {
      alertas.add(
        'Atenção: existem ' +
          teamCount +
          ' equipes e apenas ' +
          casaPool +
          ' jogador(es) na casa de 1.'
      );
    } else if (comCasa < teams.size()) {
      alertas.add('Algumas equipes ficaram sem jogador na casa de 1.');
    }
    return alertas;
  }

  private static DrawBundle toBundle(
    Sorteio__c sorteio,
    List<TeamBucket> teams,
    List<PlayerSeed> reservas,
    List<String> alertas
  ) {
    DrawBundle b = new DrawBundle();
    b.sorteio = sorteio;
    b.teams = teams;
    b.reservas = reservas == null ? new List<PlayerSeed>() : reservas;
    b.alertas = alertas == null ? new List<String>() : alertas;
    Decimal sum = 0;
    Decimal minAvg = null;
    Decimal maxAvg = null;
    Integer comRede = 0;
    for (TeamBucket t : teams) {
      Decimal avg = t.ratingAvg();
      sum += avg;
      if (minAvg == null || avg < minAvg) minAvg = avg;
      if (maxAvg == null || avg > maxAvg) maxAvg = avg;
      if (t.hasRede()) comRede++;
    }
    b.mediaGeral = teams.isEmpty() ? 0 : sum / teams.size();
    b.diffMedias = (minAvg == null) ? 0 : (maxAvg - minAvg);
    b.timesComRede = comRede;
    return b;
  }

  private static final Integer OBSERVACOES_MAX = 500;

  private static String buildObservacoes(DrawBundle bundle) {
    List<String> parts = new List<String>();
    parts.add(
      'Algoritmo ' +
        ALGORITMO_VERSAO +
        ': 4x4, rede, casa de 1, médias ≤0,30. Separadas (Kauane/Sabrina/Ludimila); Alfredo fora; Luana≠Brendo (exc. Luana Mota); Gabriel≠Samuel Fotografo.'
    );
    if (bundle.mediaGeral != null) {
      parts.add(
        'Média ' +
          String.valueOf(bundle.mediaGeral.setScale(2)) +
          '; diff ' +
          String.valueOf(bundle.diffMedias.setScale(2)) +
          '.'
      );
    }
    if (!bundle.reservas.isEmpty()) {
      List<String> names = new List<String>();
      for (PlayerSeed r : bundle.reservas) {
        names.add(r.displayName);
      }
      parts.add('Fora: ' + String.join(names, ', ') + '.');
    }
    if (!bundle.alertas.isEmpty()) {
      parts.add(String.join(bundle.alertas, ' '));
    }
    String text = String.join(parts, ' ');
    if (text.length() > OBSERVACOES_MAX) {
      return text.substring(0, OBSERVACOES_MAX - 1) + '…';
    }
    return text;
  }

  private static void persistTeams(Id sorteioId, List<TeamBucket> teams) {
    List<Time__c> timeRows = new List<Time__c>();
    for (TeamBucket bucket : teams) {
      timeRows.add(
        new Time__c(
          Name = bucket.name,
          Sorteio__c = sorteioId,
          Ordem__c = bucket.ordem
        )
      );
    }
    insert as user timeRows;

    Map<Integer, Id> timeIdByOrdem = new Map<Integer, Id>();
    for (Time__c t : timeRows) {
      timeIdByOrdem.put(Integer.valueOf(t.Ordem__c), t.Id);
    }

    List<IntegranteTime__c> integrantes = new List<IntegranteTime__c>();
    for (TeamBucket bucket : teams) {
      Integer ordem = 1;
      Id timeId = timeIdByOrdem.get(bucket.ordem);
      for (PlayerSeed seed : bucket.members) {
        integrantes.add(
          new IntegranteTime__c(
            Time__c = timeId,
            Jogador__c = seed.jogadorId,
            Ordem__c = ordem++
          )
        );
      }
    }
    insert as user integrantes;
  }

  /** Hard delete dos sorteios anteriores da partida (libera storage; MD cascateia). */
  private static void annulPrevious(Id partidaId, Id keepSorteioId) {
    List<Sorteio__c> anteriores = [
      SELECT Id
      FROM Sorteio__c
      WHERE Partida__c = :partidaId AND Id != :keepSorteioId
      WITH SYSTEM_MODE
    ];
    if (anteriores.isEmpty()) {
      return;
    }
    // Jogador não tem Delete no objeto; chamada só após assertPodeSortear.
    delete as system anteriores;
  }

  private static void shuffle(List<PlayerSeed> items) {
    if (items == null || items.size() < 2) {
      return;
    }
    for (Integer i = items.size() - 1; i > 0; i--) {
      Integer j = randomIndex(i + 1);
      PlayerSeed tmp = items[i];
      items[i] = items[j];
      items[j] = tmp;
    }
  }

  private static Integer randomIndex(Integer size) {
    if (size <= 1) {
      return 0;
    }
    Integer raw = Crypto.getRandomInteger();
    if (raw < 0) {
      raw = -raw;
    }
    return Math.mod(raw, size);
  }

  public static Sorteio__c getLatestSorteio(Id partidaId) {
    GaleraDaRedeMatchService.getPartida(partidaId);
    List<Sorteio__c> listagem = [
      SELECT Id, Name, Status__c, Observacoes__c, Partida__c
      FROM Sorteio__c
      WHERE Partida__c = :partidaId AND Status__c != 'Anulado'
      WITH USER_MODE
      ORDER BY CreatedDate DESC
      LIMIT 1
    ];
    return listagem.isEmpty() ? null : querySorteio(listagem[0].Id);
  }

  public static List<PlayerSeed> listReservasForSorteio(
    Id partidaId,
    Id sorteioId
  ) {
    Set<Id> titulares = new Set<Id>();
    for (IntegranteTime__c i : listIntegrantes(sorteioId)) {
      titulares.add(i.Jogador__c);
    }
    List<PlayerSeed> reservas = new List<PlayerSeed>();
    for (Participacao__c p : loadPresentes(partidaId)) {
      if (titulares.contains(p.Jogador__c)) {
        continue;
      }
      PlayerSeed seed = new PlayerSeed();
      seed.jogadorId = p.Jogador__c;
      seed.apelido = p.Jogador__r.Apelido__c;
      seed.displayName = String.isNotBlank(p.Jogador__r.NomeCompleto__c)
        ? p.Jogador__r.NomeCompleto__c
        : p.Jogador__r.Apelido__c;
      seed.funcaoPrincipal = p.Jogador__r.FuncaoPrincipal__c;
      seed.jogaFixoRede = p.Jogador__r.JogaFixoRede__c == true;
      seed.fotoDocumentId = p.Jogador__r.FotoDocumentId__c;
      reservas.add(seed);
    }
    return reservas;
  }

  public static List<Time__c> listTimes(Id sorteioId) {
    return [
      SELECT Id, Name, Ordem__c, Sorteio__c
      FROM Time__c
      WHERE Sorteio__c = :sorteioId
      WITH USER_MODE
      ORDER BY Ordem__c ASC
    ];
  }

  public static List<IntegranteTime__c> listIntegrantes(Id sorteioId) {
    return [
      SELECT
        Id,
        Ordem__c,
        Time__c,
        Time__r.Name,
        Time__r.Ordem__c,
        Jogador__c,
        Jogador__r.Apelido__c,
        Jogador__r.NomeCompleto__c,
        Jogador__r.FuncaoPrincipal__c,
        Jogador__r.JogaFixoRede__c,
        Jogador__r.LadoPreferido__c,
        Jogador__r.FotoDocumentId__c
      FROM IntegranteTime__c
      WHERE Time__r.Sorteio__c = :sorteioId
      WITH USER_MODE
      ORDER BY Time__r.Ordem__c ASC, Ordem__c ASC
    ];
  }

  private static Sorteio__c querySorteio(Id sorteioId) {
    return [
      SELECT Id, Name, Status__c, Observacoes__c, Partida__c
      FROM Sorteio__c
      WHERE Id = :sorteioId
      WITH USER_MODE
      LIMIT 1
    ];
  }
}