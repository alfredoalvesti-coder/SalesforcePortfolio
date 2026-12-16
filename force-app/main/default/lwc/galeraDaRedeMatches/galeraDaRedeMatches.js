import { LightningElement } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import listMyGroups from '@salesforce/apex/GaleraDaRedeGroupController.listMyGroups';
import listMyMatchesPaged from '@salesforce/apex/GaleraDaRedeMatchHubController.listMyMatchesPaged';
import createMatch from '@salesforce/apex/GaleraDaRedeMatchHubController.createMatch';
import { startGaleraLiveRefresh } from 'c/galeraDaRedeLiveRefresh';

const PAGE_SIZE = 12;

const HORA_OPTIONS = Array.from({ length: 24 }, (_, hour) => {
  const value = `${String(hour).padStart(2, '0')}:00`;
  return { value, label: value };
});

export default class GaleraDaRedeMatches extends NavigationMixin(LightningElement) {
  matchesRaw = [];
  memberGroups = [];
  isLoading = true;
  isBusy = false;
  loadError = '';
  actionError = '';
  actionSuccess = '';
  showCreate = false;
  createGrupoId = '';
  createData = '';
  createHoraInicio = '';
  createHoraFim = '';
  createLocal = '';
  searchTerm = '';
  statusFilter = 'ALL';
  pageNumber = 1;
  totalCount = 0;
  hasMore = false;
  _searchTimer;
  _stopLive;

  connectedCallback() {
    this.bootstrap();
    this._stopLive = startGaleraLiveRefresh(() => this.silentRefresh());
  }

  disconnectedCallback() {
    if (this._searchTimer) clearTimeout(this._searchTimer);
    if (typeof this._stopLive === 'function') {
      this._stopLive();
      this._stopLive = null;
    }
  }

  get hasMatches() {
    return this.matchesRaw.length > 0;
  }

  get horaOptions() {
    return HORA_OPTIONS;
  }

  get createGroupOptions() {
    return (this.memberGroups || []).filter((g) => g.isMembro);
  }

  get selectedGroupCapacityLabel() {
    const group = (this.memberGroups || []).find(
      (g) => g.id === this.createGrupoId
    );
    if (!group) {
      return '';
    }
    const max = group.maxMembros || 20;
    return `Vagas da partida: ${max} (capacidade do grupo)`;
  }

  get matches() {
    return this.matchesRaw.map((m) => {
      const status = m.status || '';
      const isEncerrada = status === 'Encerrada';
      const isAberta = status === 'Aberta';
      const max = m.maxJogadores != null ? Number(m.maxJogadores) : null;
      const ocup = m.ocupacao || 0;
      const hasCapacidade = max != null && max > 0;
      const percent = hasCapacidade
        ? Math.min(100, Math.round((ocup / max) * 100))
        : 0;
      const whenShort = this.formatWhenShort(m.dataHora, m.dataHoraFim);
      const localLabel = m.local || 'Local a definir';
      const observacoes = (m.observacoes || '').trim();
      const titleLabel =
        observacoes ||
        (m.local ? m.local : null) ||
        (whenShort !== 'Data a definir' ? `Partida · ${whenShort}` : 'Partida');

      return {
        ...m,
        isCompact: isEncerrada,
        grupoLabel: (m.grupoName || 'Grupo').toUpperCase(),
        titleLabel,
        localLabel,
        whenShort,
        statusLabel: isAberta
          ? 'Inscrições abertas'
          : status || 'Status',
        badgeClass: isAberta
          ? 'matches__badge matches__badge--open'
          : 'matches__badge matches__badge--draft',
        hasCapacidade,
        percent,
        percentLabel: hasCapacidade ? `${percent}%` : '',
        barStyle: `width:${percent}%`,
        ocupacaoDetail: hasCapacidade
          ? `${ocup} de ${max} jogadores`
          : `${ocup} inscrito${ocup === 1 ? '' : 's'}`,
        compactMeta: `${whenShort} · ${localLabel}`,
        participantsLabel: `${ocup} participante${ocup === 1 ? '' : 's'}`
      };
    });
  }

