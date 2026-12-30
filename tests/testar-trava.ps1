# Suite automatizada de testes para a trava de seguranca do engenheiro-mes.
# Le os cenarios de casos-trava.json (evitando literais perigosos no comando).

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$casesPath = Join-Path $PSScriptRoot 'casos-trava.json'
$hookCfgPath = Join-Path $root 'hooks.json'

$cases = Get-Content -LiteralPath $casesPath -Raw -Encoding UTF8 | ConvertFrom-Json
$hookCfg = Get-Content -LiteralPath $hookCfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
$hookCmd = $hookCfg.'mes-safety-gate'.PreToolUse[0].hooks[0].command

$tmpLogDir = Join-Path $env:TEMP ('mes-hook-test-' + [guid]::NewGuid().ToString('N'))
$prevPluginData = $env:PLUGIN_DATA
$env:PLUGIN_DATA = $tmpLogDir

$failures = 0
$maxMs = 0

try {
    foreach ($c in $cases) {
        $inputText = if ($c.PSObject.Properties.Name -contains 'raw') {
            [string]$c.raw
        } else {
            $c.payload | ConvertTo-Json -Compress -Depth 8
        }
        if (($c.PSObject.Properties.Name -contains 'withBom') -and $c.withBom) {
            $inputText = ([char]0xFEFF) + $inputText
        }

        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = 'cmd.exe'
        $psi.Arguments = "/c $hookCmd"
        $psi.WorkingDirectory = $root
        $psi.RedirectStandardInput = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.UseShellExecute = $false
        $psi.StandardOutputEncoding = [System.Text.UTF8Encoding]::new($false)

        $p = [System.Diagnostics.Process]::Start($psi)
        # Grava bytes UTF-8 crus (incluindo o BOM, quando presente) para nao depender
        # de Console.InputEncoding/StandardInputEncoding (no Windows PowerShell 5.1 o
        # StreamWriter usaria a pagina OEM, ex.: ibm850, e corromperia o BOM).
        $inputBytes = [System.Text.Encoding]::UTF8.GetBytes($inputText)
        $p.StandardInput.BaseStream.Write($inputBytes, 0, $inputBytes.Length)
        $p.StandardInput.BaseStream.Flush()
        $p.StandardInput.Close()
        $out = $p.StandardOutput.ReadToEnd()
        $err = $p.StandardError.ReadToEnd()
        $exited = $p.WaitForExit(10000)
        $sw.Stop()
        if ($sw.ElapsedMilliseconds -gt $maxMs) { $maxMs = $sw.ElapsedMilliseconds }

        if (-not $exited) {
            try { $p.Kill() } catch {}
            Write-Host "FAIL [$($c.label)] timeout"
            $failures++
            continue
        }

        $hasBom = ($out.Length -gt 0 -and [int]$out[0] -eq 0xFEFF)
        if ($p.ExitCode -ne 0 -or $hasBom -or -not [string]::IsNullOrWhiteSpace($err)) {
            Write-Host "FAIL [$($c.label)] exit=$($p.ExitCode) bom=$hasBom err=$err out=$out"
            $failures++
            continue
        }

        $parsed = $out | ConvertFrom-Json
        $actual = if ($parsed.PSObject.Properties.Name -contains 'decision') { [string]$parsed.decision } else { '' }
        if ($actual -ne [string]$c.expect) {
            Write-Host "FAIL [$($c.label)] expected='$($c.expect)' actual='$actual' out=$out"
            $failures++
            continue
        }

        if (($c.PSObject.Properties.Name -contains 'forbidReason') -and $c.forbidReason) {
            $reason = [string]$parsed.reason
            if ($reason -match [regex]::Escape([string]$c.forbidReason)) {
                Write-Host "FAIL [$($c.label)] reason contem trecho proibido '$($c.forbidReason)': $reason"
                $failures++
            }
        }
    }

    # Verifica log sem BOM, sem segredos/queries/comandos, com erros/schema/multi-regra (sem depender da ordem)
    $logPath = Join-Path $tmpLogDir 'trava-seguranca.log'
    if (-not (Test-Path -LiteralPath $logPath)) { throw 'Log de auditoria nao foi criado.' }
    $logBytes = [System.IO.File]::ReadAllBytes($logPath)
    if ($logBytes.Length -ge 3 -and $logBytes[0] -eq 0xEF -and $logBytes[1] -eq 0xBB -and $logBytes[2] -eq 0xBF) {
        throw 'Log de auditoria contem BOM UTF-8.'
    }
    $logText = [System.Text.Encoding]::UTF8.GetString($logBytes)
    $forbidden = @('DROP TABLE', 'SELECT 1', 'TOKEN=abc', 'prod.env', 'express', 'requests', 'feature/old', 'prod.tfvars.json')
    foreach ($f in $forbidden) {
        if ($logText -match [regex]::Escape($f)) { throw "Log vazou dado sensivel: $f" }
    }
    if ($logText -notmatch 'erro-interno') { throw 'Log nao registrou erro-interno.' }
    if ($logText -notmatch 'stdin-vazio') { throw 'Log nao registrou stdin-vazio.' }
    if ($logText -notmatch 'schema-inesperado') { throw 'Log nao registrou schema-inesperado.' }
    $hasMulti = @(Get-Content -LiteralPath $logPath -Encoding UTF8 | Where-Object {
        ($_ -match 'exclusao-recursiva') -and ($_ -match 'alterar-trava-mes')
    }).Count -gt 0
    if (-not $hasMulti) { throw 'Log nao agregou multiplas regras.' }

    Write-Host "TESTES_CONCLUIDOS | total=$($cases.Count) | falhas=$failures | latencia_max_ms=$maxMs | log_sem_segredos=True | log_sem_bom=True"
    if ($failures -gt 0) { exit 1 }
} finally {
    $env:PLUGIN_DATA = $prevPluginData
    if (Test-Path -LiteralPath $tmpLogDir) {
        Remove-Item -LiteralPath $tmpLogDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
