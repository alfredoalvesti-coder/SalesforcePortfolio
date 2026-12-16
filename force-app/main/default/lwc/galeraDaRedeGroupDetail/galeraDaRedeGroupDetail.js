import { LightningElement, api, wire } from "lwc";
import { CurrentPageReference, NavigationMixin } from "lightning/navigation";
import getGroupHeader from "@salesforce/apex/GaleraDaRedeGroupController.getGroupHeader";
import listMembersPaged from "@salesforce/apex/GaleraDaRedeGroupController.listMembersPaged";
import leaveGroup from "@salesforce/apex/GaleraDaRedeGroupController.leaveGroup";
import deleteGroup from "@salesforce/apex/GaleraDaRedeGroupController.deleteGroup";
import setMemberRole from "@salesforce/apex/GaleraDaRedeGroupController.setMemberRole";
import regenerateInviteCode from "@salesforce/apex/GaleraDaRedeGroupController.regenerateInviteCode";
import updateGroupMaxMembros from "@salesforce/apex/GaleraDaRedeGroupController.updateGroupMaxMembros";
import listMyMatchesPaged from "@salesforce/apex/GaleraDaRedeMatchHubController.listMyMatchesPaged";
import { startGaleraLiveRefresh } from "c/galeraDaRedeLiveRefresh";

const PAGE_SIZE = 12;

