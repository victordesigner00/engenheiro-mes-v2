# Engenheiro de Software MES (`v0.10.2`)

Este pacote transforma o fluxo de desenvolvimento em um **time com papéis separados**, feito para manter qualidade alta e **economizar cota de uso (tokens)**:

| Quem | Papel prático | Esforço recomendado |
| :--- | :--- | :--- |
| **Chat principal** | **Recepção** — recebe seu pedido, repassa ao maestro, traz aprovações de 5 pontos e entrega o resumo final | Pode ficar em **Baixo ou Médio** na tela |
| **`orquestrador-mes`** | **O maestro** — entende o projeto, planeja com testes antes do código e envia só o necessário aos outros dois (sem editar código direto) | **Alto** em planejamento difícil/arquitetura; **Médio** no normal |
| **`dev-mes`** | **O programador** — recebe tarefas fechadas, codifica seguindo o Módulo 11 e roda os testes reais (sem aprovar a própria entrega) | **Baixo** (bem simples) ou **Médio** (normal); **Alto** só se for difícil ou falhar |
| **`validador-mes`** | **O fiscal independente** — confere requisitos, 8 pontos de qualidade e segurança, entregando parecer e 7 indicadores | **Médio** no normal; **Alto** em segurança, banco, dinheiro ou mudança grande |

*(Observação: a cadeia `chat → orquestrador-mes → validador-mes (em esforço Baixo)` foi testada ao vivo no Antigravity.)*

**Requisito atual do verificador automático:** Windows com PowerShell (`hooks/trava-seguranca.ps1`). Em outros sistemas operacionais, as regras e os guias funcionam, mas a trava automática precisa ser adaptada.

## O que tem dentro desta pasta

- `rules/AGENTS.md` — Regra curta sempre ativa (faz o chat agir como recepção em tarefas de software; comunicação simples vale sempre).
- `agents/` — `orquestrador-mes.md`, `dev-mes.md` e `validador-mes.md`.
- `opencode/fila-modelos.json`, `scripts/opencode-seguranca.ps1` e `scripts/delegar-opencode.ps1` — Ponte padrão modularizada para o **OpenCode como executor** com **3 perfis (`-Perfil rapido | codigo | raciocinio`)**, **sessões contínuas (`-SessionId`)**, modo **`-OndaCompleta`**, **gatilho por silêncio (`45s`; teto `180s`/`300s`)** e **leitura sem `worktree`**: desliga `supabase`/`vercel`/`playwright`/`rea`, bloqueia `.env`, trava escrita/terminal no modo `-SomenteLeituraSemGit`, usa cópia isolada (`worktree`) para edições, faz pré-revisão de `git diff` e fila com **5 modelos gratuitos + 4 diretos da NVIDIA (`allowPaid: true`)** e retorno automático ao Gemini se todos falharem.
- `scripts/pre-validar.ps1` — **Portão mecânico zero-cota** (somente leitura): checa sintaxe `.ps1`/`.json`, anti-monólito (~300 linhas), indentação mista (`tab`+espaço), front vs. API (`F1`–`F4`), cibersegurança básica (`S1`–`S4`: XSS/eval, SQL concatenado, HTTP/TLS, CORS `*` + credenciais), segredos e comando de teste antes de acordar o `validador-mes`.
- `docs/04-riscos-engenharia.md` — **Catálogo sob demanda (`R1`–`R10`)** com ~140 riscos clássicos de engenharia + anti-over-engineering (`YAGNI`/`KISS`) e modelo de 5 passos (só carregado em tarefas médias/grandes/críticas).
- `scripts/gerar-mapa-projeto.ps1` — Gera na hora um mapa curto e atualizado das pastas/arquivos do projeto (ignora pastas pesadas e gasta zero cota do Gemini — sem precisar manter arquivo manual).
- `skills/mes-execucao/` — Fluxo único de 7 etapas com a política de economia de cota, anti-monólito e regra de negócio só na API/servidor.
- `skills/mes-planejamento/` — Planejamento ágil enxuto sob demanda (MVP, lista do produto/backlog, hierarquia Epic → Feature → User Story → Tasks fatiada entre OpenCode e Gemini, rodadas/sprints, fluxo Git e critério de pronto/DoD).
- `skills/mes-avaliacao/` — Avaliação executável com **18 cenários prontos** (`AV-01` a `AV-18`, nota mínima `30/36`) e rubrica isolada (`docs/avaliacao/`).
- `skills/mes-metodo/` — Núcleo do MES (6 dimensões, 13 módulos, critérios de admissão, níveis de evidência e regra de sempre atualizar a avaliação).
- `hooks.json`, `hooks/regras-trava.json` e `hooks/trava-seguranca.ps1` — Trava automática modularizada (terminal, arquivos sensíveis, Supabase/Firebase e `research` nativo).
- `tests/` — Testes automáticos da trava (`testar-trava.ps1` + `casos-trava.json`), do portão zero-cota (`testar-pre-validar.ps1`), do plugin OpenCode v2 (`testar-plugin-v2.js`) e verificador da cópia v1 (`verificar-sincronia.ps1`).
- `docs/` — Mapa oficial, avaliação, referências críticas com links, matriz real de segurança e guia de especializações.
- `package.json` e `index.js` — Wrapper npm para instalar como **plugin do OpenCode v2**.

