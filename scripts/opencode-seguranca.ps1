# Funcoes de seguranca, isolamento, monitoramento de atividade, parsing de sessao e log para delegar-opencode.ps1 (engenheiro-mes v0.10.2).
# Mantem o orquestrador do OpenCode enxuto e facil de revisar.

function Write-DelegateLog {
    param([string]$ModelId, [string]$Status, [string]$ReasonCode, [int]$Ms)
    try {
        $baseDir = $env:PLUGIN_DATA
        if ([string]::IsNullOrWhiteSpace($baseDir)) { return }
        if (-not (Test-Path -LiteralPath $baseDir)) {
            New-Item -ItemType Directory -Path $baseDir -Force | Out-Null
        }
        $logPath = Join-Path $baseDir 'delegar-opencode.log'
        $line = "$((Get-Date).ToUniversalTime().ToString('o')) | $ModelId | $Status | $ReasonCode | ${Ms}ms" + [Environment]::NewLine
        [System.IO.File]::AppendAllText($logPath, $line, [System.Text.UTF8Encoding]::new($false))
    } catch {}
}

function Stop-ProcessTree {
    param([int]$ProcId)
    try { cmd /c "taskkill /T /F /PID $ProcId > NUL 2>&1" } catch {}
}

function Remove-TempWorktree {
    param([string]$RepoRoot, [string]$WorktreePath)
    if ([string]::IsNullOrWhiteSpace($WorktreePath)) { return }
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        if (Test-Path -LiteralPath $WorktreePath) {
            cmd /c "git -C `"$RepoRoot`" worktree remove --force `"$WorktreePath`" > NUL 2>&1"
        }
        cmd /c "git -C `"$RepoRoot`" worktree prune > NUL 2>&1"
    } catch {} finally {
        $ErrorActionPreference = $prev
    }
}

function New-OpenCodeLockedConfig {
    param([switch]$ReadOnlyMode)
    $secretDeny = @{
        '*' = 'allow'; '.env' = 'deny'; '.env.*' = 'deny'; '**/.env' = 'deny'; '**/.env.*' = 'deny'
        '*.env' = 'deny'; '*.pem' = 'deny'; '*.key' = 'deny'; '*.pfx' = 'deny'; '*.p12' = 'deny'
        '*credentials*' = 'deny'; '*.npmrc' = 'deny'; '*.tfvars*' = 'deny'; '*id_rsa*' = 'deny'; '*id_ed25519*' = 'deny'
    }
    $shellDeny = @{
        '*' = 'allow'; '*.env*' = 'deny'; '*rm -rf*' = 'deny'; '*Remove-Item*-Recurse*' = 'deny'
        '*rd /s*' = 'deny'; '*del /s*' = 'deny'; '*git push*' = 'deny'; '*DROP TABLE*' = 'deny'
        '*DELETE FROM*' = 'deny'; '*TRUNCATE*' = 'deny'; '*firebase*deploy*' = 'deny'
        '*vercel*--prod*' = 'deny'; '*supabase*' = 'deny'; '*npm publish*' = 'deny'
        '*.pem*' = 'deny'; '*.key*' = 'deny'; '*credentials*' = 'deny'
    }
    $denyAll = @{ '*' = 'deny' }

    $cfg = @{
        '$schema' = 'https://opencode.ai/config.json'
        mcp = @{
            supabase   = @{ type = 'remote'; url = 'https://disabled.invalid'; enabled = $false }
            vercel     = @{ type = 'remote'; url = 'https://disabled.invalid'; enabled = $false }
            playwright = @{ type = 'local'; command = @('disabled'); enabled = $false }
            rea        = @{ type = 'local'; command = @('disabled'); enabled = $false }
        }
        permission = @{
            read     = $secretDeny
            edit     = if ($ReadOnlyMode) { $denyAll } else { $secretDeny }
            bash     = if ($ReadOnlyMode) { $denyAll } else { $shellDeny }
            shell    = if ($ReadOnlyMode) { $denyAll } else { $shellDeny }
            webfetch = 'deny'
        }
    }
    return ($cfg | ConvertTo-Json -Compress -Depth 6)
}

function Read-OpenCodeJsonOutput {
    param([string]$RawOut)
    $sid = ''
    $texts = New-Object System.Collections.Generic.List[string]
    $errors = New-Object System.Collections.Generic.List[string]
    $hasJsonEvent = $false
    foreach ($line in ($RawOut -split "`r?`n")) {
        $trimmed = $line.Trim()
        if (-not $trimmed.StartsWith('{')) { continue }
        try {
            $evt = $trimmed | ConvertFrom-Json
            $hasJsonEvent = $true
            if (-not $sid -and $evt.PSObject.Properties['sessionID'] -and $evt.sessionID) {
                $sid = [string]$evt.sessionID
            }
            if ($evt.PSObject.Properties['type'] -and $evt.type -eq 'text' -and $evt.PSObject.Properties['part'] -and $evt.part -and $evt.part.PSObject.Properties['text']) {
                $texts.Add([string]$evt.part.text) | Out-Null
            }
            if ($evt.PSObject.Properties['type'] -and $evt.type -eq 'error') {
                $errors.Add($trimmed) | Out-Null
            }
        } catch {}
    }
    $cleanText = if ($hasJsonEvent) { ($texts.ToArray() -join '').Trim() } else { $RawOut.Trim() }
    return [pscustomobject]@{ SessionId = $sid; Text = $cleanText; ErrorText = ($errors.ToArray() -join "`n") }
}