  formatWhenShort(dataHora, dataHoraFim) {
    if (!dataHora) return 'Data a definir';
    const d = new Date(dataHora);
    const day = d.toLocaleDateString('pt-BR', {
      day: '2-digit',
      month: '2-digit'
    });
    const hour = d.toLocaleTimeString('pt-BR', {
      hour: '2-digit',
      minute: '2-digit'
    });
    if (!dataHoraFim) {
      return `${day} • ${hour}`;
    }
    const fim = new Date(dataHoraFim).toLocaleTimeString('pt-BR', {
      hour: '2-digit',
      minute: '2-digit'
    });
    return `${day} • ${hour}–${fim}`;
  }

  get filterAllClass() {
    return this.chipClass('ALL');
  }
  get filterAbertaClass() {
    return this.chipClass('Aberta');
  }
  get filterRascunhoClass() {
    return this.chipClass('Rascunho');
  }
  get filterEncerradaClass() {
    return this.chipClass('Encerrada');
  }

  get prevDisabled() {
    return this.pageNumber <= 1 || this.isBusy;
  }
  get nextDisabled() {
    return !this.hasMore || this.isBusy;
  }
  get pageLabel() {
    if (!this.totalCount) return 'Nenhuma partida';
    const from = (this.pageNumber - 1) * PAGE_SIZE + 1;
    const to = Math.min(this.pageNumber * PAGE_SIZE, this.totalCount);
    return `${from}–${to} de ${this.totalCount}`;
  }

  chipClass(value) {
    return this.statusFilter === value
      ? 'matches__chip matches__chip--active'
      : 'matches__chip';
  }

  async bootstrap() {
    this.isLoading = true;
    this.loadError = '';
    try {
      this.memberGroups = (await listMyGroups()) || [];
      await this.loadPage(1);
    } catch (e) {
      this.loadError = this.resolveError(e);
      this.matchesRaw = [];
    } finally {
      this.isLoading = false;
    }
  }

  async loadPage(page) {
    const result = await listMyMatchesPaged({
      grupoId: null,
      statusFilter: this.statusFilter,
      searchTerm: this.searchTerm,
      pageNumber: page,
      pageSize: PAGE_SIZE
    });
    this.matchesRaw = result?.records || [];
    this.totalCount = result?.totalCount || 0;
    this.pageNumber = result?.pageNumber || page;
    this.hasMore = Boolean(result?.hasMore);
  }

  async silentRefresh() {
    if (this.isBusy || this.isLoading || this.showCreate) return;
    try {
      await this.loadPage(this.pageNumber);
    } catch (e) {
      // Mantém.
    }
  }

  handleSearch(e) {
    this.searchTerm = e.target.value || '';
    if (this._searchTimer) clearTimeout(this._searchTimer);
    // Sem isBusy: desabilitar o input tira o foco a cada tecla.
    this._searchTimer = setTimeout(() => this.reloadQuiet(), 300);
  }

  handleFilter(e) {
    const next = e.currentTarget.dataset.filter;
    if (!next || next === this.statusFilter) return;
    this.statusFilter = next;
    this.reload();
  }

  async reloadQuiet() {
    this.clearMessages();
    try {
      await this.loadPage(1);
    } catch (e) {
      this.actionError = this.resolveError(e);
    }
  }

