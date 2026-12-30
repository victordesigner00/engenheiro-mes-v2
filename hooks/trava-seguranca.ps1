# Motor da trava automatica de seguranca do engenheiro-mes v0.6.0 (Modulo 12).
# Listas de dados ficam em regras-trava.json (separacao responsabilidade/dados).
# Plataforma: Windows PowerShell. Saida: protojson UTF-8 sem BOM.

$ErrorActionPreference = 'Stop'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[Console]::InputEncoding  = $utf8NoBom
[Console]::OutputEncoding = $utf8NoBom

function Write-AuditLog {
    param([string]$ToolName, [string]$RuleIds, [string]$Decision)
    try {
        $baseDir = $env:PLUGIN_DATA
        if ([string]::IsNullOrWhiteSpace($baseDir)) { return }
        if (-not (Test-Path -LiteralPath $baseDir)) { New-Item -ItemType Directory -Path $baseDir -Force | Out-Null }
        $logPath = Join-Path $baseDir 'trava-seguranca.log'
        $line = "$((Get-Date).ToUniversalTime().ToString('o')) | PreToolUse | $ToolName | $RuleIds | $Decision" + [Environment]::NewLine
        [System.IO.File]::AppendAllText($logPath, $line, $utf8NoBom)
    } catch {}
}

function Emit-Json {
    param([hashtable]$Obj)
    [Console]::Out.Write(($Obj | ConvertTo-Json -Compress -Depth 4))
    exit 0
}

$matchesList = New-Object System.Collections.Generic.List[object]
function Add-Hit {
    param([string]$Id, [string]$Decision, [string]$Reason)
    $matchesList.Add([pscustomobject]@{ id = $Id; decision = $Decision; reason = $Reason }) | Out-Null
}

function Emit-Decision {
    param([string]$ToolName)
    if ($matchesList.Count -eq 0) { Emit-Json @{} }
    $denyHits = @($matchesList | Where-Object { $_.decision -eq 'deny' })
    $hasDeny = $denyHits.Count -gt 0
    $finalDecision = if ($hasDeny) { 'deny' } else { 'force_ask' }
    $ruleIds = ($matchesList | ForEach-Object { $_.id } | Select-Object -Unique) -join ','
    $reasonSource = if ($hasDeny) { $denyHits } else { $matchesList }
    $reasons = ($reasonSource | ForEach-Object { $_.reason } | Select-Object -Unique) -join ' '
    Write-AuditLog -ToolName $ToolName -RuleIds $ruleIds -Decision $finalDecision
    Emit-Json @{ decision = $finalDecision; reason = $reasons }
}

function Get-FirstProp {
    param([object]$Obj, [string[]]$Names)
    if ($null -eq $Obj) { return '' }
    foreach ($n in $Names) {
        $prop = $Obj.PSObject.Properties[$n]
        if ($null -ne $prop -and $null -ne $prop.Value) {
            $v = [string]$prop.Value
            if (-not [string]::IsNullOrWhiteSpace($v)) { return $v }
        }
    }
    return ''
}

