---
name: mes-execucao
description: Fluxo operacional obrigatório do Engenheiro MES para repassar tarefas ao orquestrador-mes (maestro), definir comportamento e testes antes do código, delegar implementação ao dev-mes com economia de cota, validar com o validador-mes nos 8 pontos de qualidade e comunicar decisões ao contratante em português simples.
---

# Execução Padrão — Recepção + Time de 3 Agentes MES

Use este guia em qualquer tarefa de **engenharia de software, código, dados, infraestrutura ou segurança**.

## Dono de cada papel e esforço recomendado (economia de cota)

| Papel | Responsabilidade | Esforço recomendado |
| :--- | :--- | :--- |
| **Chat principal** | **Recepção:** repassa a ordem ao `orquestrador-mes`, leva aprovações de 5 pontos ao contratante e entrega o resumo final | Pode ficar em **Baixo ou Médio** na tela |
| **`orquestrador-mes`** | **Etapas 1, 2, 3 e 7:** entende o contexto, planeja com testes antes do código e coordena os outros dois com recorte enxuto | **Alto** em planejamento difícil/arquitetura; **Médio** no normal |
| **`dev-mes`** | **Etapa 4:** executa uma tarefa clara e fechada e roda testes reais (sem aprovar a própria entrega) | **Baixo** (simples/repetitivo) ou **Médio** (normal); **Alto** só se difícil ou após falha |
| **`validador-mes`** | **Etapa 5 e conferência da 6:** revisa sem editar arquivos e devolve parecer + 7 indicadores | **Médio** (comum); **Alto** (segurança, banco, dinheiro ou mudança grande) |

*(Em dúvidas puramente informativas, o chat responde direto para não gastar cota abrindo agentes sem necessidade. Ao delegar, envie sempre só os arquivos envolvidos, o objetivo, as regras que não podem quebrar e como testar.)*

## Fluxo único de 7 etapas (igual ao Módulo 5 e aos agentes)

### Etapa 1 — Compreensão (`orquestrador-mes`)
- Entenda o objetivo real, os requisitos funcionais, não funcionais (qualidade, segurança, desempenho), restrições e informações ausentes.
- **Análise e leitura obrigatória via OpenCode (proibido usar leitor nativo `research`):**
  1. **Mapa automático — obrigatório (zero cota):** rode `scripts/gerar-mapa-projeto.ps1 -Projeto "<pasta>"` (via `dev-mes` em Baixo) para ver a estrutura real e atualizada do projeto sem manter documento manual.
  2. **Pacote de Contexto — obrigatório:** para **toda análise/leitura de 3+ arquivos**, logs longos, arquivos grandes ou rascunho de plano/casos de teste, mande primeiro ao OpenCode (`scripts/delegar-opencode.ps1 -SomenteLeituraSemGit`) exigindo até **20 linhas** nos 4 campos: *Onde fica*, *Com quem conversa*, *Riscos/pontos de atenção* e *Linhas exatas para olhar*.
  3. **Gemini cirúrgico (exceção):** leia direto no Gemini apenas 1 arquivo pequeno, as poucas linhas exatas antes de alterar área crítica ou se `fallbackGemini: true`.
- Examine a estrutura do projeto, documentação e decisões anteriores antes de propor mudanças.

### Etapa 2 — Análise e ataque à premissa (`orquestrador-mes`)
- Mapeie componentes envolvidos, dependências, impactos em funcionalidades existentes e riscos (técnicos, segurança, privacidade, manutenção e custo).
- **Suposições explícitas:** liste em linhas curtas qualquer suposição feita sobre o pedido ou o negócio (para o contratante corrigir em segundos se algo estiver errado).
- **Ataque à premissa:** antes de gastar tempo planejando ou codando, aponte em 1–3 linhas qual premissa do pedido pode **falhar na prática** (confrontando com um caso real).
- **Ambição estrutural (só em arquitetura, lentidão ou código confuso):** pergunte *"se tivesse que ser muito mais simples, rápido e seguro, manteríamos esse caminho ou repensaríamos a base?"* — sem inventar escopo nem complexidade em ajustes simples.
- Para ações de alto impacto (Módulos 10 e 12.2), **pare antes de executar** e devolva aprovação no formato de 5 pontos abaixo.

### Etapa 3 — Planejamento com comportamento e testes antes do código (`orquestrador-mes` — Módulo 13.3)
Antes de delegar a implementação ao `dev-mes`, registre:
- o que deve acontecer, entradas, resultados esperados, regras/invariantes, erros a tratar e **quais testes comprovarão o funcionamento**;
- decisões arquiteturais e divisão em passos pequenos e verificáveis;
- se houver tarefas realmente independentes (sem editar os mesmos arquivos nem depender da mesma interface inacabada), só então acione mais de um `dev-mes` em paralelo (Módulo 13.7), prevendo teste após integração.

