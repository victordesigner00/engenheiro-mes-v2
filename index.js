'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { execFile } = require('node:child_process');

const PLUGIN_ID = 'engenheiro-mes';
const MES_ROOT = __dirname;
const SCRIPT_TIMEOUT_MS = 120000;
const SCRIPT_MAX_BUFFER = 8 * 1024 * 1024;

// Le o conteudo de um agente (arquivo .md) da pasta agents/ do plugin.
function readAgent(agentName) {
  try {
    return fs.readFileSync(path.join(MES_ROOT, 'agents', `${agentName}.md`), 'utf8');
  } catch (e) {
    return null;
  }
}

// Executa um script PowerShell da pasta scripts/ do plugin.
// Usa execFile (sem shell) para evitar interpretacao de argumentos.
function runScript(scriptName, args = []) {
  const script = path.join(MES_ROOT, 'scripts', scriptName);
  const shell = process.platform === 'win32' ? 'powershell.exe' : 'pwsh';
  const safeArgs = args.filter((a) => typeof a === 'string' && a.length > 0);

  return new Promise((resolve) => {
    execFile(
      shell,
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', script, ...safeArgs],
      {
        cwd: MES_ROOT,
        timeout: SCRIPT_TIMEOUT_MS,
        maxBuffer: SCRIPT_MAX_BUFFER,
        windowsHide: true,
      },
      (error, stdout, stderr) => {
        if (error) {
          resolve({
            ok: false,
            error: String(error.message || error),
            output: String(stdout || ''),
            stderr: String(stderr || ''),
          });
          return;
        }
        resolve({ ok: true, output: String(stdout || '') });
      },
    );
  });
}

function buildAgentPrompt(projectContext, agentName, fields) {
  const agente = readAgent(agentName);
  if (!agente) return null;
  const body = fields.filter(Boolean).join('\n\n');
  return `[Contexto do projeto]\n${projectContext}\n\n${body}\n\n[Instrucoes do agente]\n${agente}`;
}

// Plugin OpenCode v2: export default (module.exports) com id + setup(ctx).
// setup registra as ferramentas MES via ctx.tool.transform e um hook de
// contexto que aplica temperatura baixa aos agentes MES.
async function setup(ctx) {
  const location = ctx && ctx.location ? ctx.location : {};
  const projectContext = JSON.stringify(location.project || {}, null, 2);
  const projectDirectory =
    typeof location.directory === 'string' && location.directory
      ? location.directory
      : process.cwd();

  await ctx.tool.transform((editor) => {
    editor.add({
      name: 'mes-orquestrador',
      description:
        'Orquestrador MES (maestro): entende o projeto, planeja com testes antes do codigo e delega ao dev-mes e validador-mes. Use para planejar tarefas de software.',
      input: {
        type: 'object',
        properties: {
          tarefa: {
            type: 'string',
            description: 'Descricao da tarefa ou requisito de software a ser planejado',
          },
          esforco: {
            type: 'string',
            enum: ['baixo', 'medio', 'alto'],
            description: 'Esforco recomendado (baixo, medio, alto)',
            default: 'medio',
          },
        },
        required: ['tarefa'],
        additionalProperties: false,
      },
      async execute({ tarefa, esforco }) {
        const prompt = buildAgentPrompt(projectContext, 'orquestrador-mes', [
          `[Tarefa]\n${tarefa}`,
          `[Esforco]\n${esforco || 'medio'}`,
        ]);
        return { content: prompt || 'Agente orquestrador-mes nao encontrado' };
      },
    });

    editor.add({
      name: 'mes-dev',
      description:
        'Dev MES (programador): recebe tarefas fechadas, codifica seguindo o Modulo 11 e roda os testes reais. Nao aprova a propria entrega.',
      input: {
        type: 'object',
        properties: {
          tarefa: {
            type: 'string',
            description: 'Tarefa de implementacao ja planejada pelo orquestrador-mes',
          },
          arquivo: {
            type: 'string',
            description: 'Caminho do arquivo a ser criado ou editado (opcional)',
          },
        },
        required: ['tarefa'],
        additionalProperties: false,
      },
      async execute({ tarefa, arquivo }) {
        const prompt = buildAgentPrompt(projectContext, 'dev-mes', [
          `[Tarefa de implementacao]\n${tarefa}`,
          `[Arquivo alvo]\n${arquivo || '(nao especificado)'}`,
        ]);
        return { content: prompt || 'Agente dev-mes nao encontrado' };
      },
    });

    editor.add({
      name: 'mes-validar',
      description:
        'Validador MES (fiscal independente): confere requisitos, 8 pontos de qualidade e seguranca, entregando parecer e 7 indicadores.',
      input: {
        type: 'object',
        properties: {
          mudanca: {
            type: 'string',
            description: 'Descricao da mudanca ou diff a ser revisada',
          },
          foco: {
            type: 'string',
            enum: ['qualidade', 'seguranca', 'banco', 'dinheiro', 'geral'],
            description: 'Foco da validacao',
            default: 'geral',
          },
        },
        required: ['mudanca'],
        additionalProperties: false,
      },
      async execute({ mudanca, foco }) {
        const prompt = buildAgentPrompt(projectContext, 'validador-mes', [
          `[Mudanca a revisar]\n${mudanca}`,
          `[Foco]\n${foco || 'geral'}`,
        ]);
        return { content: prompt || 'Agente validador-mes nao encontrado' };
      },
    });

    editor.add({
      name: 'mes-portao-zero-cota',
      description:
        'Portao mecanico zero-cota (somente leitura): checa apenas arquivos alterados/novos no Git (sintaxe .ps1/.json, anti-monolito, indentacao mista, front vs API, ciberseguranca basica e segredos). Nao executa testes nem valida a arvore inteira quando nao ha alteracoes.',
      input: {
        type: 'object',
        properties: {
          caminho: {
            type: 'string',
            description: 'Caminho do arquivo ou pasta a ser verificado pelo portao',
          },
        },
        required: ['caminho'],
        additionalProperties: false,
      },
      async execute({ caminho }) {
        const result = await runScript('pre-validar.ps1', [caminho || projectDirectory]);
        return { content: JSON.stringify(result) };
      },
    });

    editor.add({
      name: 'mes-gerar-mapa',
      description:
        'Gera um mapa curto e atualizado das pastas/arquivos do projeto (ignora pastas pesadas, gasta zero cota de LLM).',
      input: {
        type: 'object',
        properties: {
          raiz: {
            type: 'string',
            description: 'Pasta raiz para gerar o mapa (padrao: diretorio atual do projeto)',
          },
        },
        additionalProperties: false,
      },
      async execute({ raiz }) {
        const result = await runScript('gerar-mapa-projeto.ps1', [raiz || projectDirectory]);
        return { content: JSON.stringify(result) };
      },
    });
  });

  // Agentes MES recebem temperatura mais baixa (respostas mais deterministicas).
  await ctx.session.hook('context', (event) => {
    if (!event || typeof event !== 'object') return;
    const agent = typeof event.agent === 'string' ? event.agent : '';
    if (!agent.includes('mes')) return;
    if (!event.options || typeof event.options !== 'object') return;
    event.options.temperature = 0.2;
    event.options.topP = 0.9;
  });
}

module.exports = {
  id: PLUGIN_ID,
  setup,
};
