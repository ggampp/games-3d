export class CampaignUi {
  constructor(hud, progress, levels) {
    this.hud = hud; this.progress = progress; this.levels = levels;
    this.map = document.getElementById('campaign-map-modal');
    this.briefing = document.getElementById('level-briefing-modal');
    this.grid = document.getElementById('campaign-grid');
  }
  bind(actions) {
    this.actions = actions;
    for (const tab of this.map.querySelectorAll('[data-filter]')) {
      tab.onclick = () => this.filter(tab.dataset.filter);
    }
    document.getElementById('continue-campaign-btn').addEventListener('click', () => actions.chooseLevel(this.progress.continueLevelId()));
    document.getElementById('briefing-start-btn').addEventListener('click', actions.start);
    document.getElementById('briefing-map-btn').addEventListener('click', actions.openMap);
    document.getElementById('map-menu-btn').addEventListener('click', actions.menu);
    document.getElementById('level-next-btn').addEventListener('click', actions.next);
    document.getElementById('level-infinite-btn').addEventListener('click', actions.infinite);
    this.refreshMenu();
  }
  status() {
    for (const element of document.querySelectorAll('.campaign-save-status')) element.textContent = this.progress.warning;
  }
  refreshMenu() {
    document.getElementById('continue-campaign-btn').textContent = `JOGAR · FASE ${Number(this.progress.continueLevelId().slice(-2))}`;
    this.status();
  }
  hide() { this.map.hidden = true; this.briefing.hidden = true; this.hud.dialogs.sync(); }
  filter(section) {
    for (const tab of this.map.querySelectorAll('[data-filter]')) {
      tab.setAttribute('aria-pressed', String(section === tab.dataset.filter));
    }
    for (const button of this.grid.children) {
      button.hidden = section !== 'all' && section !== button.dataset.section;
    }
    document.getElementById('atlas-summary').textContent = section === 'extra'
      ? 'Pistas livres para treinar. Os recordes ficam salvos à parte da campanha.'
      : 'Complete cada fase para abrir a próxima. As três pistas especiais já estão liberadas.';
    this.section = section;
  }
  showMap() {
    this.hide(); this.hud.hideGameOver(); this.hud.showLevelResult(false);
    this.grid.replaceChildren();
    const saved = this.progress.snapshot();
    for (const level of this.levels) {
      const { id, number, name, lengthM } = level;
      const button = document.createElement('button');
      button.type = 'button';
      button.dataset.levelId = id;
      button.dataset.section = number > 9 ? 'extra' : 'main';
      button.className = 'campaign-level';
      button.disabled = !this.progress.canPlay(id);
      if (saved.results[id]) button.classList.add('finished');
      if (this.progress.continueLevelId() === id) button.classList.add('current');
      const state = saved.results[id] ? '✓ ' + saved.results[id].bestScore + ' pts'
        : button.disabled ? 'Bloqueada' : number > 9 ? 'Especial' : 'Disponível';
      const photo = document.createElement('img');
      photo.src = 'assets/images/routes/' + id + '.jpg';
      photo.alt = '';
      button.append(photo);
      for (const [tag, text] of [['b', id.slice(-2)], ['small', state], ['strong', name],
        ['span', lengthM + ' m   /   ' + Math.round(level.maxSpeedMps * 3.6) + ' km/h']]) {
        const label = document.createElement(tag);
        label.textContent = text;
        button.append(label);
      }
      button.addEventListener('click', () => this.actions.chooseLevel(id));
      this.grid.append(button);
    }
    this.filter(this.section || 'all');
    this.renderGallery(saved);
    this.map.hidden = false; this.status(); this.hud.dialogs.sync();
  }
  /** Simple gallery: official trophy plus best time/score of each completed phase. */
  renderGallery(saved = this.progress.snapshot()) {
    const done = this.levels.filter(level => level.number <= 9 && saved.results[level.id]).length;
    document.getElementById('campaign-gallery-trophy').textContent = this.progress.hasTrophy()
      ? '🏆 Troféu da campanha conquistado.' : `Troféu da campanha: ${done}/9 fases vencidas.`;
    const list = document.getElementById('campaign-gallery-list'); list.replaceChildren();
    for (const level of this.levels) {
      const result = saved.results[level.id]; if (!result) continue;
      const item = document.createElement('li');
      item.textContent = `Fase ${level.number} · ${level.name}: ${result.bestTimeS === null ? 'tempo não registrado' : `${result.bestTimeS.toFixed(1)} s`} · ${result.bestScore} pts · ${result.completions}×`;
      list.append(item);
    }
  }
  showBriefing(level) {
    this.hide(); this.hud.hideGameOver(); this.hud.showLevelResult(false);
    document.getElementById('briefing-title').textContent = `FASE ${level.number} · ${level.name}`;
    document.getElementById('briefing-description').textContent = level.briefing;
    document.getElementById('briefing-objective').textContent = `${level.lengthM} metros até a chegada. ${level.objective} Nenhuma pontuação mínima.`;
    this.briefing.style.setProperty('--route-photo', `url("/assets/images/routes/${level.id}.jpg")`);
    this.briefing.hidden = false; this.status(); this.hud.dialogs.sync();
  }
  showResult(snapshot, { newTrophy = false } = {}) {
    this.hide();
    const next = this.levels[snapshot.levelNumber]?.id, final = snapshot.levelNumber === 9 && this.progress.hasTrophy();
    document.getElementById('level-next-btn').hidden = final || !this.progress.canPlay(next);
    document.getElementById('level-infinite-btn').hidden = !final;
    const trophy = document.getElementById('campaign-trophy');
    trophy.hidden = !final; trophy.classList.toggle('is-new', newTrophy);
    document.getElementById('campaign-trophy-text').textContent = newTrophy
      ? 'Troféu da campanha conquistado: as nove fases foram vencidas.' : 'Troféu da campanha já conquistado. Repetir a final não gera outro.';
    this.hud.showLevelResult(true, { ...snapshot, campaignComplete: final }); this.status(); this.refreshMenu();
  }
}