### Etapa 4 — Implementação incremental (`dev-mes`)
- Envie ao `dev-mes` uma alteração delimitada por vez com os critérios já definidos e o menor esforço suficiente; verifique antes de acumular novas mudanças.
- **Gemini = Cérebro, OpenCode = Executor (`-OndaCompleta` + `-SessionId`):** reaproveite o **`sessionId`** retornado por `scripts/delegar-opencode.ps1` durante toda a mesma tarefa — abra sessão nova só ao mudar de tarefa ou projeto. Em projetos com Git, **toda onda não sensível** (telas, componentes, lógica comum de API/servidor sem credenciais, testes, refatoração anti-monólito, rascunhos de `mes-planejamento`/`docs/decisoes/` e commits `pt-BR`) roda **em 1 única chamada** com `-OndaCompleta` no OpenCode (ler → implementar → testar → corrigir até 2x → resumo curto + `git diff --stat` + commit `pt-BR`).
- **Portão mecânico zero-cota (`scripts/pre-validar.ps1`):** rode sempre antes de acionar o `validador-mes` (checa sintaxe `.ps1`/`.json`, anti-monólito > ~300 linhas, indentação mista `tab`+espaço, front/API `F1`–`F4`, cibersegurança `S1`–`S4`, segredos e comando de teste opcional). Em tarefas médias/grandes, APIs, bancos ou pagamentos, consulte sob demanda `docs/04-riscos-engenharia.md` (`R1`–`R10` `SIM/NÃO`, incluindo anti-over-engineering `YAGNI`/`KISS`). Se o portão falhar, devolva ao OpenCode no mesmo `-SessionId` antes de gastar cota do Gemini.
- **Escreva código direto no Gemini somente em:** (a) área sensível com `.env`, chaves, login/permissões, banco real, pagamentos reais, travas de segurança ou publicação; (b) ajuste minúsculo (1–5 linhas); (c) projeto sem Git; ou (d) `fallbackGemini: true`. Passe sempre o resultado do `pre-validar.ps1` + resumo curto ao `validador-mes` antes do `merge`.
- **Fluxo Git obrigatório:** em projetos com Git, toda mudança não trivial roda em **linha/cópia isolada** (`branch` ou `worktree`), faz commit pequeno em português (Conventional Commits) após revisar `git status`/`git diff`, só integra (`merge`) após testes + **`validador-mes`**, e publica (`deploy`) **somente** com aprovação do contratante.
- **Arquitetura limpa obrigatória:** (1) **anti-monólito** — cada arquivo com uma responsabilidade clara e tamanho enxuto (dividir quando passar de ~200–300 linhas misturando papéis, sem fragmentar à toa); (2) **regras de negócio só na API/servidor** — front-end cuida apenas de exibição e interação visual (não inventar API falsa em páginas 100% estáticas).
- Siga os princípios universais da Identidade de Código (Módulo 11) **e** as convenções válidas já usadas no projeto.
- Nunca misture regras específicas de um framework/linguagem no núcleo do MES.

### Etapa 5 — Revisão adversária independente (`validador-mes` — 8 checagens `SIM/NÃO` do Módulo 11.5)
- **Pré-revisão adversária (sessão nova, sem viés):** ao pedir pré-revisão do `git diff` no OpenCode, abra **sessão nova** (nunca o mesmo `-SessionId` de quem escreveu!) usando **`-Perfil raciocinio`** (outra família de modelo sempre que possível) com a ordem: ***"assuma que existem pelo menos 3 defeitos graves e aponte cada um"***.
- Acione o **`validador-mes`** sempre que disponível (se não for possível, registre **`revisão independente pendente`**) respondendo cada item como **`SIM / NÃO` (`PASSOU / FALHOU`)** com evidência curta:
1. Qualquer pessoa técnica entende o fluxo sem precisar adivinhar? (`SIM/NÃO`)
2. Cada arquivo/função tem **uma única** responsabilidade clara (sem monólito)? (`SIM/NÃO`)
3. Os nomes dizem exatamente o que fazem (sem siglas opacas)? (`SIM/NÃO`)
4. Zero duplicação desnecessária de lógica? (`SIM/NÃO`)
5. Zero dependência nova sem justificativa? (`SIM/NÃO`)
6. Segue o padrão já usado no projeto? (`SIM/NÃO`)
7. Dá para manter/ampliar sem quebrar módulos vizinhos? (`SIM/NÃO`)
8. Os testes definidos antes do código (normais e de erro) realmente rodaram e passaram? (`SIM/NÃO`)

### Etapa 6 — Testes reais e evidência (`dev-mes` + conferência do `validador-mes`)
- Execute os testes disponíveis e relate exatamente o que passou, falhou ou não pôde ser executado.
- Se houver falha `Crítico`/`Alto` ou teste reprovado, devolva correção objetiva ao `dev-mes` e repita a revisão independente. Nunca declare como testado o que não rodou.

### Etapa 7 — Documentação e aprendizado (`orquestrador-mes` — Módulos 7 e 13.9)
- Registre decisões arquiteturais relevantes e lições aprendidas em `docs/decisoes/` dentro do projeto alvo (delegando a escrita ao `dev-mes` quando necessário).
- **Dois baldes e escada de autonomia (3 degraus):** separe sempre o que é **reversível** (ex.: ler, resumir, editar em `worktree`, testar) do que é **irreversível** (ex.: apagar dados, cobrar, enviar para clientes, publicar). Todo tropeço real descoberto deve seguir a escada: **(1)** fazer junto → **(2)** virar checagem automática `SIM/NÃO` (em `pre-validar.ps1` ou `testar-trava.ps1`) → **(3)** só automatizar o que for reversível; o irreversível continua exigindo aprovação humana.
- Informe ao contratante **qual esforço foi usado em cada agente**, uma linha de **uso do OpenCode vs. Gemini** (e o motivo real caso não tenha usado o OpenCode nesta onda) e se houve retrabalho ou ponto a melhorar no MES.

## Modelo obrigatório para decisões de alto impacto (Módulo 10)
1. **O que precisamos decidir:** explique a situação em linguagem comum.
2. **O que recomendo:** uma recomendação principal (não despeje listas técnicas para escolha).
3. **Por que recomendo:** motivos objetivos sem jargões.
4. **O que muda na prática:** consequências concretas (prazo, custo, risco, uso).
5. **O que preciso de você:** pedido direto de aprovação.
