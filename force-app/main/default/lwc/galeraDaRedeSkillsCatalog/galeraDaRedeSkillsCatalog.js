import { LightningElement, api } from 'lwc';

export default class GaleraDaRedeSkillsCatalog extends LightningElement {
  @api skills = [];

  get hasSkills() {
    return Array.isArray(this.skills) && this.skills.length > 0;
  }

  get items() {
    if (!this.hasSkills) {
      return [];
    }
    return this.skills.map((skill) => {
      const media = skill.hasScore ? Number(skill.media) : 0;
      const safe = Number.isFinite(media) ? Math.min(5, Math.max(0, media)) : 0;
      const pct = (safe / 5) * 100;
      return {
        ...skill,
        key: skill.id || skill.codigo,
        title: skill.name || skill.codigo,
        scoreLabel: skill.hasScore
          ? `${skill.mediaLabel} / 5`
          : 'Sem nota',
        progressValue: skill.hasScore ? safe : 0,
        barStyle: `width:${pct}%`
      };
    });
  }
}