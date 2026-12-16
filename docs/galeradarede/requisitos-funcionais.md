# Requisitos funcionais

## RF-AUTH

- Login e registro via Experience Cloud nativo.
- Usuário autenticado associado a um `Jogador__c`.

## RF-PERFIL (Fase 1+)

- Apelido, nome, lado preferido, vínculo User/Contact.
- Foto (File/ContentDocument) a partir da Fase 2.

## RF-SKILLS

- Catálogo configurável de habilidades (`Habilidade__c`).
- Inicial: Saque, Recepção, Levantamento, Ataque, Bloqueio, Defesa.

## RF-GRUPOS (Fase 3)

- Criar grupo; criador vira organizador.
- Entrar por código de convite.
- Listar membros; organizador promove/rebaixa e renova código.
- Sair do grupo (exceto último organizador).

## RF-MATCH (Fase 4)

- Organizador cria/abre/encerra partida no grupo.
- Membros inscrevem-se; organizador marca presença.

## RF-AVAL (Fase 5)

- Após encerrar: presentes avaliam colegas (1–5 por habilidade), sem autoavaliação.

## RF-DRAW (Fase 6)

- Organizador sorteia 2 times por snake draft com base na média de notas.
