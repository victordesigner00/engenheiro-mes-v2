# Portao mecanico zero-cota (engenheiro-mes v0.10.2).
# Regras estaticas ficam em pre-validar-regras.ps1. Somente leitura: nao altera nem apaga arquivos.
# ATENCAO: -ComandoTeste deve receber apenas comandos confiaveis/aprovados.

param(
    [Parameter(Mandatory = $true)][string]$Projeto,
    [int]$LimiteLinhas = 300,
    [string]$ComandoTeste = ''
)

$ErrorActionPreference = 'Stop'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $utf8NoBom
. (Join-Path $PSScriptRoot 'pre-validar-regras.ps1')

function Emit-GateResult {
    param([hashtable]$Obj, [int]$ExitCode = 0)
    [Console]::Out.Write(($Obj | ConvertTo-Json -Compress -Depth 6))
    exit $ExitCode
}

if (-not (Test-Path -LiteralPath $Projeto -PathType Container)) {
    Emit-GateResult @{ ok = $false; erro = 'Pasta do projeto nao encontrada.' } 1
}
$projFull = (Resolve-Path -LiteralPath $Projeto).Path.TrimEnd('\')

$erros = New-Object System.Collections.Generic.List[string]
$avisos = New-Object System.Collections.Generic.List[string]
$monolitos = New-Object System.Collections.Generic.List[string]
$indentacaoMista = New-Object System.Collections.Generic.List[string]
$frontApiAlertas = New-Object System.Collections.Generic.List[string]
$segurancaAlertas = New-Object System.Collections.Generic.List[string]

# 1. Coleta arquivos alterados e novos via git direto (sem cmd /c e com -uall)
$isGit = $false
$changedFiles = New-Object System.Collections.Generic.List[string]
$untrackedFiles = New-Object System.Collections.Generic.List[string]
try {
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    $gitCheck = & git -C $projFull rev-parse --is-inside-work-tree 2>$null
    $gitCode = $LASTEXITCODE
    if ($gitCode -eq 0 -and ($gitCheck -join '').Trim() -eq 'true') {
        $isGit = $true
        $rawChanged = & git -C $projFull -c core.quotepath=false status --porcelain -uall 2>$null
        foreach ($line in @($rawChanged)) {
            $s = [string]$line
            if ($s.Length -lt 4) { continue }
            $statusCode = $s.Substring(0, 2)
            $rel = $s.Substring(3).Trim().Trim('"')
            if ($rel -match ' -> ') { $rel = ($rel -split ' -> ')[-1].Trim('"') }
            if ($rel) {
                $changedFiles.Add($rel) | Out-Null
                if ($statusCode -eq '??') { $untrackedFiles.Add($rel) | Out-Null }
            }
        }
    }
    $ErrorActionPreference = $prevEap
} catch { $ErrorActionPreference = 'Stop' }

if (-not $isGit) {
    $avisos.Add('Pasta sem Git: verificacao de alteracoes nao executada.') | Out-Null
}

# 2. Checa arquivos alterados: nome sensivel, sintaxe (.ps1/.json) e regras F1-F4 / S1-S4
$nomeSensivelPadrao = '(?i)(?:^|[\\/])(?:\.env(?:\.(?!example$|sample$|template$)[a-z0-9_.-]+)?|\.envrc|id_rsa|id_ed25519|id_ecdsa|id_dsa|\.npmrc|\.pypirc|\.netrc|\.git-credentials|credentials\.json|service[-_]account[^\\/]*\.json|firebase[-_]adminsdk[^\\/]*\.json|client[-_]secret[^\\/]*\.json)$|\.(?:pem|key|pfx|p12|tfvars(?:\.json)?)$'
$uniques = @($changedFiles | Select-Object -Unique)

foreach ($rel in $uniques) {
    if (Test-SafeRegex $rel $nomeSensivelPadrao) {
        $erros.Add("Arquivo sensivel detectado nas alteracoes: $rel") | Out-Null
    }
    $full = Join-Path $projFull $rel
    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { continue }
    $ext = [System.IO.Path]::GetExtension($full).ToLowerInvariant()

    if ($ext -eq '.ps1') {
        $tokens = $null; $parseErrs = $null
        $null = [System.Management.Automation.Language.Parser]::ParseFile($full, [ref]$tokens, [ref]$parseErrs)
        if ($parseErrs -and $parseErrs.Count -gt 0) {
            $erros.Add("Sintaxe PS1 invalida em ${rel}: $($parseErrs[0].Message)") | Out-Null
        }
    } elseif ($ext -eq '.json') {
        try { $null = Get-Content -LiteralPath $full -Raw -Encoding UTF8 | ConvertFrom-Json }
        catch { $erros.Add("JSON invalido em ${rel}: $($_.Exception.Message)") | Out-Null }
    }

    if ($ext -in @('.ps1','.js','.mjs','.ts','.tsx','.jsx','.vue','.svelte','.py','.cs','.go','.java','.php','.rb','.css','.html')) {
        $linhas = @(Get-Content -LiteralPath $full -Encoding UTF8 -ErrorAction SilentlyContinue)
        $chk = Invoke-CodeQualityChecks -Rel $rel -Ext $ext -Lines $linhas -LimiteLinhas $LimiteLinhas
        foreach ($x in $chk.Erros) { $erros.Add($x) | Out-Null }
        foreach ($x in $chk.Avisos) { $avisos.Add($x) | Out-Null }
        foreach ($x in $chk.Monolitos) { $monolitos.Add($x) | Out-Null }
        foreach ($x in $chk.Indentacao) { $indentacaoMista.Add($x) | Out-Null }
        foreach ($x in $chk.FrontAlerts) { $frontApiAlertas.Add($x) | Out-Null }
        foreach ($x in $chk.SecAlerts) { $segurancaAlertas.Add($x) | Out-Null }
    }
}

# 3. Procura segredos/chaves em unstaged, staged e arquivos novos (ate 512 KB)
$segredoPadrao = '(?i)(?:api[_-]?key|secret|password|private[_-]?key|access[_-]?token|auth[_-]?token)\s*[:=]\s*["'']?[A-Za-z0-9_\-\.\/+=]{16,}["'']?|\bsk-(?:proj-|ant-|live_|test_)?[A-Za-z0-9_-]{18,}|\bsk_(?:live|test)_[A-Za-z0-9]{16,}|\bgh[pousr]_[A-Za-z0-9]{20,}|\bxox[baprs]-[A-Za-z0-9-]{16,}|\bAIza[0-9A-Za-z_-]{20,}|\bAKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----'
$segredosAchados = 0
if ($isGit) {
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    $diffUnstaged = & git -C $projFull diff -U0 2>$null
    $diffStaged = & git -C $projFull diff --cached -U0 2>$null
    $ErrorActionPreference = $prevEap
    foreach ($dLine in (@($diffUnstaged) + @($diffStaged))) {
        if (([string]$dLine) -match '^\+[^+]' -and (Test-SafeRegex ([string]$dLine) $segredoPadrao)) { $segredosAchados++ }
    }
    foreach ($uRel in @($untrackedFiles | Select-Object -Unique)) {
        $uFull = Join-Path $projFull $uRel
        if (-not (Test-Path -LiteralPath $uFull -PathType Leaf)) { continue }
        $fi = Get-Item -LiteralPath $uFull -ErrorAction SilentlyContinue
        if (-not $fi -or $fi.Length -gt 524288) { continue }
        foreach ($uLine in @(Get-Content -LiteralPath $uFull -Encoding UTF8 -ErrorAction SilentlyContinue)) {
            if (Test-SafeRegex ([string]$uLine) $segredoPadrao) { $segredosAchados++ }
        }
    }
    if ($segredosAchados -gt 0) {
        $erros.Add("Possivel segredo/chave detectado em $segredosAchados linha(s) adicionada(s)/nova(s).") | Out-Null
    }
}

# 4. Comando de teste opcional (em processo filho)
$testeExecutado = $false; $testeOk = $null
if (-not [string]::IsNullOrWhiteSpace($ComandoTeste)) {
    $testeExecutado = $true; $testeExcecao = $false
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        $null = cmd /c "cd /d `"$projFull`" && $ComandoTeste 2>&1"
        $testeOk = ($LASTEXITCODE -eq 0)
    } catch {
        $testeOk = $false; $testeExcecao = $true
        $erros.Add("Erro ao rodar ComandoTeste: $($_.Exception.Message)") | Out-Null
    } finally { $ErrorActionPreference = $prevEap }
    if (-not $testeOk -and -not $testeExcecao) {
        $erros.Add('ComandoTeste retornou codigo de falha.') | Out-Null
    }
}

$ok = ($erros.Count -eq 0)
$res = @{
    ok = $ok; gitDetectado = $isGit; arquivosAlterados = $uniques.Count
    monolitos = $monolitos.ToArray(); indentacaoMista = $indentacaoMista.ToArray()
    frontApiAlertas = $frontApiAlertas.ToArray(); segurancaAlertas = $segurancaAlertas.ToArray()
    segredosAchados = $segredosAchados; testeExecutado = $testeExecutado; testeOk = $testeOk
    erros = $erros.ToArray(); avisos = $avisos.ToArray()
}
if ($ok) { Emit-GateResult $res 0 } else { Emit-GateResult $res 1 }
