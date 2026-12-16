import { LightningElement, api, wire } from "lwc";
import { CurrentPageReference, NavigationMixin } from "lightning/navigation";
import getMatchHeader from "@salesforce/apex/GaleraDaRedeMatchHubController.getMatchHeader";
import listParticipantsPaged from "@salesforce/apex/GaleraDaRedeMatchHubController.listParticipantsPaged";
import openMatch from "@salesforce/apex/GaleraDaRedeMatchHubController.openMatch";
import closeMatch from "@salesforce/apex/GaleraDaRedeMatchHubController.closeMatch";
import cancelMatch from "@salesforce/apex/GaleraDaRedeMatchHubController.cancelMatch";
import deleteMatch from "@salesforce/apex/GaleraDaRedeMatchHubController.deleteMatch";
import updateMatch from "@salesforce/apex/GaleraDaRedeMatchHubController.updateMatch";
import joinMatch from "@salesforce/apex/GaleraDaRedeMatchHubController.joinMatch";
import leaveMatch from "@salesforce/apex/GaleraDaRedeMatchHubController.leaveMatch";
import listEligibleGroupMembers from "@salesforce/apex/GaleraDaRedeMatchHubController.listEligibleGroupMembers";
import addParticipant from "@salesforce/apex/GaleraDaRedeMatchHubController.addParticipant";
import addParticipants from "@salesforce/apex/GaleraDaRedeMatchHubController.addParticipants";
import removeParticipant from "@salesforce/apex/GaleraDaRedeMatchHubController.removeParticipant";
import removeParticipants from "@salesforce/apex/GaleraDaRedeMatchHubController.removeParticipants";
import setPresence from "@salesforce/apex/GaleraDaRedeMatchHubController.setPresence";
import generateDraw from "@salesforce/apex/GaleraDaRedeMatchHubController.generateDraw";
import clearDraw from "@salesforce/apex/GaleraDaRedeMatchHubController.clearDraw";
import { startGaleraLiveRefresh } from "c/galeraDaRedeLiveRefresh";

const PAGE_SIZE = 12;

const HORA_OPTIONS = Array.from({ length: 24 }, (_, hour) => {
  const value = `${String(hour).padStart(2, "0")}:00`;
  return { value, label: value };
});

