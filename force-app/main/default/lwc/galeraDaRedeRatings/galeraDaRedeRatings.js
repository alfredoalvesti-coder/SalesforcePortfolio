import { LightningElement } from "lwc";
import listPlayersPaged from "@salesforce/apex/GaleraDaRedeRatingController.listPlayersPaged";
import savePeerRating from "@salesforce/apex/GaleraDaRedeRatingController.savePeerRating";
import getHomePayload from "@salesforce/apex/GaleraDaRedePlayerController.getHomePayload";
import { startGaleraLiveRefresh } from "c/galeraDaRedeLiveRefresh";

const PAGE_SIZE = 12;

export default class GaleraDaRedeRatings extends LightningElement {
  playersRaw = [];
  skills = [];
  selectedId = null;
  selectedDisplayName = "";
  rateSkills = [];
  searchTerm = "";
  filterStatus = "PENDING";
  pageNumber = 1;
  totalCount = 0;
  hasMore = false;
  pendingCount = 0;
  isLoading = true;
  isBusy = false;
  loadError = "";
  actionError = "";
  actionSuccess = "";
  _searchTimer;
  _stopLive;

  connectedCallback() {
    this.bootstrap();
    this._stopLive = startGaleraLiveRefresh(() => this.silentRefresh());
  }

  disconnectedCallback() {
    if (this._searchTimer) {
      clearTimeout(this._searchTimer);
    }
    if (typeof this._stopLive === "function") {
      this._stopLive();
      this._stopLive = null;
    }
  }

  get hasPlayers() {
    return this.playersRaw.length > 0;
  }

  get showForm() {
    return Boolean(this.selectedId);
  }

  get scoreRows() {
    return (this.rateSkills || []).map((s) => {
      const nota = this.clampNota(s.nota) ?? 1;
      return {
        ...s,
        nota,
        labelId: `nota-${s.id}`,
        downDisabled: this.isBusy || nota <= 1,
        upDisabled: this.isBusy || nota >= 5,
        downLabel: `Diminuir nota de ${s.name}`,
        upLabel: `Aumentar nota de ${s.name}`
      };
    });
  }

  get canPrev() {
    return this.pageNumber > 1 && !this.isBusy;
  }

  get canNext() {
    return this.hasMore && !this.isBusy;
  }

  get prevDisabled() {
    return !this.canPrev;
  }

  get nextDisabled() {
    return !this.canNext;
  }

  get pageLabel() {
    if (!this.totalCount) {
      return "Nenhum jogador";
    }
    const from = (this.pageNumber - 1) * PAGE_SIZE + 1;
    const to = Math.min(this.pageNumber * PAGE_SIZE, this.totalCount);
    return `${from}–${to} de ${this.totalCount}`;
  }

  get filterAllClass() {
    return this.filterClass("ALL");
  }
  get filterPendingClass() {
    return this.filterClass("PENDING");
  }
  get filterRatedClass() {
    return this.filterClass("RATED");
  }

  get players() {
    return this.playersRaw.map((p) => {
      const displayName = this.displayNameFrom(p);
      const initials = this.initialsFrom(displayName);
      return {
        ...p,
        displayName,
        mediaText: p.hasScores
          ? `Média ${p.mediaGeralLabel} / 5`
          : "Sem notas ainda",
        statusText: p.jaAvaliei ? "Avaliado" : "Pendente",
        statusClass: p.jaAvaliei
          ? "ratings__badge ratings__badge--done"
          : "ratings__badge ratings__badge--pending",
        partidaText: p.ultimaPartidaLabel || "Sem partida em comum",
        hasFoto: Boolean(p.fotoUrl),
        initials,
        buttonClass:
          p.id === this.selectedId
            ? "ratings__card ratings__card--active"
            : "ratings__card"
      };
    });
  }

  filterClass(value) {
    return this.filterStatus === value
      ? "ratings__chip ratings__chip--active"
      : "ratings__chip";
  }

  async bootstrap() {
    this.isLoading = true;
    this.loadError = "";
    try {
      const home = await getHomePayload();
      this.skills = home?.skills || [];
      await this.loadPage(1);
    } catch (e) {
      this.loadError = this.resolveError(e);
      this.playersRaw = [];
    } finally {
      this.isLoading = false;
    }
  }

  async loadPage(page) {
    const result = await listPlayersPaged({
      searchTerm: this.searchTerm,
      filterStatus: this.filterStatus,
      pageNumber: page,
      pageSize: PAGE_SIZE
    });
    this.playersRaw = result?.records || [];
    this.totalCount = result?.totalCount || 0;
    this.pageNumber = result?.pageNumber || page;
    this.hasMore = Boolean(result?.hasMore);
    this.pendingCount = result?.pendingCount || 0;
  }

