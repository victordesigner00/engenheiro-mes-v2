---
name: mes-planejamento
description: Planejamento ágil enxuto do Método de Engenharia de Software (MES) adaptado para projetos com agentes de IA. Use em projetos novos, funcionalidades médias/grandes ou quando o usuário pedir backlog, MVP, épicos, histórias de usuário, sprints, Kanban, fluxo Git ou critérios de pronto (DoD). Não use em ajustes pequenos de 1 arquivo ou erros rápidos.
---

# Planejamento Enxuto — MES (`mes-planejamento`)

Adaptação prática de **Scrum, Kanban e Git Flow** para um contratante que não programa + nosso time de agentes (**sem burocracia de empresa gigante**).

> **Regra de comunicação (Módulo 10):** ao conversar com o contratante, traduza termos em inglês para português simples (ex.: *lista de tarefas*, *rodada de trabalho*, *primeira versão mínima*, *correção urgente*, *critério de pronto*).

## Quando usar (e quando NÃO usar)
- **Use** em projetos novos, funcionalidades médias/grandes, organização de várias entregas ou quando o contratante pedir planejamento em etapas.
- **NÃO use** em 1 ajuste simples, troca de texto ou correção rápida — siga direto no `mes-execucao` sem criar *Epic*, *Sprint* nem *Backlog* formal.

## 1. Classificação clara de cada pedido
Rotule sempre o tipo da demanda:
- **Nova função (`Feature`)** — capacidade nova para o usuário.
- **Erro (`Bug`)** — algo que deveria funcionar e quebrou.
- **Correção urgente (`Hotfix`)** — erro grave em uso real que exige ação imediata.
- **Reorganização interna (`Refactoring`)** — melhorar estrutura (ex.: quebrar monólito) sem mudar comportamento.
- **Dívida técnica (`Technical Debt`)** — escolha provisória registrada para revisão futura.

## 2. Comece pelo MVP (primeira versão mínima) e ataque à premissa
Em todo projeto novo, proponha primeiro a **menor versão que já funciona e entrega valor real** para validar a ideia com usuários. Extras ficam em *Depois* no backlog.
- Antes de fechar o MVP, liste **suposições principais** e faça um **ataque rápido à premissa**: *"qual erro estratégico ou suposição errada faria este MVP falhar na vida real?"* (para o contratante ajustar antes de gastar tempo construindo).
- **Ambição com freio ("10x só na ideia, nunca no código pronto"):** na fase de **ideia/MVP**, provoque alternativas mais simples e de muito maior impacto (*"que solução resolveria 10x melhor este problema?"*). **Proibido** pedir "reescreva 10x melhor" em ajustes pequenos ou código já funcionando (evita complexidade e quebra à toa).

## 3. Hierarquia enxuta (só quando o tamanho justificar)
```text
Product Goal (objetivo maior do produto)
└── Epic (grande área, ex.: Gerenciamento de produtos)
    └── Feature (funcionalidade, ex.: Cadastro de produtos)
        └── User Story ("Como [quem], quero [o quê], para [por quê]")
            └── Tasks / Subtasks (já marcando: OpenCode ou Gemini)
```
*(Essa hierarquia é um guia prático, não uma obrigação rígida em tarefas simples.)*

## 4. Lista do Produto (`Product Backlog`) — formato simples
Organize em 4 blocos (e salve em `docs/planejamento/backlog.md` dentro do projeto **somente** quando for médio/grande):
- **Agora** (próxima rodada)
- **Depois** (prioridade seguinte)
- **Ideias** (ainda não aprovadas)
- **Dívida técnica** (melhorias futuras conhecidas)

## 5. Rodada curta de trabalho (*Sprint* adaptada para IA)
1. **Planejamento (*Planning*):** definir o objetivo da rodada (*Sprint Goal*) e escolher as tarefas em `Agora` já fatiadas (**OpenCode** para partes seguras + leituras; **Gemini** para áreas críticas).
2. **Execução + status curto (equivalente à *Daily*):** apenas quando a rodada tiver várias tarefas, mostrar um resumo objetivo: **Feito / Fazendo / Travado**.
3. **Revisão (*Review*):** demonstrar em linguagem simples o que ficou pronto e funcionando.
4. **Retrospectiva curta (*Retrospective* — Módulo 13.9):** o que gerou retrabalho, qual foi a causa, quanto foi economizado (`OpenCode vs. Gemini`), qual erro real deve virar **checagem automática `SIM/NÃO`** (no `pre-validar.ps1` ou `testar-trava.ps1`) e o que fica só no balde **irreversível** com aprovação humana.

## 6. Fluxo seguro de código (Kanban + Git Flow enxuto)
- Cada mudança trabalha em **linha/cópia isolada** (*branch* / `worktree` — já padrão no OpenCode).
- Mensagens de *commit* devem ser **obrigatoriamente em português brasileiro (pt-BR)**, seguindo o padrão Conventional Commits (ex.: `feat(produtos): criar rota de cadastro`, `fix(checkout): corrigir validação de cupom`).
- **Revisão (*Code Review* / estilo *Pull Request*):** conferência independente pelo `validador-mes`.
- **Integração (*Merge*):** somente após testes reais passando + aprovação do fiscal.
- **Publicação (*Deploy* / *Release*):** somente com autorização explícita do contratante.
- Se houver automação de testes/entrega (*CI/CD*), manter ela sempre ativa antes de publicar.

## 7. Critério de Pronto (*Definition of Done — DoD*)
Uma tarefa só sai de *Fazendo* para *Concluída* quando:
- [ ] Comportamento e testes foram definidos antes do código;
- [ ] Código respeita modularidade (anti-monólito) e mantém regras de negócio/permissões na API/servidor;
- [ ] Testes reais passaram (ou motivo exato do que não rodou foi informado);
- [ ] **`validador-mes`** aprovou (ou `revisão independente pendente` ficou declarado);
- [ ] Resumo simples foi entregue ao contratante (com a linha `OpenCode vs. Gemini`).