export default class GaleraDaRedeMatchDetail extends NavigationMixin(
  LightningElement
) {
  @api partidaId;

  header;
  participantsRaw = [];
  pageNumber = 1;
  totalCount = 0;
  hasMore = false;
  searchTerm = "";
  showParticipants = false;
  showAddParticipants = false;
  eligibleMembers = [];
  eligibleSearch = "";
  selectedEligibleIds = [];
  selectedParticipantIds = [];
  _pagingBack = false;
  isLoadingEligible = false;
  isLoading = true;
  isBusy = false;
  loadError = "";
  actionError = "";
  actionSuccess = "";
  showEdit = false;
  editData = "";
  editHoraInicio = "";
  editHoraFim = "";
  editLocal = "";
  editObservacoes = "";
  _resolvedId;
  _searchTimer;
  _eligibleSearchTimer;
  _stopLive;

  @wire(CurrentPageReference)
  handlePageRef(ref) {
    const fromState = ref?.state?.partidaId;
    if (fromState && fromState !== this._resolvedId) {
      this._resolvedId = fromState;
      this.bootstrap();
    }
  }

  connectedCallback() {
    if (this.partidaId) {
      this._resolvedId = this.partidaId;
      this.bootstrap();
    }
    this._stopLive = startGaleraLiveRefresh(() => this.silentRefresh());
  }

  renderedCallback() {
    this.markSelectAll(
      "eligible",
      this.selectedEligibleCount,
      this.allEligibleSelected
    );
    this.markSelectAll(
      "participants",
      this.selectedParticipantCount,
      this.allParticipantsSelected
    );
  }

  markSelectAll(kind, selectedCount, allSelected) {
    const box = this.template.querySelector(`[data-select-all="${kind}"]`);
    if (!box) return;
    box.indeterminate = selectedCount > 0 && !allSelected;
  }

  disconnectedCallback() {
    if (this._searchTimer) clearTimeout(this._searchTimer);
    if (this._eligibleSearchTimer) clearTimeout(this._eligibleSearchTimer);
    if (typeof this._stopLive === "function") {
      this._stopLive();
      this._stopLive = null;
    }
  }

  get effectiveId() {
    return this._resolvedId || this.partidaId;
  }

  get match() {
    return this.header?.match;
  }

  get draw() {
    return this.header?.draw;
  }

  get localLabel() {
    return this.match?.local || "Local a definir";
  }

  get whenLabel() {
    if (!this.match?.dataHora) return "Data a definir";
    const inicio = new Date(this.match.dataHora);
    const data = inicio.toLocaleDateString("pt-BR");
    const horaIni = inicio.toLocaleTimeString("pt-BR", {
      hour: "2-digit",
      minute: "2-digit"
    });
    if (!this.match.dataHoraFim) {
      return `${data} • ${horaIni}`;
    }
    const horaFim = new Date(this.match.dataHoraFim).toLocaleTimeString(
      "pt-BR",
      { hour: "2-digit", minute: "2-digit" }
    );
    return `${data} • ${horaIni}–${horaFim}`;
  }

  get canManage() {
    return Boolean(this.match?.canManage);
  }
  get canOpen() {
    const status = this.match?.status;
    return (
      this.canManage &&
      (status === "Rascunho" ||
        status === "Encerrada" ||
        status === "Cancelada")
    );
  }
  get openLabel() {
    return this.match?.status === "Encerrada" ||
      this.match?.status === "Cancelada"
      ? "Reabrir partida"
      : "Abrir inscrições";
  }
  get canClose() {
    return (
      this.canManage &&
      (this.match.status === "Aberta" || this.match.status === "Rascunho")
    );
  }
  get canCancel() {
    return this.canManage && this.match.status !== "Cancelada";
  }
  get canDelete() {
    return this.canManage;
  }
  get canEdit() {
    return this.canManage && this.match?.status !== "Cancelada";
  }

  get horaOptions() {
    return HORA_OPTIONS;
  }
  get canJoin() {
    return this.match?.status === "Aberta" && !this.header?.iAmInscrito;
  }
  get canLeave() {
    return this.match?.status === "Aberta" && this.header?.iAmInscrito;
  }
  get canDraw() {
    return (
      this.canManage &&
      (this.match.status === "Aberta" || this.match.status === "Encerrada")
    );
  }
  get canClearDraw() {
    return this.canDraw && this.hasDraw;
  }
  get canAddParticipants() {
    return this.canManage && this.match?.status === "Aberta";
  }
  get hasEligibleMembers() {
    return (this.eligibleMembers || []).length > 0;
  }

  get eligibleRows() {
    const selected = new Set(this.selectedEligibleIds || []);
    return (this.eligibleMembers || []).map((m) => {
      const isSelected = selected.has(m.jogadorId);
      return {
        ...m,
        selected: isSelected,
        selectLabel: `Selecionar ${m.displayName}`,
        rowClass: isSelected ? "row row--selected" : "row"
      };
    });
  }

  get selectedEligibleCount() {
    return (this.selectedEligibleIds || []).length;
  }

  get addSelectedDisabled() {
    return this.isBusy || this.selectedEligibleCount === 0;
  }

  get addSelectedLabel() {
    const count = this.selectedEligibleCount;
    return count > 0
      ? `Incluir selecionados (${count})`
      : "Incluir selecionados";
  }

  get allEligibleSelected() {
    const rows = this.eligibleMembers || [];
    if (!rows.length) return false;
    const selected = new Set(this.selectedEligibleIds || []);
    return rows.every((m) => selected.has(m.jogadorId));
  }

  get participants() {
    const isOrg = Boolean(this.match?.isOrganizador);
    const aberta = this.match?.status === "Aberta";
    const canRemove = this.canAddParticipants;
    const selected = new Set(this.selectedParticipantIds || []);
    return (this.participantsRaw || []).map((p) => {
      const displayName =
        p.displayName || p.nomeCompleto || p.apelido || "Jogador";
      const isSelected = selected.has(p.id);
      return {
        ...p,
        displayName,
        initial: this.initialFromName(displayName),
        showPresente: isOrg && aberta && p.status !== "Presente",
        showRemove: canRemove,
        selected: isSelected,
        selectLabel: `Selecionar ${displayName}`,
        rowClass: isSelected ? "row row--selected" : "row"
      };
    });
  }

  get selectedParticipantCount() {
    return (this.selectedParticipantIds || []).length;
  }

  get removeSelectedDisabled() {
    return this.isBusy || this.selectedParticipantCount === 0;
  }

  get removeSelectedLabel() {
    const count = this.selectedParticipantCount;
    return count > 0
      ? `Excluir selecionados (${count})`
      : "Excluir selecionados";
  }

  get allParticipantsSelected() {
    const rows = this.participantsRaw || [];
    if (!rows.length) return false;
    const selected = new Set(this.selectedParticipantIds || []);
    return rows.every((p) => selected.has(p.id));
  }

  get participantSelectAllLabel() {
    return this.totalCount > PAGE_SIZE
      ? 'Selecionar desta página'
      : 'Selecionar todos';
  }

  get hasParticipants() {
    return this.participants.length > 0;
  }

  get previewAvatars() {
    const previews = this.header?.previewParticipants || [];
    return previews.slice(0, 4).map((member, index) => ({
      key: `preview-${index}`,
      letter: this.initialFromName(member.initial || member.apelido)
    }));
  }

  get hasPreviewAvatars() {
    return this.previewAvatars.length > 0;
  }

  get hasMorePreview() {
    const total = this.match?.ocupacao || 0;
    return total > this.previewAvatars.length;
  }

  get morePreviewLabel() {
    const total = this.match?.ocupacao || 0;
    const more = Math.max(0, total - this.previewAvatars.length);
    return `+${more} participantes`;
  }

  initialFromName(name) {
    const value = (name || "").toString().trim();
    return value ? value.charAt(0).toUpperCase() : "?";
  }

  get prevDisabled() {
    return this.pageNumber <= 1 || this.isBusy;
  }
  get nextDisabled() {
    return !this.hasMore || this.isBusy;
  }
  get pageLabel() {
    if (!this.totalCount) return "Nenhum participante";
    const from = (this.pageNumber - 1) * PAGE_SIZE + 1;
    const to = Math.min(this.pageNumber * PAGE_SIZE, this.totalCount);
    return `${from}–${to} de ${this.totalCount}`;
  }

  get drawMembers() {
    return this.draw?.members || [];
  }
  get drawStatusLabel() {
    return this.draw?.status || "—";
  }
  get drawTeamCount() {
    return this.draw?.teamCount || this.drawTeams.length || 0;
  }
  get drawTitularCount() {
    if (this.draw?.titularCount != null) return this.draw.titularCount;
    return this.drawTeams.reduce(
      (sum, team) => sum + (team.members || []).length,
      0
    );
  }
  get drawReservaCount() {
    return this.draw?.reservaCount || this.drawReservas.length || 0;
  }
  get drawMediaGeral() {
    const v = this.draw?.mediaGeral;
    return v == null ? "—" : Number(v).toFixed(2);
  }
  get drawDiffMedias() {
    const v = this.draw?.diffMedias;
    return v == null ? "—" : Number(v).toFixed(2);
  }
  get drawTimesComRede() {
    return this.draw?.timesComRede == null ? 0 : this.draw.timesComRede;
  }
  get drawAlertas() {
    return (this.draw?.alertas || []).map((text, index) => ({
      key: `alerta-${index}`,
      text
    }));
  }
  get hasDrawAlertas() {
    return this.drawAlertas.length > 0;
  }
  get drawReservas() {
    return (this.draw?.reservas || []).map((m) => this.mapDrawMember(m));
  }
  get hasDrawReservas() {
    return this.drawReservas.length > 0;
  }
  get drawTeams() {
    const teams = this.draw?.teams;
    if (teams && teams.length) {
      return teams.map((team, index) => {
        const members = (team.members || []).map((m) => this.mapDrawMember(m));
        const redeCount =
          team.redeCount != null
            ? team.redeCount
            : members.filter((m) => m.jogaFixoRede).length;
        return {
          key: team.name || `time-${index}`,
          name: team.name,
          mediaLabel: team.media == null ? "—" : Number(team.media).toFixed(2),
          redeCount,
          redeLabel:
            redeCount === 1 ? "1 fixo na rede" : `${redeCount} fixos na rede`,
          members
        };
      });
    }
    const byName = new Map();
    for (const m of this.drawMembers) {
      const name = m.timeName || "Time";
      if (!byName.has(name)) byName.set(name, []);
      byName.get(name).push(this.mapDrawMember(m));
    }
    return Array.from(byName.entries()).map(([name, members], index) => {
      const redeCount = members.filter((m) => m.jogaFixoRede).length;
      return {
        key: name || `time-${index}`,
        name,
        mediaLabel: "—",
        redeCount,
        redeLabel:
          redeCount === 1 ? "1 fixo na rede" : `${redeCount} fixos na rede`,
        members
      };
    });
  }
  get hasDraw() {
    return this.drawTeams.some((t) => (t.members || []).length > 0);
  }

  mapDrawMember(m) {
    const displayName = m.displayName || m.apelido || "Jogador";
    const rating = m.rating == null ? null : Number(m.rating);
    const showRating = rating != null && !m.ratingProvisional;
    const jogaFixoRede = Boolean(m.jogaFixoRede);
    return {
      ...m,
      displayName,
      initial: this.initialFromName(displayName),
      fotoUrl: m.fotoUrl || null,
      funcao: m.funcao || "",
      jogaFixoRede,
      showRating,
      ratingLabel: showRating ? rating.toFixed(1) : "",
      playerClass: jogaFixoRede
        ? "player-chip player-chip--rede"
        : "player-chip"
    };
  }

  async bootstrap() {
    if (!this.effectiveId) return;
    this.isLoading = true;
    this.loadError = "";
    this.showParticipants = false;
    this.participantsRaw = [];
    try {
      this.header = await getMatchHeader({ partidaId: this.effectiveId });
    } catch (e) {
      this.loadError = this.resolveError(e);
      this.header = null;
    } finally {
      this.isLoading = false;
    }
  }

  async silentRefresh() {
    if (
      this.isBusy ||
      this.isLoading ||
      this.showEdit ||
      this.showAddParticipants ||
      (this.selectedParticipantIds || []).length > 0 ||
      !this.effectiveId
    ) {
      return;
    }
    try {
      this.header = await getMatchHeader({ partidaId: this.effectiveId });
      if (this.showParticipants) {
        await this.loadParticipants(this.pageNumber);
      }
    } catch (e) {
      // Mantém.
    }
  }

  async handleToggleParticipants() {
    this.showParticipants = !this.showParticipants;
    if (this.showParticipants && this.participantsRaw.length === 0) {
      this.isBusy = true;
      try {
        await this.loadParticipants(1);
      } catch (e) {
        this.actionError = this.resolveError(e);
      } finally {
        this.isBusy = false;
      }
    }
  }

  async handleToggleAddParticipants() {
    if (!this.canAddParticipants) return;
    this.showAddParticipants = !this.showAddParticipants;
    this.clearMessages();
    this.selectedEligibleIds = [];
    if (this.showAddParticipants) {
      this.eligibleSearch = "";
      await this.loadEligibleMembers();
    } else {
      this.eligibleMembers = [];
    }
  }

  handleEligibleSearch(e) {
    this.eligibleSearch = e.target.value || "";
    if (this._eligibleSearchTimer) clearTimeout(this._eligibleSearchTimer);
    this._eligibleSearchTimer = setTimeout(async () => {
      try {
        await this.loadEligibleMembers();
      } catch (err) {
        this.actionError = this.resolveError(err);
      }
    }, 300);
  }

  async loadEligibleMembers() {
    if (!this.effectiveId) return;
    this.isLoadingEligible = true;
    try {
      const rows =
        (await listEligibleGroupMembers({
          partidaId: this.effectiveId,
          searchTerm: this.eligibleSearch
        })) || [];
      this.eligibleMembers = rows.map((m) => {
        const displayName =
          m.displayName || m.nomeCompleto || m.apelido || "Jogador";
        return {
          ...m,
          displayName,
          initial: this.initialFromName(displayName)
        };
      });
      const visible = new Set(this.eligibleMembers.map((m) => m.jogadorId));
      this.selectedEligibleIds = (this.selectedEligibleIds || []).filter((id) =>
        visible.has(id)
      );
    } catch (e) {
      this.eligibleMembers = [];
      this.actionError = this.resolveError(e);
    } finally {
      this.isLoadingEligible = false;
    }
  }

  handleEligibleCheck(e) {
    const jogadorId = e.currentTarget.dataset.id;
    if (!jogadorId) return;
    this.selectedEligibleIds = this.toggleId(
      this.selectedEligibleIds,
      jogadorId,
      e.target.checked
    );
  }

  handleToggleAllEligible(e) {
    if (e.target.checked) {
      this.selectedEligibleIds = (this.eligibleMembers || []).map(
        (m) => m.jogadorId
      );
      return;
    }
    this.selectedEligibleIds = [];
  }

  handleParticipantCheck(e) {
    const participacaoId = e.currentTarget.dataset.id;
    if (!participacaoId) return;
    this.selectedParticipantIds = this.toggleId(
      this.selectedParticipantIds,
      participacaoId,
      e.target.checked
    );
  }

  handleToggleAllParticipants(e) {
    if (e.target.checked) {
      this.selectedParticipantIds = (this.participantsRaw || []).map(
        (p) => p.id
      );
      return;
    }
    this.selectedParticipantIds = [];
  }

  toggleId(ids, id, checked) {
    const next = new Set(ids || []);
    if (checked) next.add(id);
    else next.delete(id);
    return Array.from(next);
  }

  async handleAddParticipant(e) {
    const jogadorId = e.currentTarget.dataset.id;
    if (!jogadorId || this.isBusy) return;
    await this.addJogadores([jogadorId], "Participante adicionado.");
  }

  async handleAddSelected() {
    const ids = [...(this.selectedEligibleIds || [])];
    if (!ids.length || this.isBusy) return;
    const message =
      ids.length === 1
        ? "Participante adicionado."
        : `${ids.length} participantes adicionados.`;
    await this.addJogadores(ids, message);
  }

  async addJogadores(jogadorIds, successMessage) {
    this.isBusy = true;
    this.clearMessages();
    try {
      if (jogadorIds.length === 1) {
        await addParticipant({
          partidaId: this.effectiveId,
          jogadorId: jogadorIds[0]
        });
      } else {
        await addParticipants({
          partidaId: this.effectiveId,
          jogadorIds
        });
      }
      this.selectedEligibleIds = (this.selectedEligibleIds || []).filter(
        (id) => !jogadorIds.includes(id)
      );
      await this.refreshRoster({ revealParticipants: true });
      this.actionSuccess = successMessage;
    } catch (err) {
      this.actionError = this.resolveError(err);
    } finally {
      this.isBusy = false;
    }
  }

  async handleRemoveParticipant(e) {
    const participacaoId = e.currentTarget.dataset.id;
    const nome = e.currentTarget.dataset.name || "este participante";
    if (!participacaoId || this.isBusy || !this.canAddParticipants) return;
    // eslint-disable-next-line no-alert
    const ok = window.confirm(`Remover ${nome} da partida?`);
    if (!ok) return;
    await this.removeParticipacoes([participacaoId], "Participante removido.");
  }

  async handleRemoveSelected() {
    const ids = [...(this.selectedParticipantIds || [])];
    if (!ids.length || this.isBusy || !this.canAddParticipants) return;
    const message =
      ids.length === 1
        ? "Remover este participante da partida?"
        : `Remover ${ids.length} participantes da partida?`;
    // eslint-disable-next-line no-alert
    const ok = window.confirm(message);
    if (!ok) return;
    const success =
      ids.length === 1
        ? "Participante removido."
        : `${ids.length} participantes removidos.`;
    await this.removeParticipacoes(ids, success);
  }

  async removeParticipacoes(participacaoIds, successMessage) {
    this.isBusy = true;
    this.clearMessages();
    try {
      if (participacaoIds.length === 1) {
        await removeParticipant({ participacaoId: participacaoIds[0] });
      } else {
        await removeParticipants({ participacaoIds });
      }
      this.selectedParticipantIds = (this.selectedParticipantIds || []).filter(
        (id) => !participacaoIds.includes(id)
      );
      await this.refreshRoster();
      this.actionSuccess = successMessage;
    } catch (err) {
      this.actionError = this.resolveError(err);
    } finally {
      this.isBusy = false;
    }
  }

  async refreshRoster({ revealParticipants = false } = {}) {
    this.header = await getMatchHeader({ partidaId: this.effectiveId });
    if (revealParticipants) {
      this.showParticipants = true;
    }
    if (this.showParticipants) {
      const page = revealParticipants ? 1 : this.pageNumber;
      await this.loadParticipants(page);
    }
    if (this.showAddParticipants) {
      await this.loadEligibleMembers();
    }
  }

  async loadParticipants(page) {
    const result = await listParticipantsPaged({
      partidaId: this.effectiveId,
      statusFilter: null,
      searchTerm: this.searchTerm,
      pageNumber: page,
      pageSize: PAGE_SIZE
    });
    const records = result?.records || [];
    if (records.length === 0 && page > 1 && !this._pagingBack) {
      this._pagingBack = true;
      try {
        await this.loadParticipants(page - 1);
      } finally {
        this._pagingBack = false;
      }
      return;
    }
    this.participantsRaw = records;
    this.totalCount = result?.totalCount || 0;
    this.pageNumber = result?.pageNumber || page;
    this.hasMore = Boolean(result?.hasMore);
    const visible = new Set(records.map((row) => row.id));
    this.selectedParticipantIds = (this.selectedParticipantIds || []).filter(
      (id) => visible.has(id)
    );
  }

  handleSearch(e) {
    this.searchTerm = e.target.value || "";
    if (this._searchTimer) clearTimeout(this._searchTimer);
    // Sem isBusy: desabilitar o input tira o foco a cada tecla.
    this._searchTimer = setTimeout(async () => {
      try {
        await this.loadParticipants(1);
      } catch (err) {
        this.actionError = this.resolveError(err);
      }
    }, 300);
  }

  async handlePrev() {
    if (this.prevDisabled) return;
    this.isBusy = true;
    try {
      await this.loadParticipants(this.pageNumber - 1);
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
      await this.loadParticipants(this.pageNumber + 1);
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  async runAction(fn, successMsg) {
    this.isBusy = true;
    this.clearMessages();
    try {
      await fn();
      this.header = await getMatchHeader({ partidaId: this.effectiveId });
      if (this.showParticipants) {
        await this.loadParticipants(this.pageNumber);
      }
      this.actionSuccess = successMsg;
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  handleOpen() {
    return this.runAction(
      () => openMatch({ partidaId: this.effectiveId }),
      "Inscrições abertas."
    );
  }
  handleClose() {
    return this.runAction(
      () => closeMatch({ partidaId: this.effectiveId }),
      "Partida encerrada."
    );
  }
  handleCancelMatch() {
    return this.runAction(
      () => cancelMatch({ partidaId: this.effectiveId }),
      "Partida cancelada."
    );
  }

  handleShowEdit() {
    if (!this.canEdit) return;
    this.showEdit = true;
    this.clearMessages();
    const parts = this.splitDateTime(this.match?.dataHora);
    const fim = this.splitDateTime(this.match?.dataHoraFim);
    this.editData = parts.date;
    this.editHoraInicio = parts.time;
    this.editHoraFim = fim.time;
    this.editLocal = this.match?.local || "";
    this.editObservacoes = this.match?.observacoes || "";
  }

  handleCancelEdit() {
    this.showEdit = false;
    this.editData = "";
    this.editHoraInicio = "";
    this.editHoraFim = "";
    this.editLocal = "";
    this.editObservacoes = "";
  }

  handleEditData(e) {
    this.editData = e.target.value;
  }
  handleEditHoraInicio(e) {
    this.editHoraInicio = e.target.value;
  }
  handleEditHoraFim(e) {
    this.editHoraFim = e.target.value;
  }
  handleEditLocal(e) {
    this.editLocal = e.target.value;
  }
  handleEditObservacoes(e) {
    this.editObservacoes = e.target.value;
  }

  async handleSaveEdit(e) {
    e.preventDefault();
    if (!this.canEdit || this.isBusy) return;
    this.isBusy = true;
    this.clearMessages();
    try {
      await updateMatch({
        partidaId: this.effectiveId,
        dataHoraIso: this.toDataHoraIso(this.editData, this.editHoraInicio),
        local: this.editLocal,
        observacoes: this.editObservacoes,
        dataHoraFimIso: this.toDataHoraIso(
          this.editData,
          this.editHoraFim,
          this.editHoraInicio
        )
      });
      this.header = await getMatchHeader({ partidaId: this.effectiveId });
      this.handleCancelEdit();
      this.actionSuccess = "Partida atualizada.";
    } catch (err) {
      this.actionError = this.resolveError(err);
    } finally {
      this.isBusy = false;
    }
  }

  splitDateTime(value) {
    if (!value) return { date: "", time: "" };
    const d = value instanceof Date ? value : new Date(value);
    if (Number.isNaN(d.getTime())) return { date: "", time: "" };
    const pad = (n) => String(n).padStart(2, "0");
    return {
      date: `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`,
      time: `${pad(d.getHours())}:00`
    };
  }

  toDataHoraIso(dateValue, timeValue, startTimeValue) {
    const date = (dateValue || "").trim();
    const clock = /^(\d{2}):(\d{2})/.exec((timeValue || "").trim());
    if (!date || !clock) {
      throw new Error("Informe data, hora de início e hora de fim.");
    }
    let parsed = new Date(`${date}T${clock[1]}:${clock[2]}:00`);
    if (Number.isNaN(parsed.getTime())) {
      throw new Error("Data ou horário inválidos.");
    }
    const startClock = /^(\d{2}):(\d{2})/.exec((startTimeValue || "").trim());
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

  async handleDeleteMatch() {
    if (!this.canDelete) return;
    // eslint-disable-next-line no-alert
    const ok = window.confirm("Excluir esta partida permanentemente?");
    if (!ok) return;
    this.isBusy = true;
    this.clearMessages();
    try {
      await deleteMatch({ partidaId: this.effectiveId });
      this.handleBack();
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }
  handleJoin() {
    return this.runAction(
      () => joinMatch({ partidaId: this.effectiveId }),
      "Inscrição confirmada."
    );
  }
  handleLeave() {
    return this.runAction(
      () => leaveMatch({ partidaId: this.effectiveId }),
      "Você saiu da partida."
    );
  }
  handleDraw() {
    return this.runAction(
      () => generateDraw({ partidaId: this.effectiveId }),
      "Times sorteados."
    );
  }

  handleClearDraw() {
    if (!this.canClearDraw || this.isBusy) return;
    // eslint-disable-next-line no-alert
    const ok = window.confirm(
      "Limpar o sorteio atual? Os times deixarão de aparecer nesta partida."
    );
    if (!ok) return;
    return this.runAction(
      () => clearDraw({ partidaId: this.effectiveId }),
      "Sorteio limpo."
    );
  }

  handlePresence(e) {
    const participacaoId = e.currentTarget.dataset.id;
    return this.runAction(
      () => setPresence({ participacaoId, status: "Presente" }),
      "Presença atualizada."
    );
  }

  handleBack() {
    this[NavigationMixin.Navigate]({
      type: "comm__namedPage",
      attributes: { name: "Home" },
      state: { gdr: "partidas" }
    });
  }

  clearMessages() {
    this.actionError = "";
    this.actionSuccess = "";
  }

  resolveError(error) {
    const bodyMessage = error?.body?.message;
    if (typeof bodyMessage === "string" && bodyMessage.trim())
      return bodyMessage;
    if (typeof error?.message === "string" && error.message.trim())
      return error.message;
    return "Não foi possível concluir a operação.";
  }
}