export default class GaleraDaRedeGroupDetail extends NavigationMixin(
  LightningElement
) {
  @api grupoId;

  header;
  membersRaw = [];
  matchesRaw = [];
  activeTab = "info";
  memberSearch = "";
  memberPage = 1;
  memberTotal = 0;
  memberHasMore = false;
  matchPage = 1;
  matchTotal = 0;
  matchHasMore = false;
  isLoading = true;
  isBusy = false;
  loadError = "";
  actionError = "";
  actionSuccess = "";
  editMaxMembros = 20;
  _resolvedId;
  _memberTimer;
  _stopLive;

  @wire(CurrentPageReference)
  handlePageRef(ref) {
    const fromState = ref?.state?.grupoId;
    if (fromState && fromState !== this._resolvedId) {
      this._resolvedId = fromState;
      this.bootstrap();
    }
  }

  connectedCallback() {
    if (this.grupoId) {
      this._resolvedId = this.grupoId;
      this.bootstrap();
    }
    this._stopLive = startGaleraLiveRefresh(() => this.silentRefresh());
  }

  disconnectedCallback() {
    if (this._memberTimer) {
      clearTimeout(this._memberTimer);
    }
    if (typeof this._stopLive === "function") {
      this._stopLive();
      this._stopLive = null;
    }
  }

  get effectiveId() {
    return this._resolvedId || this.grupoId;
  }

  get showInfo() {
    return this.activeTab === "info";
  }
  get showMembers() {
    return this.activeTab === "members";
  }
  get showMatches() {
    return this.activeTab === "matches";
  }

  get tabInfoClass() {
    return this.tabClass("info");
  }
  get tabMembersClass() {
    return this.tabClass("members");
  }
  get tabMatchesClass() {
    return this.tabClass("matches");
  }

  get members() {
    const isOrg = Boolean(this.header?.isOrganizador);
    return (this.membersRaw || []).map((m) => ({
      ...m,
      displayName: this.memberFullName(m),
      showPromote: isOrg && !m.isMe && m.papel !== "Organizador",
      showDemote: isOrg && !m.isMe && m.papel === "Organizador"
    }));
  }

  get hasMembers() {
    return this.members.length > 0;
  }
  get hasMatches() {
    return this.matchesRaw.length > 0;
  }

  get matches() {
    return (this.matchesRaw || []).map((m) => ({
      ...m,
      whenLabel: this.formatMatchWhen(m.dataHora, m.dataHoraFim),
      localLabel: m.local || "Local a definir"
    }));
  }

  get memberPrevDisabled() {
    return this.memberPage <= 1 || this.isBusy;
  }
  get memberNextDisabled() {
    return !this.memberHasMore || this.isBusy;
  }
  get matchPrevDisabled() {
    return this.matchPage <= 1 || this.isBusy;
  }
  get matchNextDisabled() {
    return !this.matchHasMore || this.isBusy;
  }

  memberFullName(member) {
    const full = (member?.nomeCompleto || "").trim();
    if (full) {
      return full;
    }
    const nick = (member?.apelido || "").trim();
    return nick || "Jogador";
  }

  get memberPageLabel() {
    return this.pageLabel(this.memberPage, this.memberTotal);
  }
  get matchPageLabel() {
    return this.pageLabel(this.matchPage, this.matchTotal);
  }

  get membrosHeaderLabel() {
    const n = this.header?.memberCount || 0;
    const max = this.header?.maxMembros || 20;
    const unit = n === 1 ? "membro" : "membros";
    return `${n} / ${max} ${unit}`;
  }

  get canDeleteGroup() {
    return Boolean(this.header?.isCriador);
  }

  tabClass(tab) {
    return this.activeTab === tab ? "tabs__btn tabs__btn--active" : "tabs__btn";
  }

  pageLabel(page, total) {
    if (!total) {
      return "Nenhum registro";
    }
    const from = (page - 1) * PAGE_SIZE + 1;
    const to = Math.min(page * PAGE_SIZE, total);
    return `${from}–${to} de ${total}`;
  }

  async bootstrap() {
    if (!this.effectiveId) {
      return;
    }
    this.isLoading = true;
    this.loadError = "";
    try {
      this.header = await getGroupHeader({ grupoId: this.effectiveId });
      this.editMaxMembros = this.header?.maxMembros || 20;
      this.activeTab = "info";
      this.membersRaw = [];
      this.matchesRaw = [];
    } catch (e) {
      this.loadError = this.resolveError(e);
      this.header = null;
    } finally {
      this.isLoading = false;
    }
  }

  async silentRefresh() {
    if (this.isBusy || this.isLoading || !this.effectiveId) {
      return;
    }
    try {
      this.header = await getGroupHeader({ grupoId: this.effectiveId });
      this.editMaxMembros = this.header?.maxMembros || this.editMaxMembros;
      if (this.showMembers) {
        await this.loadMembers(this.memberPage);
      }
      if (this.showMatches) {
        await this.loadMatches(this.matchPage);
      }
    } catch (e) {
      // Mantém estado.
    }
  }

  async handleTab(e) {
    const tab = e.currentTarget.dataset.tab;
    if (!tab || tab === this.activeTab) {
      return;
    }
    this.activeTab = tab;
    this.clearMessages();
    this.isBusy = true;
    try {
      if (tab === "members" && this.membersRaw.length === 0) {
        await this.loadMembers(1);
      }
      if (tab === "matches" && this.matchesRaw.length === 0) {
        await this.loadMatches(1);
      }
    } catch (err) {
      this.actionError = this.resolveError(err);
    } finally {
      this.isBusy = false;
    }
  }

  async loadMembers(page) {
    const result = await listMembersPaged({
      grupoId: this.effectiveId,
      searchTerm: this.memberSearch,
      pageNumber: page,
      pageSize: PAGE_SIZE
    });
    this.membersRaw = result?.records || [];
    this.memberTotal = result?.totalCount || 0;
    this.memberPage = result?.pageNumber || page;
    this.memberHasMore = Boolean(result?.hasMore);
  }

  async loadMatches(page) {
    const result = await listMyMatchesPaged({
      grupoId: this.effectiveId,
      statusFilter: "ALL",
      searchTerm: null,
      pageNumber: page,
      pageSize: PAGE_SIZE
    });
    this.matchesRaw = result?.records || [];
    this.matchTotal = result?.totalCount || 0;
    this.matchPage = result?.pageNumber || page;
    this.matchHasMore = Boolean(result?.hasMore);
  }

  handleMemberSearch(e) {
    this.memberSearch = e.target.value || "";
    if (this._memberTimer) {
      clearTimeout(this._memberTimer);
    }
    // Sem isBusy: desabilitar o input tira o foco a cada tecla.
    this._memberTimer = setTimeout(async () => {
      try {
        await this.loadMembers(1);
      } catch (err) {
        this.actionError = this.resolveError(err);
      }
    }, 300);
  }

  async handleMemberPrev() {
    if (this.memberPrevDisabled) return;
    this.isBusy = true;
    try {
      await this.loadMembers(this.memberPage - 1);
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  async handleMemberNext() {
    if (this.memberNextDisabled) return;
    this.isBusy = true;
    try {
      await this.loadMembers(this.memberPage + 1);
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  async handleMatchPrev() {
    if (this.matchPrevDisabled) return;
    this.isBusy = true;
    try {
      await this.loadMatches(this.matchPage - 1);
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  async handleMatchNext() {
    if (this.matchNextDisabled) return;
    this.isBusy = true;
    try {
      await this.loadMatches(this.matchPage + 1);
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  async handleSetRole(e) {
    const membroId = e.currentTarget.dataset.id;
    const papel = e.currentTarget.dataset.papel;
    this.isBusy = true;
    this.clearMessages();
    try {
      await setMemberRole({ membroId, papel });
      this.actionSuccess = "Papel atualizado.";
      this.header = await getGroupHeader({ grupoId: this.effectiveId });
      await this.loadMembers(this.memberPage);
    } catch (err) {
      this.actionError = this.resolveError(err);
    } finally {
      this.isBusy = false;
    }
  }

  async handleRegenerateCode() {
    this.isBusy = true;
    this.clearMessages();
    try {
      const code = await regenerateInviteCode({ grupoId: this.effectiveId });
      this.header = { ...this.header, codigoConvite: code };
      this.actionSuccess = "Código renovado.";
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  handleEditMaxMembros(e) {
    this.editMaxMembros = Number(e.target.value);
  }

  async handleSaveMaxMembros() {
    if (!this.header?.isOrganizador || this.isBusy) {
      return;
    }
    this.isBusy = true;
    this.clearMessages();
    try {
      this.header = await updateGroupMaxMembros({
        grupoId: this.effectiveId,
        maxMembros: this.editMaxMembros
      });
      this.editMaxMembros = this.header?.maxMembros || this.editMaxMembros;
      this.actionSuccess = "Máximo de membros atualizado.";
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  async handleLeave() {
    this.isBusy = true;
    this.clearMessages();
    try {
      await leaveGroup({ grupoId: this.effectiveId });
      this[NavigationMixin.Navigate]({
        type: "comm__namedPage",
        attributes: { name: "Home" },
        state: { gdr: "grupos" }
      });
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  async handleDeleteGroup() {
    if (!this.canDeleteGroup) return;
    // eslint-disable-next-line no-alert
    const ok = window.confirm(
      "Excluir este grupo? Ele deixará de aparecer para os membros."
    );
    if (!ok) return;
    this.isBusy = true;
    this.clearMessages();
    try {
      await deleteGroup({ grupoId: this.effectiveId });
      this.handleBack();
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  handleBack() {
    this[NavigationMixin.Navigate]({
      type: "comm__namedPage",
      attributes: { name: "Home" },
      state: { gdr: "grupos" }
    });
  }

  handleOpenMatch(e) {
    const partidaId = e.currentTarget.dataset.id;
    this[NavigationMixin.Navigate]({
      type: "comm__namedPage",
      attributes: { name: "Home" },
      state: { gdr: "partida", partidaId }
    });
  }

  formatMatchWhen(dataHora, dataHoraFim) {
    if (!dataHora) return "Data a definir";
    const d = new Date(dataHora);
    const day = d.toLocaleDateString("pt-BR", {
      day: "2-digit",
      month: "2-digit"
    });
    const hour = d.toLocaleTimeString("pt-BR", {
      hour: "2-digit",
      minute: "2-digit"
    });
    if (!dataHoraFim) {
      return `${day} ${hour}`;
    }
    const fim = new Date(dataHoraFim).toLocaleTimeString("pt-BR", {
      hour: "2-digit",
      minute: "2-digit"
    });
    return `${day} ${hour}–${fim}`;
  }

  clearMessages() {
    this.actionError = "";
    this.actionSuccess = "";
  }

  resolveError(error) {
    const bodyMessage = error?.body?.message;
    if (typeof bodyMessage === "string" && bodyMessage.trim()) {
      return bodyMessage;
    }
    if (typeof error?.message === "string" && error.message.trim()) {
      return error.message;
    }
    return "Não foi possível concluir a operação.";
  }
}