  async silentRefresh() {
    if (this.isBusy || this.isLoading || this.showForm) {
      return;
    }
    try {
      await this.loadPage(this.pageNumber);
    } catch (e) {
      // Mantém estado.
    }
  }

  handleSearch(event) {
    this.searchTerm = event.target.value || "";
    if (this._searchTimer) {
      clearTimeout(this._searchTimer);
    }
    // Sem isBusy: desabilitar o input tira o foco a cada tecla.
    this._searchTimer = setTimeout(() => {
      this.reloadQuiet();
    }, 300);
  }

  handleFilter(event) {
    const next = event.currentTarget.dataset.filter;
    if (!next || next === this.filterStatus) {
      return;
    }
    this.filterStatus = next;
    this.reloadFromStart();
  }

  async reloadQuiet() {
    this.clearMessages();
    try {
      await this.loadPage(1);
    } catch (e) {
      this.actionError = this.resolveError(e);
    }
  }

  async reloadFromStart() {
    this.clearMessages();
    this.selectedId = null;
    this.isBusy = true;
    try {
      await this.loadPage(1);
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  async handlePrev() {
    if (!this.canPrev) {
      return;
    }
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
    if (!this.canNext) {
      return;
    }
    this.isBusy = true;
    try {
      await this.loadPage(this.pageNumber + 1);
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  handleSelect(event) {
    const id = event.currentTarget.dataset.id;
    const player = this.playersRaw.find((p) => p.id === id);
    if (!player || this.isBusy) {
      return;
    }
    this.selectedId = id;
    this.selectedDisplayName = this.displayNameFrom(player);
    this.clearMessages();
    const prev = player.minhasNotas || {};
    this.rateSkills = (this.skills || []).map((s) => {
      const key = String(s.id);
      const nota = prev[key] != null ? Number(prev[key]) : 3;
      return { id: s.id, name: s.name, nota: this.clampNota(nota) ?? 3 };
    });
  }

  handleCancel() {
    this.selectedId = null;
    this.selectedDisplayName = "";
    this.rateSkills = [];
    this.clearMessages();
  }

  renderedCallback() {
    const input = this.template.activeElement;
    if (!input || input.dataset?.role !== "nota") {
      return;
    }
    this.placeCaretAtEnd(input);
  }

  handleNotaFocus(event) {
    this.placeCaretAtEnd(event.target);
  }

  handleNota(event) {
    const input = event.target;
    const id = input.dataset.id;
    const digits = String(input.value || "").replace(/\D/g, "");
    const nota = digits ? Number(digits.slice(-1)) : null;
    const next = this.clampNota(nota);
    input.value = next == null ? "" : String(next);
    this.placeCaretAtEnd(input);
    this.rateSkills = this.rateSkills.map((s) => {
      if (s.id !== id) {
        return s;
      }
      return { ...s, nota: next ?? s.nota };
    });
  }

  handleStep(event) {
    const id = event.currentTarget.dataset.id;
    const dir = event.currentTarget.dataset.dir;
    this.rateSkills = this.rateSkills.map((s) => {
      if (s.id !== id) {
        return s;
      }
      const current = Number(s.nota) || 1;
      const next = dir === "up" ? current + 1 : current - 1;
      return { ...s, nota: this.clampNota(next) ?? current };
    });
  }

  clampNota(nota) {
    const value = Number(nota);
    if (!Number.isFinite(value)) {
      return null;
    }
    return Math.min(5, Math.max(1, Math.trunc(value)));
  }

  placeCaretAtEnd(input) {
    if (!input || typeof input.setSelectionRange !== "function") {
      return;
    }
    const len = String(input.value ?? "").length;
    input.setSelectionRange(len, len);
  }

  async handleSave(event) {
    event.preventDefault();
    if (!this.selectedId || this.isBusy) {
      return;
    }
    this.isBusy = true;
    this.clearMessages();
    try {
      await savePeerRating({
        avaliadoId: this.selectedId,
        scores: this.rateSkills.map((s) => ({
          habilidadeId: s.id,
          nota: s.nota
        }))
      });
      this.actionSuccess = `Avaliação de ${this.selectedDisplayName} salva.`;
      this.selectedId = null;
      this.selectedDisplayName = "";
      this.rateSkills = [];
      await this.loadPage(this.pageNumber);
    } catch (e) {
      this.actionError = this.resolveError(e);
    } finally {
      this.isBusy = false;
    }
  }

  displayNameFrom(player) {
    const full = (player?.nomeCompleto || "").trim();
    if (full) {
      return full;
    }
    const nick = (player?.apelido || "").trim();
    return nick || "Jogador";
  }

  initialsFrom(name) {
    const source = (name || "JD").trim();
    const parts = source.split(/\s+/).filter(Boolean);
    if (parts.length === 1) {
      return parts[0].slice(0, 2).toUpperCase();
    }
    return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase();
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
