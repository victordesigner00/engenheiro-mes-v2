# Catálogo Sob Demanda de Riscos de Engenharia (`R1`–`R10` — `v0.10.2`)

> **Uso sob demanda (economia de cota):** **não** carregue este arquivo em ajustes simples (texto, cor, layout). Consulte apenas as famílias aplicáveis em tarefas médias/grandes, APIs, bancos de dados, pagamentos, filas/webhooks, performance ou refatorações estruturais.

## Checagens automáticas do portão zero-cota (`scripts/pre-validar.ps1`)
- **`F1` (bloqueia):** chave privilegiada (`service_role`, `SUPABASE_SERVICE_ROLE_KEY`, `serviceRoleKey`) em arquivo de front-end.
- **`F2` (alerta):** acesso direto a banco/SQL no front-end (`supabase.from(`, `supabase.rpc(`, `prisma.`, `pool.query(`, `db.query(`, `knex(`, `mongoose.`, SQL).
- **`F3` (alerta):** indentação misturada (`tab` e espaço) no mesmo arquivo.
- **`F4` (alerta):** arquivo acima de `~300` linhas (possível monólito / *God Object*).
- **`S1` (alerta):** execução/injeção perigosa (`eval(`, `new Function(`, `innerHTML =`, `outerHTML =`, `dangerouslySetInnerHTML`, `insertAdjacentHTML(`, `document.write(`, `v-html=`, `{@html`).
- **`S2` (alerta):** SQL concatenado ou interpolado (risco de *SQL Injection*).
- **`S3` (alerta):** `http://` inseguro (fora de hosts locais/padrão ancorados) ou TLS desligado (`rejectUnauthorized: false`, `NODE_TLS_REJECT_UNAUTHORIZED=0`, `InsecureSkipVerify: true`, `verify=False`/`0`, `ssl._create_unverified_context`).
- **`S4` (bloqueia):** CORS aberto (`*`) junto com credenciais no mesmo escopo de configuração.

## Formato obrigatório ao reportar um risco real encontrado
1. **Definição:** o que caracteriza a falha.
2. **Causa:** qual trecho/comportamento provocou.
3. **Como reproduzir:** passo ou entrada mínima que expõe o problema.
4. **Como diagnosticar:** o que observar nos logs, testes ou métricas.
5. **Correção:** técnica mais simples que evita/resolve.

---

## As 10 Famílias (checagens binárias `SIM/NÃO`)

### `R1` — Concorrência, Threads & Sincronização
*Pergunta `SIM/NÃO`:* se duas operações/requisições rodarem ao mesmo tempo, pode haver resultado imprevisível, perda de dados ou travamento?
- `Race Condition`, `TOCTOU` (estado muda entre checar e usar), `ABA Problem`, `Deadlock` / `Async Deadlock`, `Starvation` / `Lock Starvation` / `Task Starvation`, `Livelock`, `Lost Update`, `Dirty Read`, `Lock Granularity Problem`, `Recursive Lock Bug`, `Double-Checked Locking`, `Memory Reordering`, `Visibility Problem`, `Thread Pool Exhaustion`, `Cancellation Race`, `Reentrancy Problem`, `Non-Atomic Operation`, `Thread Contention`, `Lock Convoy`, `Priority Inversion`, `False Sharing`.

### `R2` — Bancos de Dados & Integridade
*Pergunta `SIM/NÃO`:* transações, restrições e consultas garantem integridade sem leituras/escritas indevidas nem excesso de queries?
- `Phantom Read`, `Non-Repeatable Read`, `Write Skew`, `Dirty Write`, `Orphan Records`, `Data Corruption`, `Referential Integrity Violation`, `N+1 Query Problem`.

### `R3` — Sistemas Distribuídos & APIs HTTP
*Pergunta `SIM/NÃO`:* repetir, atrasar, reordenar ou falhar parcialmente uma chamada externa quebra o estado ou gera efeito duplicado?
- `Split Brain`, `Network Partition`, `Eventual Consistency`, `Message Duplication`, `Message Loss`, `Out-of-Order Delivery`, `Distributed Deadlock`, `Clock Skew`, `Thundering Herd`, `Idempotency Failure`, `Request Replay`, `Duplicate Submission`, `Request Smuggling`, `Mass Assignment`, `Parameter Pollution`, `Unbounded Request`, `Retry Without Backoff` / `Retry Storm`, `Partial Failure`, `Cascading Failure`, `Single Point of Failure`.