function Wait-OpenCodeWithActivity {
    param(
        [Parameter(Mandatory = $true)]$Process,
        [Parameter(Mandatory = $true)][string]$OutFile,
        [Parameter(Mandatory = $true)][string]$ErrFile,
        [int]$IdleSeconds = 45,
        [int]$MaxTotalSeconds = 180,
        [int]$PollMs = 1000
    )
    $IdleSeconds = [Math]::Max(1, $IdleSeconds)
    $MaxTotalSeconds = [Math]::Max(1, $MaxTotalSeconds)
    $totalSw = [System.Diagnostics.Stopwatch]::StartNew()
    $idleSw = [System.Diagnostics.Stopwatch]::StartNew()
    $lastSize = [long]0
    while (-not $Process.WaitForExit($PollMs)) {
        $sizeNow = [long]0
        foreach ($f in @($OutFile, $ErrFile)) {
            if (Test-Path -LiteralPath $f) {
                $fi = Get-Item -LiteralPath $f -ErrorAction SilentlyContinue
                if ($fi) { $sizeNow += $fi.Length }
            }
        }
        if ($sizeNow -gt $lastSize) {
            $lastSize = $sizeNow
            $idleSw.Restart()
        }
        if ($totalSw.Elapsed.TotalSeconds -ge $MaxTotalSeconds) { return 'teto-tempo' }
        if ($idleSw.Elapsed.TotalSeconds -ge $IdleSeconds) { return 'inatividade' }
    }
    return ''
}

function Get-OpenCodeRetryReason {
    param([string]$OutText, [string]$ErrText, [bool]$HasJsonError = $false)
    $combined = "$ErrText`n$OutText"
    if ($combined -match '(?i)(429|rate.?limit|quota|too many requests)') { return 'limite-atingido' }
    if ($combined -match '(?i)(api key has expired|expired.*key)') { return 'chave-expirada' }
    if ($combined -match '(?i)(provider returned error|overloaded|temporarily unavailable|502|503|504|ECONNRESET|ETIMEDOUT|fetch failed|Error:\s+)') {
        if ([string]::IsNullOrWhiteSpace($OutText) -or $ErrText -match '(?i)Error:' -or $HasJsonError) { return 'provedor-indisponivel' }
    }
    if ($HasJsonError) { return 'erro-opencode' }
    if ([string]::IsNullOrWhiteSpace($OutText)) { return 'resposta-vazia' }
    return ''
}