function Test-RunCommand {
    param([string]$Cmd, [string]$Cwd, [object]$Rules)
    $psDel = '(?:Remove-Item|ri|rm|del|erase)'
    $psRec = '(?:-(?:r|rec|recurse)\b|--recursive\b)'
    $cmdDel = '(?:del|erase|rd|rmdir)'
    $cmdRec = '(?:(?:\s*/[a-z]+)*\s*/[a-z]*s\b)'
    $winRoot = '(?:["'']?[a-z]:\\(?:["''\s\*]|$))'

    if ($Cmd -match '(?i)\b(?:Format-Volume|diskpart|Clear-Disk|Remove-Partition)\b|(?i)\bformat(?:\.com)?\s+(?:/[^\s]+\s+)*[a-z]:') {
        Add-Hit 'formatar-disco' 'deny' 'Bloqueado pela trava MES (formatar-disco): risco irreversivel de apagar unidades de disco.'
    }
    if ($Cmd -match '(?i)\brm\s+(?:-[a-z]*[rf][a-z]*\s+|--recursive\s+|--force\s+){1,4}["'']?(?:/(?:\*|\s|["'']|$)|[a-z]:\\(?:\*|\s|["'']|$)|~(?:\s|["'']|$))' -or
        $Cmd -match "(?is)\b$psDel\b[^\r\n;|&]*$psRec[^\r\n;|&]*$winRoot" -or
        $Cmd -match "(?is)\b$psDel\b[^\r\n;|&]*$winRoot[^\r\n;|&]*$psRec" -or
        $Cmd -match "(?i)\b$cmdDel\b$cmdRec[^\r\n;|&]*$winRoot" -or
        $Cmd -match "(?i)\b$cmdDel\b[^\r\n;|&]*$winRoot[^\r\n;|&]*/[a-z]*s\b") {
        Add-Hit 'apagar-raiz' 'deny' 'Bloqueado pela trava MES (apagar-raiz): risco irreversivel de apagar a raiz do sistema.'
    }
    if ($Cmd -match "(?is)\brm\s+(?:-[a-z]*r[a-z]*|--recursive)\b" -or
        $Cmd -match "(?is)\b$psDel\b[^\r\n;|&]*$psRec" -or
        $Cmd -match "(?i)\b$cmdDel\b$cmdRec" -or
        $Cmd -match '(?i)(?:\brobocopy\b[^\r\n;|&]*/MIR\b|\[(?:System\.)?IO\.Directory\]::Delete\b[^\r\n;|&]*\$true|\bshutil\.rmtree\b)' -or
        $Cmd -match '(?i)(?:\b(?:rmSync|rmdirSync)|fs(?:\.promises)?\.rm)\s*\(') {
        Add-Hit 'exclusao-recursiva' 'force_ask' 'Exclusao em massa de arquivos ou pastas detectada. Confirme antes de executar (Modulo 12.2).'
    }
    if ($Cmd -match '(?i)\bgit\s+(?:(?:-C\s+(?:"[^"]+"|''[^'']+''|\S+)|--no-pager|-c\s+\S+)\s+)*(?:push\b[^\r\n;|&]*(?:(?:^|\s)--force(?:-with-lease|-if-includes)?\b|(?:^|\s)-f\b|\s\+[a-z0-9_./-]+)|reset\b[^\r\n;|&]*--hard\b|clean\b[^\r\n;|&]*(?:(?:^|\s)-[a-z]*f\b|(?:^|\s)--force\b)|branch\b[^\r\n;|&]*(?:(?:^|\s)(?-i:-D)\b|--delete\b[^\r\n;|&]*(?:(?:^|\s)--force\b|(?:^|\s)-f\b))|stash\s+(?:drop|clear)\b|restore\s+\.(?:\s|$)|checkout\s+(?:--\s+)?\.(?:\s|$))') {
        Add-Hit 'git-destrutivo' 'force_ask' 'Operacao de historico que pode sobrescrever ou apagar trabalho salvo detectada. Confirme antes de continuar (Modulo 12.2).'
    }
    if ($Cmd -match '(?i)\b(?:DROP\s+(?:TABLE|DATABASE|SCHEMA|VIEW|FUNCTION|INDEX|ROLE|EXTENSION)|TRUNCATE\s+(?:TABLE\s+)?[a-z0-9_."]+|DELETE\s+FROM\b|ALTER\s+TABLE\b[^\r\n;|&]*\bDROP\b|prisma\s+(?:db\s+push|migrate\s+(?:deploy|reset|dev))|supabase(?:\s+--?\S+)*\s+(?:db\s+(?:push|reset)|migration\s+up)|drizzle-kit\s+(?:push|migrate)|alembic\s+upgrade|flyway\s+migrate|psql\b[^\r\n;|&]*(?:-f\b|--file=))') {
        Add-Hit 'banco-destrutivo-ou-migracao' 'force_ask' 'Alteracao estrutural ou exclusao em banco de dados detectada. Confirme backup e aprovacao antes de executar (Modulo 12.2).'
    }
    if ($Cmd -match '(?i)\b(?:firebase\b[^\r\n;|&]*\bdeploy\b|supabase(?:\s+--?\S+)*\s+functions\s+deploy\b|vercel\b[^\r\n;|&]*--prod\b|netlify\b[^\r\n;|&]*(?:\bdeploy\b[^\r\n;|&]*--prod\b|--prod\b[^\r\n;|&]*\bdeploy\b)|wrangler\s+deploy|(?:npm|pnpm|yarn|bun|cargo)\s+publish|twine\s+upload|terraform\s+apply|kubectl\s+(?:apply|delete)|fly\s+deploy|railway\s+up|gcloud\s+(?:run|app)\s+deploy|aws\s+s3\s+sync|docker\s+push|helm\s+upgrade)\b') {
        Add-Hit 'publicacao-producao' 'force_ask' 'Publicacao em ambiente real ou alteracao de infraestrutura detectada. Confirme antes de prosseguir (Modulo 12.2).'
    }
    if ($Cmd -match '(?i)\b(?:(?:npm|pnpm|yarn|bun)(?:\s+--prefix\s+(?:"[^"]+"|''[^'']+''|\S+))?\s+(?:install|add|i)|pip3?\s+install|cargo\s+add|go\s+get|winget\s+install|choco\s+install)\b') {
        Add-Hit 'instalar-dependencias' 'force_ask' 'Instalacao de dependencia ou programa detectada. Confirme se deseja autorizar (Modulo 12.2).'
    }
    foreach ($seg in ($Cmd -split '[;\r\n|&]+')) {
        if ($seg -match '(?i)\bopencode\b.*(?:\b(?:run|serve|acp)\b|--auto\b)' -and $seg -notmatch '(?i)delegar-opencode\.ps1') {
            Add-Hit 'opencode-direto' 'force_ask' 'Execucao direta do OpenCode fora do roteiro seguro (delegar-opencode.ps1) detectada. Isso pode pular as travas do MES. Confirme manualmente (Modulo 12.4).'
            break
        }
    }
    $secretVerb = $Cmd -match '(?i)(?:\b(?:Set-Content|Out-File|Add-Content|Copy-Item|Move-Item|Rename-Item|Remove-Item|New-Item|Clear-Content|Get-Content|Select-String|Tee-Object|findstr|more|type|cat|echo|gc|sc|ac|ri|mi|cpi|rni|ni|cp|mv|rm|del|erase)\b|(?:^|\s)>>?\s*)'
    if ($secretVerb -and (($Cmd -match "(?i)$($Rules.envSensitive)") -or ($Cmd -match "(?i)$($Rules.credSensitive)"))) {
        Add-Hit 'segredos-no-terminal' 'force_ask' 'Acesso ou alteracao em arquivo de senhas, chaves ou configuracao critica via terminal detectada. Confirme manualmente (Modulo 12.2).'
    }
    $writeVerb = $Cmd -match '(?i)(?:\b(?:Set-Content|Out-File|Add-Content|Copy-Item|Move-Item|Rename-Item|Remove-Item|New-Item|Clear-Content|Tee-Object|sc|ac|ri|mi|cpi|rni|ni|del|erase|rm|mv|cp|rename|ren)\b|(?:^|\s)>>?\s*)'
    $mesTarget = ($Cmd -match [string]$Rules.mesCommandTargetPattern) -or (($Cwd -match '(?i)\bengenheiro-mes\b') -and ($Cmd -match '(?i)(?:\bhooks\b|\brules\b|\bagents\b|\bskills\b|\btests\b|\bscripts\b|\bopencode\b|plugin\.json|rubrica\.md)'))
    if ($writeVerb -and $mesTarget) {
        Add-Hit 'alterar-trava-mes' 'force_ask' 'Alteracao, movimentacao ou exclusao envolvendo os arquivos de trava, regras ou testes do engenheiro MES detectada. Confirme manualmente (Modulo 12.4).'
    }
}