### `R4` — Memória & Gerenciamento de Recursos
*Pergunta `SIM/NÃO`:* tudo que abre (arquivo, conexão, timer, listener, socket) é fechado/liberado e não pode estourar memória/pilha?
- `Memory Leak`, `Resource Leak`, `Use-After-Free`, `Double Free`, `Dangling Pointer`, `Heap Corruption`, `Memory Fragmentation`, `Memory Retention`, `GC Pause`, `Excessive Garbage Collection`, `Stack Overflow`, `Buffer Overflow`, `Resource Exhaustion`.

### `R5` — Performance & Cache
*Pergunta `SIM/NÃO`:* existe gargalo claro, invalidação perigosa ou sobrecarga no banco/cache sob carga real?
- `CPU Bound`, `I/O Bound`, `Memory Thrashing`, `Excessive Allocation`, `Cache Miss`, `Cache Invalidation Problem`, `Cache Penetration`, `Cache Avalanche` / `Cache Stampede`, `Cache Poisoning`, `Read-After-Write Inconsistency`, `Hot Key Problem`, `Write Amplification`, `Storage Exhaustion`, `Head-of-Line Blocking`, `Latency Spike`, `Bottleneck`.

### `R6` — Arquitetura & Manutenção
*Pergunta `SIM/NÃO`:* a mudança evita acoplamento excessivo, ciclos, código espalhado ou deriva de configuração?
- `Tight Coupling`, `Circular/Cyclic Dependency`, `God Object`, `Big Ball of Mud`, `Distributed Monolith`, `Chatty Architecture`, `Temporal Coupling`, `Feature Envy`, `Data Clumping`, `Primitive Obsession`, `Middle Man`, `Inappropriate Intimacy`, `Shotgun Surgery`, `Leaky Abstraction`, `Technical Debt`, `Regression`, `Configuration Drift`.

### `R7` — Lógica, Execução & Algoritmos
*Pergunta `SIM/NÃO`:* nulos, tipos, bordas, precisão decimal (dinheiro!), estados inválidos e exceções estão tratados explicitamente?
- `Null Reference`, `Type Error`, `Logic Error`, `Infinite Loop`, `Unhandled Exception`, `Off-by-One Error`, `Boundary Error`, `Integer Overflow`, `Floating-Point Precision Error`, `Undefined Behavior`, `Uninitialized Variable`, `Stale Data`, `Short-Circuit Evaluation Bug`, `State Machine Violation`, `Inconsistent State`, `Timeout`.

### `R8` — Segurança & Autenticação
*Pergunta `SIM/NÃO`:* o código protege contra invasão, acesso indevido, vazamento de segredos e abuso de sessão/concorrência?
- `SQL Injection`, `XSS`, `CSRF`, `SSRF`, `Path Traversal`, `Insecure Deserialization`, `Broken Access Control`, `BOLA/IDOR`, `Mass Assignment`, `Privilege Escalation`, `Session Fixation`, `Session Hijacking`, `Timing Attack`, `Replay Attack`, `Secrets Exposure`, `Race Condition de segurança`.

### `R9` — Testes & Qualidade de Software
*Pergunta `SIM/NÃO`:* os testes realmente exercitam o comportamento real sem falsos positivos, dependência de tempo ou sujeira entre execuções?
- `Flaky Test`, `False Positive`, `False Negative`, `Test Coverage Illusion`, `Test Pollution`, `Non-Deterministic Test`, `Integration Gap`, `Mocking Overuse`.

### `R10` — Front vs. API, Código Bem Escrito & Zero Over-Engineering
1. **Front só visual?** Toda regra oficial, cálculo, permissão e acesso a banco está na camada API/servidor *(exceto página 100% estática)*? (`SIM/NÃO`)
2. **Indentação e tamanho?** Mesma indentação do projeto (zero mistura `tab` + espaço) e sem arquivo gigante (> ~300 linhas misturando papéis)? (`SIM/NÃO`)
3. **Sem código "para o futuro" (*YAGNI*)?** Nenhuma função, camada, opção ou config criada sem necessidade real agora? (`SIM/NÃO`)
4. **Sem abstração prematura?** Nenhuma interface/wrapper/helper criado para algo usado em 1 único lugar? (`SIM/NÃO`)
5. **Reusou antes de criar?** Evitou duplicar lógica que já existia no projeto? (`SIM/NÃO`)
6. **Sem dependência desnecessária?** Nenhuma biblioteca nova para algo que código simples/nativo resolve? (`SIM/NÃO`)
7. **Simplicidade e escopo mínimo (*KISS*)?** Sem código "esperto/confuso" onde dá para ser direto e zero arquivo alterado fora da tarefa? (`SIM/NÃO`)
