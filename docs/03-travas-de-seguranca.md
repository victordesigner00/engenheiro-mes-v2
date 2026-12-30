# Travas de Segurança e Controle Operacional (`v0.10.2` — Módulo 12)

Este documento separa **com total transparência** o que é barrado tecnicamente, o que depende de disciplina/aprovação humana e o que exige proteção fora do Antigravity.

**Requisito de plataforma:** a trava automática atual (`hooks/trava-seguranca.ps1`) funciona em **Windows PowerShell**.

## Glossário rápido
- **Bloqueio imediato (`deny`):** impede a ação na hora, sem opção de liberar automaticamente. Quando vence junto com alertas de confirmação, apenas o motivo do bloqueio é exibido.
- **Confirmação humana forçada (`force_ask`):** sempre pergunta para você na tela, mesmo que exista autorização antiga parecida.
- **Pasta de registros (`PLUGIN_DATA`):** local reservado do Antigravity onde fica salvo o arquivo `trava-seguranca.log` (somente data, tipo de ferramenta, regra acionada e decisão — sem senhas nem conteúdo).

## 1. Matriz real de proteção

| Categoria | Exemplos | Proteção real hoje |
| :--- | :--- | :--- |
| **Catastrófico no terminal** | `Format-Volume`, `diskpart`, `Clear-Disk`, `format.com C:`, `rm -rf "/"`, `Remove-Item C:\ -Recurse`, `del /f /q /s C:\` | **Travado tecnicamente** (`deny`) |
| **Exclusão em massa e histórico** | `Remove-Item`/`ri`/`rm`/`del`/`erase` recursivo (flags antes ou depois do caminho), `rd /q /s`, `robocopy /MIR`, `[IO.Directory]::Delete`, `shutil.rmtree`, `fs.promises.rm`, `git -C "pasta" push --force` / `+main`, `git reset --hard`, `git clean --force`, `git branch -D` *(preservando `-d` e `fix-f`/`my-D`)*, `git checkout .` | **Travado tecnicamente** (`force_ask`) |
| **Banco e publicação via terminal** | `DROP`, `TRUNCATE`, `DELETE FROM`, `ALTER TABLE ... DROP`, `prisma db push/migrate`, `supabase db push` / `functions deploy`, `vercel --prod`, `firebase ... deploy`, `netlify --prod deploy`, `npm/pnpm/yarn publish`, `psql --file=`, `terraform apply`, `kubectl apply/delete` | **Travado tecnicamente** (`force_ask`) |
| **Instalação de pacotes via terminal** | `npm/pnpm/yarn/bun` (`--prefix` opcional) `install/add/i`, `pip install`, `cargo add`, `go get`, `winget install`, `choco install` | **Travado tecnicamente** (`force_ask`) |
| **Segredos (mesma lista no terminal e na edição)** | `.env*` *(exceto `.env.example`/`.sample`/`.template` exatos; `.env.example.local` é pego)*, `*.env`, `.envrc`, `.pem`, `.key`, `.pfx`, `.p12`, `.tfvars(.json)`, `id_rsa`/`id_ed25519`/`id_ecdsa`/`id_dsa`, `.npmrc`, `.pypirc`, `.netrc`, `.git-credentials`, `.aws/credentials`, `credentials.json`, `service-account*.json`, `firebase-adminsdk*.json`, `client_secret*.json`, `mcp_config.json`, `.gemini/config/config.json` | **Travado tecnicamente** (`force_ask`) — *obs.: leitura direta via `read_file` não passa pela trava hoje* |
| **Autoproteção do `engenheiro-mes`** | `hooks.json`, `plugin.json`, `hooks/trava-seguranca.ps1`, `hooks/regras-trava.json`, `rules/AGENTS.md`, `agents/*.md`, `skills/*`, `tests/*`, `scripts/*`, `opencode/*`, `docs/avaliacao/rubrica.md` (pastas `src/hooks/` de outros projetos **não** geram alarme falso) | **Travado tecnicamente** (`force_ask`) |
| **Delegação OpenCode (cercada)** | Chamadas diretas a `opencode run/serve/acp` ou `--auto` fora de `scripts/delegar-opencode.ps1` (checadas por segmento de comando) exigem confirmação humana; o roteiro desliga `supabase`/`vercel`/`playwright`/`rea`, bloqueia `.env`/chaves, **nega `edit`/`bash`/`shell` tecnicamente no modo `-SomenteLeituraSemGit`**, usa cópia isolada (`git worktree`) para edições e fila com **5 modelos gratuitos + 4 diretos da NVIDIA (`allowPaid: true`, sem marca `free` — acompanhar cota/plano)** em 3 perfis (`rapido`, `codigo`, `raciocinio`) | **Travado tecnicamente** (`force_ask` para uso direto + bloqueio por execução `OPENCODE_CONFIG_CONTENT`; `read` em `.env`, remoção de MCP e bloqueio de edição no somente leitura) |
| **Controle de cota (`research` nativo)** | Tentar chamar o leitor nativo `research` do Antigravity via `invoke_subagent` pede confirmação humana e sugere usar `scripts/gerar-mapa-projeto.ps1` + Pacote de Contexto no OpenCode (`dev-mes`) | **Testado na bateria automática (`force_ask`)** — disparo ao vivo de `invoke_subagent` no runtime será confirmado na primeira chamada real |
| **Conexões diretas Supabase** | `apply_migration`, `deploy_edge_function`, `create/pause/restore_project`, `create/delete/merge/rebase/reset_branch`, `confirm_cost`, `delete_feedback/notebook`, `submit_feedback`, `execute_sql` com escrita/DDL/comentários ofuscados ou sem texto visível | **Travado tecnicamente** (`force_ask`; consultas puramente de leitura passam livre) |
| **Conexões diretas Firebase** | `firebase_deploy`, `firebase_create_project/app/android_sha`, `firebase_init/login/logout/update_environment`, `auth_update_user`, `auth_set_sms_region_policy`, `realtimedatabase_set_data`, `remoteconfig_update_template`, `messaging_send_message` | **Travado tecnicamente** (`force_ask`; listagens e leituras passam livre) |
| **Outras conexões diretas externas** | Nomes em `snake_case`, `kebab-case` ou `camelCase` contendo `delete`, `drop`, `destroy`, `deploy`, `publish`, `reset`, `truncate`, `migrate`, `update_user`, `pause_project`, `confirm_cost`, `charge`, `pay`, `refund`, `set_data` | **Travado tecnicamente** (`force_ask`) |
| **Regras de negócio / gastos indiretos / ofuscação** | Mudar regra comercial, scripts personalizados (`npm run deploy`), `SELECT func_destrutiva()`, leitura direta via `read_file`, comandos codificados/ofuscados, contratar serviço pelo navegador | **Regra comportamental / aprovação humana** (não garantido só por trava local) |
| **Separação real de contas, senhas e backups** | Contas diferentes para teste vs. clientes reais, cofre de senhas, limite de gastos, cópias de segurança externas, permissões do sistema | **Fora do alcance do plugin** — exige configuração própria em cada projeto |

## 2. Limitações reais que você precisa conhecer

1. **Erro externo ou tempo esgotado no Antigravity:** se o script não conseguir rodar ou passar de `10s`, o aplicativo **deixa a ação passar**. *(Já erros internos de leitura dentro do próprio script geram registro `erro-interno` e pedem confirmação `force_ask`. Formatos inesperados sem nome de ferramenta/argumento são registrados como `observar` e deixados passar para evitar quebrar evoluções futuras do aplicativo.)*
2. **Leitura direta via `read_file`:** o `matcher` atual cobre `run_command|edit_file|write_file|call_mcp_tool|invoke_subagent` — leituras diretas de `.env` por `read_file` dependem de permissão do ambiente e disciplina do modelo.
3. **Detecção preventiva em texto:** como a análise lê texto bruto do comando, strings de exemplo ou comentários citando comandos destrutivos também podem disparar alerta preventivo (preferimos errar por prudência).
4. **Caminho relativo em `hooks.json`:** assume que o diretório de trabalho ao rodar o hook é sempre a raiz do plugin (comportamento documentado pelo Antigravity).
5. **Separação real de permissões no time de 3 agentes:**
   - `orquestrador-mes` não possui `edit_file`, `write_file` ou `run_command`; **porém, em teste ao vivo**, o ambiente ainda lhe expôs `call_mcp_tool`, `list_resources`, `read_resource` e `manage_task`. Por isso, as instruções proíbem uso direto de conexões externas que alteram/publicam dados, e a trava automática continua vigiando `call_mcp_tool`.
   - `dev-mes` pode editar/escrever e rodar comandos/testes, mas **não** pode criar subagentes nem aprovar a própria entrega.
   - `validador-mes` não tem `edit_file`/`write_file`, mas ainda recebe acesso a terminal e conexões externas no ambiente atual — a proteção vem das instruções somadas à trava automática, não de isolamento total do sistema operacional.
6. **Verificação contínua:** sempre que atualizar a trava, rode:
   `powershell -NoProfile -ExecutionPolicy Bypass -File tests\testar-trava.ps1`

## 3. Checklist mínimo antes de qualquer projeto ir para uso real
- [ ] Ambiente de teste separado do ambiente usado pelos clientes.
- [ ] Senhas e chaves reais guardadas fora da pasta do código.
- [ ] Controle de versões ativo antes de mudanças importantes.
- [ ] Cópia de segurança automática configurada para o banco de dados.
- [ ] Conta usada para publicar ou gastar dinheiro protegida com aprovação humana.