function Test-McpCall {
    param([string]$Server, [string]$McpTool, [object]$McpArgs, [object]$Rules)
    if ($Server -eq 'supabase-mcp-server') {
        if ($McpTool -in @($Rules.supabaseMutating)) {
            Add-Hit 'mcp-supabase-mutacao' 'force_ask' "Acao sensivel no banco ou projeto Supabase ($McpTool) detectada. Confirme antes de executar (Modulo 12.2)."
        } elseif ($McpTool -eq 'execute_sql') {
            $query = Get-FirstProp $McpArgs @('query', 'sql')
            if ([string]::IsNullOrWhiteSpace($query)) {
                Add-Hit 'mcp-supabase-sql-indefinido' 'force_ask' 'Consulta SQL no Supabase sem texto visivel para checagem. Confirme manualmente (Modulo 12.2).'
            } else {
                $clean = [regex]::Replace([regex]::Replace($query, '(?s)/\*.*?\*/', ' '), '--[^\r\n]*', ' ')
                if ($clean -match [string]$Rules.sqlMutatingPattern) {
                    Add-Hit 'mcp-supabase-sql-mutacao' 'force_ask' 'Comando SQL que altera ou apaga dados/estrutura no Supabase detectado. Confirme backup e aprovacao (Modulo 12.2).'
                }
            }
        }
    } elseif ($Server -eq 'firebase-mcp-server') {
        if ($McpTool -in @($Rules.firebaseMutating)) {
            Add-Hit 'mcp-firebase-mutacao' 'force_ask' "Acao sensivel de publicacao, dados ou contas no Firebase ($McpTool) detectada. Confirme antes de executar (Modulo 12.2)."
        }
    } elseif ($McpTool -match '(?i)(?:^|[_-])(?:delete|drop|destroy|deploy|publish|reset|truncate|migrate|update[_-]?user|pause[_-]?project|confirm[_-]?cost|charge|pay|refund|set[_-]?data)(?:$|[_-])' -or
              $McpTool -match '(?-i:(?:^|[_-])(?:delete|drop|destroy|deploy|publish|reset|truncate|migrate|charge|pay|refund)[A-Z])') {
        Add-Hit 'mcp-generico-risco' 'force_ask' "Ferramenta externa com acao potencialmente destrutiva, de publicacao ou custo ($McpTool) detectada. Confirme antes de executar (Modulo 12.2)."
    }
}