  async reload() {
    this.isBusy = true;
    this.clearMessages();
    try {
      await this.loadPage(1);
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  async handlePrev() {
    if (this.prevDisabled) return;
    this.isBusy = true;
    try {
      await this.loadPage(this.pageNumber - 1);
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  async handleNext() {
    if (this.nextDisabled) return;
    this.isBusy = true;
    try {
      await this.loadPage(this.pageNumber + 1);
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  handleShowCreate() {
    this.showCreate = true;
    this.clearMessages();
    const groups = this.createGroupOptions;
    if (!this.createGrupoId && groups.length === 1) {
      this.createGrupoId = groups[0].id;
    }
  }
  handleCancelCreate() {
    this.showCreate = false;
    this.createGrupoId = '';
    this.createData = '';
    this.createHoraInicio = '';
    this.createHoraFim = '';
    this.createLocal = '';
  }
  handleGrupo(e) {
    this.createGrupoId = e.target.value;
  }
  handleData(e) {
    this.createData = e.target.value;
  }
  handleHoraInicio(e) {
    this.createHoraInicio = e.target.value;
  }
  handleHoraFim(e) {
    this.createHoraFim = e.target.value;
  }
  handleLocal(e) {
    this.createLocal = e.target.value;
  }

  async handleCreate(e) {
    e.preventDefault();
    this.clearMessages();
    try {
      const form = e.target;
      const grupoRaw = this.readField(form, 'grupo') || this.createGrupoId;
      const data = this.readField(form, 'data') || this.createData;
      const horaInicio =
        this.readField(form, 'hora-inicio') || this.createHoraInicio;
      const horaFim = this.readField(form, 'hora-fim') || this.createHoraFim;
      const local = this.readField(form, 'local');
      const group = this.resolveGroup(grupoRaw);
      if (!group) {
        throw new Error('Selecione o grupo.');
      }
      this.isBusy = true;
      const created = await createMatch({
        grupoId: group.id,
        dataHoraIso: this.toDataHoraIso(data, horaInicio),
        local: local == null ? this.createLocal : local,
        maxJogadores: group.maxMembros || null,
        observacoes: null,
        dataHoraFimIso: this.toDataHoraIso(data, horaFim, horaInicio)
      });
      this.handleCancelCreate();
      this.actionSuccess = 'Partida criada.';
      await this.loadPage(1);
      if (created?.id) {
        this.openMatch(created.id);
      }
    } catch (err) {
      this.actionError = this.resolveError(err);
    } finally {
      this.isBusy = false;
    }
  }

  readField(form, field) {
    const el = form?.querySelector?.(`[data-field="${field}"]`);
    if (!el) return '';
    if (el.tagName === 'SELECT') {
      const option = el.options[el.selectedIndex];
      if (!option || el.selectedIndex <= 0) return '';
      return (
        option.dataset.id ||
        option.dataset.value ||
        option.value ||
        option.textContent.trim()
      );
    }
    return el.value || '';
  }

  resolveGroup(raw) {
    const value = (raw || '').trim();
    const groups = this.createGroupOptions || [];
    const byId = groups.find((g) => g.id === value);
    if (byId) return byId;
    const byName = groups.find((g) => (g.name || '').trim() === value);
    if (byName) return byName;
    if (groups.length === 1) return groups[0];
    return null;
  }

  /**
   * date + time (parede do navegador) → ISO UTC para o Apex.
   * Safari no iPhone rejeita "YYYY-MM-DDTHH:mm" sem os segundos.
   * Se a hora de fim for menor ou igual à de início, vale o dia seguinte.
   */
  toDataHoraIso(dateValue, timeValue, startTimeValue) {
    const date = (dateValue || '').trim();
    const clock = /^(\d{2}):(\d{2})/.exec((timeValue || '').trim());
    if (!date || !clock) {
      throw new Error('Informe data, hora de início e hora de fim.');
    }
    let parsed = new Date(`${date}T${clock[1]}:${clock[2]}:00`);
    if (Number.isNaN(parsed.getTime())) {
      throw new Error('Data ou horário inválidos.');
    }
    const startClock = /^(\d{2}):(\d{2})/.exec((startTimeValue || '').trim());
    if (startClock) {
      const start = new Date(`${date}T${startClock[1]}:${startClock[2]}:00`);
      if (
        !Number.isNaN(start.getTime()) &&
        parsed.getTime() <= start.getTime()
      ) {
        parsed = new Date(parsed.getTime() + 24 * 60 * 60 * 1000);
      }
    }
    return parsed.toISOString();
  }

  handleOpen(e) {
    this.openMatch(e.currentTarget.dataset.id);
  }

  openMatch(partidaId) {
    this[NavigationMixin.Navigate]({
      type: 'comm__namedPage',
      attributes: { name: 'Home' },
      state: { gdr: 'partida', partidaId }
    });
  }

  clearMessages() {
    this.actionError = '';
    this.actionSuccess = '';
  }

  resolveError(error) {
    const bodyMessage = error?.body?.message;
    if (typeof bodyMessage === 'string' && bodyMessage.trim()) return bodyMessage;
    if (typeof error?.message === 'string' && error.message.trim()) return error.message;
    return 'Não foi possível concluir a operação.';
  }
}