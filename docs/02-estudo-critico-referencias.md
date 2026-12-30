# Estudo Crítico das Referências Base

**Princípio:** nenhuma obra é copiada cegamente. Cada referência é avaliada pelos pontos fortes, limites e adequação ao tamanho real dos projetos.

## 1. As 5 obras centrais definidas para formação

| Obra / Autores | O que aproveitar no MES | Onde aplicar senso crítico |
| :--- | :--- | :--- |
| **Clean Code** — Robert C. Martin | Clareza, nomes fiéis ao propósito, coesão e cuidado com manutenção | Regras rígidas de dividir tudo em funções minúsculas podem dificultar a leitura |
| **A Philosophy of Software Design** — John Ousterhout | Redução de complexidade escondendo detalhes complicados atrás de partes simples de usar | Bom contrapeso ao excesso de divisões, mas não aprofunda bancos de dados, segurança ou operação |
| **Designing Data-Intensive Applications** — Martin Kleppmann | Base sólida sobre armazenamento, consistência, transações, índices e falhas parciais | Pode gerar excesso de estrutura em projetos pequenos; aplicar conforme o risco real |
| **Software Engineering at Google** — Titus Winters, Tom Manshreck e Hyrum Wright | Visão de manter software vivo por anos: testes confiáveis, revisões e custo de mudança | Reflete uma empresa gigante; adaptar apenas o que traz ganho real em projetos menores |
| **The Pragmatic Programmer** — Andrew Hunt e David Thomas | Bons hábitos: evitar duplicação real de regras, automatizar o repetitivo e pensar nas consequências (ganhos e perdas) | Usar como dicas contextuais, não como leis sem exceção |

## 2. Normas e guias internacionais (com explicação simples)

- **SWEBOK V4.0** *(Guia internacional das áreas de conhecimento da engenharia de software, publicado pela sociedade profissional IEEE Computer Society; out/2024, manutenção V4.0a)* — mapa completo dos 18 temas da profissão. Referência: `https://www.computer.org/education/bodies-of-knowledge/software-engineering`
- **ISO/IEC 25010:2023** *(Norma internacional de qualidade de produto de software)* — lista 9 características de qualidade (incluindo segurança operacional contra danos físicos, facilidade de uso e flexibilidade). Referência: `https://www.iso.org/standard/78176.html`
- **ISO/IEC/IEEE 42010:2022** *(Norma internacional para descrever arquiteturas de sistemas)* — organiza a documentação pensando nos interesses de cada grupo envolvido. Referência: `https://www.iso.org/standard/74393.html`
- **OWASP ASVS v5.0.0** *(Padrão aberto de verificação de segurança de aplicações, mai/2025)* — lista prática de controles de segurança em 3 níveis de rigor. Referência: `https://owasp.org/www-project-application-security-verification-standard/`
- **NIST SP 800-218 (SSDF v1.1; revisão v1.2 em rascunho dez/2025)** *(Guia do instituto americano de padrões para desenvolvimento seguro)* — práticas de segurança ao longo de todo o ciclo de vida. Referência: `https://csrc.nist.gov/projects/ssdf`

## 3. Próxima etapa de estudo (após a 1ª rodada de avaliação)
1. Confrontar *Clean Code* vs. *A Philosophy of Software Design* para redigir os primeiros princípios positivos do **Módulo 11 (Identidade de Código)** usando o critério de admissão em `skills/mes-metodo/SKILL.md`.
2. Extrair critérios verificáveis de segurança do guia OWASP ASVS / NIST SSDF para o checklist de revisão.
