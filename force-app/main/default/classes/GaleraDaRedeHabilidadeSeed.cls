/**
 * Garante o catálogo inicial de habilidades (idempotente por Codigo__c).
 */
public without sharing class GaleraDaRedeHabilidadeSeed {
  private class SkillDef {
    String codigo;
    String nome;
    Integer ordem;
    String descricao;

    SkillDef(String codigo, String nome, Integer ordem, String descricao) {
      this.codigo = codigo;
      this.nome = nome;
      this.ordem = ordem;
      this.descricao = descricao;
    }
  }

  public static List<Habilidade__c> ensureDefaultSkills() {
    List<SkillDef> defs = new List<SkillDef>{
      new SkillDef('SAQUE', 'Saque', 1, 'Qualidade e variedade do saque.'),
      new SkillDef(
        'RECEPCAO',
        'Recepção',
        2,
        'Controle e qualidade na recepção.'
      ),
      new SkillDef(
        'LEVANTAMENTO',
        'Levantamento',
        3,
        'Precisão e visão no levantamento.'
      ),
      new SkillDef('ATAQUE', 'Ataque', 4, 'Potência e eficiência no ataque.'),
      new SkillDef('BLOQUEIO', 'Bloqueio', 5, 'Timing e cobertura no bloqueio.'),
      new SkillDef('DEFESA', 'Defesa', 6, 'Cobertura e defesa de quadra.')
    };

    Set<String> codigos = new Set<String>();
    for (SkillDef def : defs) {
      codigos.add(def.codigo);
    }

    Map<String, Habilidade__c> existentes = new Map<String, Habilidade__c>();
    for (Habilidade__c h : [
      SELECT Id, Name, Codigo__c, Ordem__c, Ativo__c, Descricao__c
      FROM Habilidade__c
      WHERE Codigo__c IN :codigos
    ]) {
      existentes.put(h.Codigo__c.toUpperCase(), h);
    }

    List<Habilidade__c> paraInserir = new List<Habilidade__c>();
    for (SkillDef def : defs) {
      if (existentes.containsKey(def.codigo)) {
        continue;
      }
      paraInserir.add(
        new Habilidade__c(
          Name = def.nome,
          Codigo__c = def.codigo,
          Ordem__c = def.ordem,
          Ativo__c = true,
          Descricao__c = def.descricao
        )
      );
    }

    if (!paraInserir.isEmpty()) {
      insert paraInserir;
    }

    return [
      SELECT Id, Name, Codigo__c, Ordem__c, Ativo__c, Descricao__c
      FROM Habilidade__c
      WHERE Codigo__c IN :codigos
      ORDER BY Ordem__c ASC NULLS LAST, Name ASC
    ];
  }
}