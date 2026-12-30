const fs = require("fs");
const path = require("path");

// Carrega a configuração original do engenheiro-mes (formato Antigravity)
const pluginJsonPath = path.join(__dirname, "plugin.json");
const pluginConfig = JSON.parse(fs.readFileSync(pluginJsonPath, "utf8"));

/**
 * Engenheiro de Software MES - Plugin para OpenCode v2
 *
 * Implementa a interface Plugin do @opencode-ai/plugin.
 * Expõe os 3 agentes do time MES como ferramentas (tools) do OpenCode:
 *  - orquestrador-mes: planejamento e delegação
 *  - dev-mes: implementação de código
 *  - validador-mes: revisão independente de qualidade e segurança
 */
async function server(input, options = {}) {
  const { client, project, directory, worktree, serverUrl, $ } = input;

  // Caminhos das pastas do engenheiro-mes dentro do plugin
  const mesRoot = directory; // raiz do plugin instalado
  const agentsDir = path.join(mesRoot, "agents");
  const skillsDir = path.join(mesRoot, "skills");
  const scriptsDir = path.join(mesRoot, "scripts");
  const docsDir = path.join(mesRoot, "docs");

  /**
   * Lê o conteúdo de um agente (arquivo .md) da pasta agents/
   */
  function readAgent(agentName) {
    const file = path.join(agentsDir, `${agentName}.md`);
    try {
      return fs.readFileSync(file, "utf8");
    } catch (e) {
      return null;
    }
  }

  /**
   * Executa um script PowerShell do engenheiro-mes (se houver)
   */
  async function runScript(scriptName, args = []) {
    const script = path.join(scriptsDir, scriptName);
    try {
      const result = await $`powershell -NoProfile -ExecutionPolicy Bypass -File "${script}" ${args}`;
      return { ok: true, output: result.stdout || "" };
    } catch (e) {
      return { ok: false, error: String(e) };
    }
  }

  return {
    // --- Hooks do OpenCode v2 ---

    // Disponibiliza ferramentas para invocar os agentes MES
    tool: {
      "mes-orquestrador": {
        description:
          "Orquestrador MES (maestro): entende o projeto, planeja com testes antes do código e delega ao dev-mes e validador-mes. Use para planejar tarefas de software.",
        parameters: {
          type: "object",
          properties: {
            tarefa: {
              type: "string",
              description: "Descrição da tarefa ou requisito de software a ser planejado",
            },
            esforco: {
              type: "string",
              enum: ["baixo", "medio", "alto"],
              description: "Esforço recomendado (baixo, medio, alto)",
              default: "medio",
            },
          },
          required: ["tarefa"],
        },
        async execute({ tarefa, esforco }) {
          const agente = readAgent("orquestrador-mes");
          if (!agente) {
            return { error: "Agente orquestrador-mes nao encontrado" };
          }
          return {
            agent: "orquestrador-mes",
            prompt: `[Contexto do projeto]\n${JSON.stringify(project, null, 2)}\n\n[Tarefa]\n${tarefa}\n\n[Esforço]\n${esforco}\n\n[Instruções do agente]\n${agente}`,
          };
        },
      },
      "mes-dev": {
        description:
          "Dev MES (programador): recebe tarefas fechadas, codifica seguindo o Módulo 11 e roda os testes reais. Nao aprova a propria entrega.",
        parameters: {
          type: "object",
          properties: {
            tarefa: {
              type: "string",
              description: "Tarefa de implementacao ja planejada pelo orquestrador-mes",
            },
            arquivo: {
              type: "string",
              description: "Caminho do arquivo a ser criado ou editado (opcional)",
            },
          },
          required: ["tarefa"],
        },
        async execute({ tarefa, arquivo }) {
          const agente = readAgent("dev-mes");
          if (!agente) {
            return { error: "Agente dev-mes nao encontrado" };
          }
          return {
            agent: "dev-mes",
            prompt: `[Contexto do projeto]\n${JSON.stringify(project, null, 2)}\n\n[Tarefa de implementacao]\n${tarefa}\n\n[Arquivo alvo]\n${arquivo || "(nao especificado)"}\n\n[Instruções do agente]\n${agente}`,
          };
        },
      },
      "mes-validar": {
        description:
          "Validador MES (fiscal independente): confere requisitos, 8 pontos de qualidade e seguranca, entregando parecer e 7 indicadores.",
        parameters: {
          type: "object",
          properties: {
            mudanca: {
              type: "string",
              description: "Descricao da mudança ou diff a ser revisada",
            },
            foco: {
              type: "string",
              enum: ["qualidade", "seguranca", "banco", "dinheiro", "geral"],
              description: "Foco da validacao",
              default: "geral",
            },
          },
          required: ["mudanca"],
        },
        async execute({ mudanca, foco }) {
          const agente = readAgent("validador-mes");
          if (!agente) {
            return { error: "Agente validador-mes nao encontrado" };
          }
          return {
            agent: "validador-mes",
            prompt: `[Contexto do projeto]\n${JSON.stringify(project, null, 2)}\n\n[Mudança a revisar]\n${mudanca}\n\n[Foco]\n${foco}\n\n[Instruções do agente]\n${agente}`,
          };
        },
      },
      "mes-portao-zero-cota": {
        description:
          "Portão mecânico zero-cota (somente leitura): checa sintaxe .ps1/.json, anti-monólito, indentação mista, front vs API, cibersegurança básica, segredos e comando de teste.",
        parameters: {
          type: "object",
          properties: {
            caminho: {
              type: "string",
              description: "Caminho do arquivo ou pasta a ser verificado pelo portão",
            },
          },
          required: ["caminho"],
        },
        async execute({ caminho }) {
          return await runScript("pre-validar.ps1", [caminho]);
        },
      },
      "mes-gerar-mapa": {
        description:
          "Gera um mapa curto e atualizado das pastas/arquivos do projeto (ignora pastas pesadas, gasta zero cota de LLM).",
        parameters: {
          type: "object",
          properties: {
            raiz: {
              type: "string",
              description: "Pasta raiz para gerar o mapa (padrao: diretorio atual do projeto)",
            },
          },
        },
        async execute({ raiz }) {
          return await runScript("gerar-mapa-projeto.ps1", [raiz || directory]);
        },
      },
    },

    // Hook chamado antes de executar comandos de shell
    "command.execute.before": async ({ command, sessionID, arguments: args }) => {
      // Avisa se o comando for sensível (sem bloquear — apenas registra)
      const sensiveis = [".env", "secrets", "credential", "senha", "token"];
      const ehSensivel = sensiveis.some((s) => command.toLowerCase().includes(s));
      if (ehSensivel) {
        // apenas permite passar; o registro fica no output vazio
      }
      return { parts: [] };
    },

    // Modifica parâmetros enviados ao LLM (economia de cota)
    "chat.params": async ({ agent, model, message, output }) => {
      // Para agentes MES, temperatura baixa = mais determinístico
      if (agent && agent.includes("mes")) {
        output.temperature = 0.2;
        output.topP = 0.9;
      }
      return;
    },
  };
}

module.exports = {
  id: "engenheiro-mes",
  server,
  // Metadados expostos para o OpenCode
  meta: {
    name: pluginConfig.displayName || "Engenheiro de Software MES",
    version: pluginConfig.version || "0.10.2",
    description: pluginConfig.description || "",
  },
};