## Instalação e atualização no OpenCode v2

### Via Git (recomendado)

```powershell
opencode plugin add https://github.com/victordesigner00/engenheiro-mes-v2.git
opencode plugin list
opencode reload
```

Se o plugin já estava instalado e o `opencode plugin add` reaproveitar um cache antigo do Git, force a busca do commit mais recente:

```powershell
opencode plugin update
opencode plugin list
opencode reload
```

O `opencode plugin list` mostra o ID (`engenheiro-mes`), a versão (commit curto do Git) e a origem. O cache do plugin fica em `%USERPROFILE%\.cache\opencode\npm\`.

### Via npm (após publicar no registro)

```powershell
opencode plugin add engenheiro-mes
opencode reload
```

### Compatibilidade

- `index.js` exporta o formato exigido pelo OpenCode v2 (`module.exports = { id, setup }`) e registra as ferramentas via `ctx.tool.transform`; validado no OpenCode 2.2.7.
- O pacote é CommonJS, não tem dependências de runtime e declara `exports` para `index.js` no `package.json`. A dependência `@opencode/plugin` não é usada nesta versão.
- `mes-portao-zero-cota` e `mes-gerar-mapa` executam scripts PowerShell de verdade (`powershell.exe` no Windows; `pwsh` em outros sistemas, se instalado).

## Como usar os agentes MES no OpenCode

Após instalar o plugin, as seguintes ferramentas ficam disponíveis no OpenCode:

| Ferramenta | Para quê |
|---|---|
| `mes-orquestrador` | Planejamento de tarefas de software (maestro) |
| `mes-dev` | Implementação de código seguindo o Módulo 11 |
| `mes-validar` | Revisão independente de qualidade e segurança |
| `mes-portao-zero-cota` | Verificação mecânica antes de entregar (arquivos alterados/novos no Git) |
| `mes-gerar-mapa` | Mapa de pastas/arquivos do projeto (zero cota de LLM) |

> **Importante:** `mes-orquestrador`, `mes-dev` e `mes-validar` **não acionam subagentes sozinhos**. Cada uma devolve o prompt completo (contexto do projeto + tarefa + instruções do agente) para o assistente executar aquele papel. Já `mes-portao-zero-cota` e `mes-gerar-mapa` executam scripts PowerShell reais.

O `mes-portao-zero-cota` é somente leitura e analisa apenas arquivos alterados/novos no Git (diff). Em árvore limpa, retorna `arquivosAlterados: 0` e `testeExecutado: false`; ele não executa a suíte de testes do projeto nem substitui o `validador-mes`.

Exemplo de uso no chat:
> "Use a ferramenta mes-orquestrador para planejar a criação de uma API de cadastro de clientes, com esforço médio."

## Testes

```powershell
node tests\testar-plugin-v2.js
powershell -NoProfile -ExecutionPolicy Bypass -File tests\testar-trava.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests\testar-pre-validar.ps1
```

- `testar-plugin-v2.js` — valida o export `id + setup`, o registro das 5 ferramentas, os prompts dos agentes, os scripts reais (`mes-gerar-mapa` e `mes-portao-zero-cota`) e o hook de contexto.
- `testar-trava.ps1` — 107 cenários da trava; grava o stdin em bytes UTF-8 (incluindo BOM), funcionando no Windows PowerShell 5.1.
- `testar-pre-validar.ps1` — regressões do portão zero-cota.

## Diferença para a v1 (Antigravity)

A v1 (`engenheiro-mes`) é um plugin do Antigravity/Gemini, instalado em `%USERPROFILE%\.gemini\config\plugins\engenheiro-mes\`. A v2 (`engenheiro-mes-v2`) é um wrapper npm compatível com o **OpenCode v2**, instalado via `opencode plugin add` e atualizado via `git push` + `opencode plugin update`.

## Aviso honesto sobre segurança

A trava automática **é uma camada importante de proteção**, mas não é infalível:

1. Se o verificador sofrer erro externo ou ultrapassar `10s`, o Antigravity **deixa a ação passar**. *(Erros internos de leitura dentro do script registram no diário e pedem confirmação humana.)*
2. Nenhuma trava local substitui **separar o ambiente de teste do sistema real**, guardar senhas fora da pasta do projeto e manter cópias de segurança automáticas.

Veja os detalhes em `docs/03-travas-de-seguranca.md`.

## Como manter as duas cópias da v1 alinhadas

- Cópia principal: pasta onde você guardou o pacote v1 (ex.: `Downloads\engenheiro-mes\`).
- Cópia instalada: `%USERPROFILE%\.gemini\config\plugins\engenheiro-mes\`.
- Rode `powershell -NoProfile -ExecutionPolicy Bypass -File tests\verificar-sincronia.ps1` sempre que alterar uma delas.
- Esse verificador vale **somente para a v1 (Antigravity)**. Na pasta do plugin v2 ele informa `SINCRONIA_NAO_APLICAVEL` e sai sem erro; a v2 é sincronizada por `git push` + `opencode plugin update`.
- Para ligar ou desligar o agente, use a página **Personalizações / Plugins** do Antigravity.