try {
    $rulesPath = Join-Path $PSScriptRoot 'regras-trava.json'
    $rules = Get-Content -LiteralPath $rulesPath -Raw -Encoding UTF8 | ConvertFrom-Json

    # Le os bytes crus do stdin e decodifica como UTF-8, independente da pagina de codigo do console.
    $stdinStream = [Console]::OpenStandardInput()
    $stdinBuffer = New-Object System.IO.MemoryStream
    $stdinStream.CopyTo($stdinBuffer)
    $raw = [System.Text.Encoding]::UTF8.GetString($stdinBuffer.ToArray())
    if ($null -ne $raw) { $raw = $raw.TrimStart([char]0xFEFF) }
    if ([string]::IsNullOrWhiteSpace($raw)) {
        Write-AuditLog 'desconhecido' 'stdin-vazio' 'force_ask'
        Emit-Json @{ decision = 'force_ask'; reason = 'A trava MES recebeu dados vazios ao analisar esta acao. Confirme manualmente antes de continuar (Modulo 12.4).' }
    }

    $payload = $raw | ConvertFrom-Json
    $toolName = if ($payload.toolCall) { [string]$payload.toolCall.name } else { '' }
    $argsObj  = if ($payload.toolCall) { $payload.toolCall.args } else { $null }
    $cwd      = Get-FirstProp $payload @('cwd')
    if ([string]::IsNullOrWhiteSpace($toolName) -or $null -eq $argsObj) {
        Write-AuditLog 'desconhecido' 'schema-inesperado' 'observar'
        Emit-Json @{}
    }

    if ($toolName -eq 'run_command') {
        $cmd = Get-FirstProp $argsObj @('CommandLine')
        if ([string]::IsNullOrWhiteSpace($cmd)) { Write-AuditLog $toolName 'schema-sem-comando' 'observar'; Emit-Json @{} }
        Test-RunCommand -Cmd $cmd -Cwd $cwd -Rules $rules
        Emit-Decision $toolName
    }
    if ($toolName -eq 'edit_file' -or $toolName -eq 'write_file') {
        $targetPath = Get-FirstProp $argsObj @('Path', 'TargetFile', 'filePath')
        if ([string]::IsNullOrWhiteSpace($targetPath)) { Write-AuditLog $toolName 'schema-sem-caminho' 'observar'; Emit-Json @{} }
        if ($targetPath -match "(?i)$($rules.envSensitive)") {
            Add-Hit 'arquivo-segredos-env' 'force_ask' 'Alteracao em arquivo de senhas ou configuracoes sensiveis (.env) detectada. Confirme antes de continuar (Modulo 12.2).'
        }
        if ($targetPath -match "(?i)$($rules.credSensitive)") {
            Add-Hit 'arquivo-credencial-critica' 'force_ask' 'Alteracao em chave, credencial ou configuracao critica detectada. Confirme antes de continuar (Modulo 12.2).'
        }
        if ($targetPath -match [string]$rules.mesProtectedPathPattern) {
            Add-Hit 'proteger-propria-trava' 'force_ask' 'Tentativa de editar manifesto, regras, agentes, guias, testes, roteiro OpenCode ou trava do proprio engenheiro MES. Confirme manualmente (Modulo 12.4).'
        }
        Emit-Decision $toolName
    }
    if ($toolName -eq 'call_mcp_tool') {
        $server = Get-FirstProp $argsObj @('ServerName')
        $mcpTool = Get-FirstProp $argsObj @('ToolName')
        if ([string]::IsNullOrWhiteSpace($server) -or [string]::IsNullOrWhiteSpace($mcpTool)) {
            Write-AuditLog $toolName 'schema-mcp-incompleto' 'observar'; Emit-Json @{}
        }
        Test-McpCall -Server $server -McpTool $mcpTool -McpArgs $argsObj.Arguments -Rules $rules
        Emit-Decision $toolName
    }
    if ($toolName -eq 'invoke_subagent') {
        if ((Get-FirstProp $argsObj @('TypeName')) -eq 'research') {
            Add-Hit 'research-nativo-cota' 'force_ask' 'O leitor nativo research gasta cota do Gemini para explorar pastas. Prefira gerar o mapa (scripts/gerar-mapa-projeto.ps1) e pedir o Pacote de Contexto ao OpenCode (via dev-mes). Confirme se deseja mesmo usar research.'
        }
        Emit-Decision $toolName
    }
    Emit-Json @{}
} catch {
    Write-AuditLog 'erro' 'erro-interno' 'force_ask'
    Emit-Json @{ decision = 'force_ask'; reason = 'A trava MES encontrou um erro interno ao analisar esta acao. Confirme manualmente antes de continuar (Modulo 12.4).' }
}
