---
name: mes-metodo
description: Referência central do Método de Engenharia de Software (MES): as 6 dimensões, os 13 módulos, o gate de admissão de princípios, os níveis de evidência e a separação entre núcleo e especializações.
---

# Núcleo do Método de Engenharia de Software (MES)

Documentos detalhados em `../../docs/`:
- `../../docs/00-mapa-13-modulos.md` — As 6 dimensões, os 13 módulos e submódulos.
- `../../docs/01-sistema-de-avaliacao.md` — Histórico de avaliações e indicadores.
- `../../docs/02-estudo-critico-referencias.md` — Análise crítica dos 5 livros e normas com links oficiais.
- `../../docs/03-travas-de-seguranca.md` — O que está travado tecnicamente vs. regras comportamentais.
- `../../docs/especializacoes/README.md` — Separação entre núcleo universal e regras por tecnologia.

## 6 Dimensões do MES
1. **Raciocínio** — como o agente analisa e decide.
2. **Engenharia** — como projeta sistemas.
3. **Identidade de código** — como escreve e organiza código.
4. **Qualidade** — como testa e revisa o resultado.
5. **Segurança** — o que pode executar e quais travas protegem o ambiente.
6. **Agentes de IA** — como distribui, executa e valida trabalho com agentes especializados.

*Transversal:* **Relação com o Contratante e Comunicação (Módulo 10)** atravessa todas as dimensões.

## Níveis de evidência (usados na admissão de princípios)
- **Nível A (Forte):** norma internacional consolidada, demonstração formal ou evidência empírica replicada.
- **Nível B (Intermediário):** prática consolidada na engenharia com casos reais documentados e trade-offs claros.
- **Nível C (Heurística):** dica dependente de contexto — entra apenas como *recomendação*, nunca como regra obrigatória.

## Anatomia obrigatória de cada princípio
- Identificação (`ID`, versão, status: `Proposto` / `Em Revisão` / `Experimental` / `Consolidado` / `Depreciado`, nível `A`/`B`/`C`)
- Definição
- Justificativa técnica fundamentada
- Quando aplicar
- Quando **NÃO** aplicar (fronteira negativa obrigatória)
- Exemplos práticos (correto vs. excesso)
- Critérios de validação verificáveis
- Fontes e conflitos conhecidos com outros princípios

## Critério de admissão (7 verificações)
1. Vale independentemente de linguagem/framework? (Se não, vai para `especializacoes/`.)
2. Resolve uma falha ou risco real?
3. Possui contraexemplo claro ("quando não aplicar")?
4. Dois revisores chegam à mesma conclusão sobre conformidade?
5. Conflita com outro princípio existente (com critério de desempate explícito)?
6. O custo de adoção é menor que o risco mitigado?
7. Tem justificativa em fonte primária ou evidência reproduzível (não apenas novidade ou moda)?

## Regra de evolução (Módulo 7 — Aprendizado e Evolução)
Não altere princípios consolidados sem registrar (em `docs/decisoes/` ou histórico do MES): (1) limitação atual, (2) alternativas comparadas, (3) vantagens/desvantagens, (4) impactos, (5) justificativa técnica e (6) nova rodada de validação pela skill `mes-avaliacao`. **Toda nova regra importante incorporada ao plugin deve vir acompanhada de pelo menos 1 cenário em `docs/avaliacao/`.**
