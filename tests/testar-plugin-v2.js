'use strict';

const assert = require('node:assert/strict');
const os = require('node:os');
const path = require('node:path');
const test = require('node:test');

const REPO_ROOT = path.resolve(__dirname, '..');
const plugin = require(REPO_ROOT);

function createContext() {
  const tools = new Map();
  const hooks = [];
  const ctx = {
    location: {
      directory: REPO_ROOT,
      project: { id: 'projeto-teste', directory: REPO_ROOT },
    },
    tool: {
      async transform(edit) {
        edit({
          add(definition) {
            if (tools.has(definition.name)) {
              throw new Error(`Ferramenta duplicada: ${definition.name}`);
            }
            tools.set(definition.name, definition);
          },
        });
      },
    },
    session: {
      async hook(name, handler) {
        hooks.push({ name, handler });
        return { async dispose() {} };
      },
    },
  };
  return { ctx, tools, hooks };
}

async function setupPlugin() {
  const state = createContext();
  await plugin.setup(state.ctx);
  return state;
}

test('exporta id e setup no formato do OpenCode v2', () => {
  assert.equal(plugin.id, 'engenheiro-mes');
  assert.equal(typeof plugin.setup, 'function');
  assert.equal(plugin.default, undefined);
});

test('registra as cinco ferramentas MES com contrato de entrada', async () => {
  const { tools } = await setupPlugin();
  assert.deepEqual([...tools.keys()].sort(), [
    'mes-dev',
    'mes-gerar-mapa',
    'mes-orquestrador',
    'mes-portao-zero-cota',
    'mes-validar',
  ]);

  for (const [name, definition] of tools) {
    assert.equal(typeof definition.description, 'string', `descricao de ${name}`);
    assert.ok(definition.description.length > 20, `descricao curta de ${name}`);
    assert.equal(definition.input.type, 'object', `input de ${name}`);
    assert.equal(typeof definition.execute, 'function', `execute de ${name}`);
  }

  assert.deepEqual(tools.get('mes-orquestrador').input.required, ['tarefa']);
  assert.deepEqual(tools.get('mes-orquestrador').input.properties.esforco.enum, ['baixo', 'medio', 'alto']);
  assert.deepEqual(tools.get('mes-validar').input.properties.foco.enum, [
    'qualidade',
    'seguranca',
    'banco',
    'dinheiro',
    'geral',
  ]);
});

test('ferramentas de agente devolvem contexto, tarefa e instrucoes do papel', async () => {
  const { tools } = await setupPlugin();

  const orq = await tools.get('mes-orquestrador').execute(
    { tarefa: 'Planejar API de cadastro', esforco: 'alto' },
    {},
  );
  assert.match(orq.content, /\[Contexto do projeto\]/);
  assert.match(orq.content, /projeto-teste/);
  assert.match(orq.content, /Planejar API de cadastro/);
  assert.match(orq.content, /\[Esforco\]\nalto/);
  assert.match(orq.content, /name: orquestrador-mes/);

  const dev = await tools.get('mes-dev').execute({ tarefa: 'Implementar rota' }, {});
  assert.match(dev.content, /Implementar rota/);
  assert.match(dev.content, /\(nao especificado\)/);
  assert.match(dev.content, /name: dev-mes/);

  const val = await tools.get('mes-validar').execute({ mudanca: 'diff de teste' }, {});
  assert.match(val.content, /diff de teste/);
  assert.match(val.content, /\[Foco\]\ngeral/);
  assert.match(val.content, /name: validador-mes/);
});

test('mes-gerar-mapa executa o script PowerShell real', async () => {
  const { tools } = await setupPlugin();
  const result = JSON.parse(
    (await tools.get('mes-gerar-mapa').execute({ raiz: REPO_ROOT }, {})).content,
  );
  assert.equal(result.ok, true, result.error || 'script de mapa falhou');
  assert.match(result.output, /MAPA:/);
  assert.match(result.output, /index\.js/);
});

test('mes-portao-zero-cota roda o script real e trata pasta inexistente', async () => {
  const { tools } = await setupPlugin();

  const repoResult = JSON.parse(
    (await tools.get('mes-portao-zero-cota').execute({ caminho: REPO_ROOT }, {})).content,
  );
  assert.equal(repoResult.ok, true, repoResult.error || 'portao falhou no proprio repo');
  assert.equal(typeof repoResult.output, 'string');

  const missing = path.join(os.tmpdir(), `mes-pasta-que-nao-existe-${process.pid}`);
  const missingResult = JSON.parse(
    (await tools.get('mes-portao-zero-cota').execute({ caminho: missing }, {})).content,
  );
  assert.equal(missingResult.ok, false);
  assert.match(missingResult.output, /Pasta do projeto nao encontrada/);
});

test('hook de contexto ajusta temperatura apenas de agentes MES', async () => {
  const { hooks } = await setupPlugin();
  assert.equal(hooks.length, 1);
  assert.equal(hooks[0].name, 'context');

  const mes = { agent: 'dev-mes', options: {} };
  hooks[0].handler(mes);
  assert.equal(mes.options.temperature, 0.2);
  assert.equal(mes.options.topP, 0.9);

  const comum = { agent: 'build', options: {} };
  hooks[0].handler(comum);
  assert.deepEqual(comum.options, {});

  assert.doesNotThrow(() => hooks[0].handler(null));
  assert.doesNotThrow(() => hooks[0].handler({ agent: 'mes-sem-options' }));
});
