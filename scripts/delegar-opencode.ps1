# Delegacao segura para OpenCode com perfis, sessoes continuas, onda completa, gatilho por silencio e fallback — engenheiro-mes v0.10.2.
# Funcoes de bloqueio, limpeza, classificacao de erro e log ficam em opencode-seguranca.ps1.
# Plataforma: Windows PowerShell.

param(
    [Parameter(Mandatory = $true)][string]$Projeto,
    [Parameter(Mandatory = $true)][string]$Tarefa,
    [string]$FilaPath = '',
    [int]$TimeoutSegundos = 0,
    [int]$SilencioSegundos = 0,
    [string]$SessionId = '',
    [ValidateSet('', 'rapido', 'codigo', 'raciocinio')][string]$Perfil = '',
    [switch]$SimularBloqueioPrimeiro,
    [switch]$SomenteLeituraSemGit,
    [switch]$OndaCompleta
)

$ErrorActionPreference = 'Stop'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $utf8NoBom
. (Join-Path $PSScriptRoot 'opencode-seguranca.ps1')

function Emit-Result {
    param([hashtable]$Obj, [int]$ExitCode = 0)
    [Console]::Out.Write(($Obj | ConvertTo-Json -Compress -Depth 6))
    exit $ExitCode
}

if (-not (Test-Path -LiteralPath $Projeto -PathType Container)) {
    Emit-Result @{ ok = $false; fallbackGemini = $false; erro = 'Pasta do projeto nao encontrada.' } 1
}
$projFull = (Resolve-Path -LiteralPath $Projeto).Path.TrimEnd('\')
$userHome = $env:USERPROFILE.TrimEnd('\')
if ($projFull -match '^[a-zA-Z]:$' -or $projFull -eq $userHome -or $projFull -match '(?i)(\\\.gemini(\\|$)|\\engenheiro-mes(\\|$))') {
    Emit-Result @{ ok = $false; fallbackGemini = $false; erro = 'Pasta bloqueada por seguranca (raiz, usuario, .gemini ou proprio plugin).' } 1
}

if ($OndaCompleta -and $SomenteLeituraSemGit) {
    Emit-Result @{ ok = $false; fallbackGemini = $false; erro = 'Nao combine -OndaCompleta com -SomenteLeituraSemGit.' } 1
}

if (-not [string]::IsNullOrWhiteSpace($SessionId) -and $SessionId -notmatch '\A[a-zA-Z0-9_-]{4,80}\z') {
    Emit-Result @{ ok = $false; fallbackGemini = $false; erro = 'SessionId invalido (use apenas letras, numeros, _ ou -).' } 1
}

if ([string]::IsNullOrWhiteSpace($FilaPath)) {
    $FilaPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'opencode\fila-modelos.json'
}
if (-not (Test-Path -LiteralPath $FilaPath -PathType Leaf)) {
    Emit-Result @{ ok = $false; fallbackGemini = $false; erro = 'Arquivo de fila de modelos nao encontrado.' } 1
}

$filaCfg = Get-Content -LiteralPath $FilaPath -Raw -Encoding UTF8 | ConvertFrom-Json
$idleLimit = if ($SilencioSegundos -gt 0) { $SilencioSegundos } elseif ($filaCfg.PSObject.Properties['silencioSegundos'] -and [int]$filaCfg.silencioSegundos -gt 0) { [int]$filaCfg.silencioSegundos } else { 45 }
$maxTotal = if ($TimeoutSegundos -gt 0) { $TimeoutSegundos }
    elseif ($OndaCompleta -and $filaCfg.PSObject.Properties['tetoSegundosOndaCompleta'] -and [int]$filaCfg.tetoSegundosOndaCompleta -gt 0) { [int]$filaCfg.tetoSegundosOndaCompleta }
    elseif ($OndaCompleta) { 300 }
    elseif ($filaCfg.PSObject.Properties['tetoSegundosLeitura'] -and [int]$filaCfg.tetoSegundosLeitura -gt 0) { [int]$filaCfg.tetoSegundosLeitura }
    elseif ($filaCfg.timeoutSegundosPorTentativa -and [int]$filaCfg.timeoutSegundosPorTentativa -gt 0) { [int]$filaCfg.timeoutSegundosPorTentativa }
    else { 180 }
$filaBase = @($filaCfg.fila)
if ($filaBase.Count -eq 0) {
    Emit-Result @{ ok = $false; fallbackGemini = [bool]$filaCfg.fallbackFinalGemini; erro = 'Fila de modelos vazia.' } 1
}

$porId = @{}
foreach ($item in $filaBase) { $porId[[string]$item.id] = $item }

$perfilEfetivo = if (-not [string]::IsNullOrWhiteSpace($Perfil)) { $Perfil } elseif ($OndaCompleta) { 'codigo' } else { 'padrao' }
if ($perfilEfetivo -ne 'padrao' -and $filaCfg.PSObject.Properties['perfis'] -and $filaCfg.perfis.PSObject.Properties[$perfilEfetivo]) {
    $fila = @()
    foreach ($modelKey in @($filaCfg.perfis.$perfilEfetivo)) {
        if ($porId.ContainsKey([string]$modelKey)) { $fila += $porId[[string]$modelKey] }
    }
    if ($fila.Count -eq 0) { $fila = $filaBase }
} else {
    $fila = $filaBase
}

foreach ($item in $fila) {
    $id = [string]$item.id
    $allowPaid = ($item.PSObject.Properties.Name -contains 'allowPaid') -and [bool]$item.allowPaid
    if (-not $allowPaid -and $id -notmatch '(?i)(:free|-free|/free)$') {
        Emit-Result @{ ok = $false; fallbackGemini = $false; erro = "Modelo nao marcado como gratuito na fila: $id" } 1
    }
}

$isGit = $false
try {
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    $gitOut = cmd /c "git -C `"$projFull`" rev-parse --is-inside-work-tree 2> NUL"
    $gitCode = $LASTEXITCODE
    $ErrorActionPreference = $prevEap
    $isGit = ($gitCode -eq 0 -and ($gitOut -join '').Trim() -eq 'true')
} catch { $isGit = $false }

if (-not $isGit -and -not $SomenteLeituraSemGit) {
    Emit-Result @{
        ok = $false; fallbackGemini = $true
        erro = 'O projeto nao usa controle de versoes Git. Use copia isolada (ou -SomenteLeituraSemGit para leitura).'
    } 1
}

$prevConfigContent = $env:OPENCODE_CONFIG_CONTENT
$env:OPENCODE_CONFIG_CONTENT = New-OpenCodeLockedConfig -ReadOnlyMode:$SomenteLeituraSemGit

$tentativas = New-Object System.Collections.Generic.List[object]
$workBase = Join-Path $env:TEMP ('mes-oc-run-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $workBase -Force | Out-Null
$taskFile = Join-Path $workBase 'tarefa.txt'
[System.IO.File]::WriteAllText($taskFile, $Tarefa, $utf8NoBom)

$winnerWorktree = ''; $winnerModel = ''; $winnerOutput = ''; $winnerSessionId = $SessionId

try {
    $idx = 0
    foreach ($item in $fila) {
        $idx++
        $modelId = [string]$item.id
        $sw = [System.Diagnostics.Stopwatch]::StartNew()

        if ($SimularBloqueioPrimeiro -and $idx -eq 1) {
            $sw.Stop()
            Write-DelegateLog $modelId 'falha-retry' 'simulacao-limite' ([int]$sw.ElapsedMilliseconds)
            $tentativas.Add([pscustomobject]@{ modelo = $modelId; status = 'troca-automatica'; motivo = 'simulacao-limite'; ms = [int]$sw.ElapsedMilliseconds }) | Out-Null
            continue
        }

        $runDir = $projFull; $createdWt = ''
        if ($isGit -and -not $SomenteLeituraSemGit) {
            $createdWt = Join-Path $workBase "wt-$idx"
            $prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
            cmd /c "git -C `"$projFull`" worktree add --detach `"$createdWt`" HEAD > NUL 2>&1"
            $wtExit = $LASTEXITCODE
            $ErrorActionPreference = $prevEap
            if ($wtExit -ne 0) {
                $sw.Stop()
                Emit-Result @{ ok = $false; fallbackGemini = $true; erro = 'Nao foi possivel criar copia isolada (git worktree).'; tentativas = $tentativas.ToArray() } 1
            }
            $runDir = $createdWt
        }

        $outFile = Join-Path $workBase "run-$idx.out"
        $errFile = Join-Path $workBase "run-$idx.err"
        $promptArg = if ($SomenteLeituraSemGit) {
            'Apenas responda a tarefa descrita no arquivo anexado, sem criar, editar nem apagar arquivos.'
        } elseif ($OndaCompleta) {
            'Execute a onda completa em copia isolada conforme o arquivo anexado: leia os arquivos necessarios, siga a mesma indentacao do projeto (sem misturar tab e espaco), modularize em funcoes pequenas (1 responsabilidade por funcao, sem arquivo gigante), evite over-engineering (sem codigo para o futuro, sem abstracao prematura, reuse antes de criar), mantenha o front-end APENAS visual (regras de negocio, calculos, permissoes e acesso a banco ficam na camada de API/servidor, salvo pagina 100% estatica), proteja contra XSS/SQL Injection/CORS aberto/segredos, rode os testes relevantes, corrija ate 2 vezes se falhar e NAO toque em .env, senhas, chaves, banco real nem publicacao. Ao final devolva apenas: (1) resumo curto do que mudou, (2) git diff --stat, (3) resultado real dos testes, (4) riscos ou pontos de atencao e (5) sugestao de mensagem de commit em portugues.'
        } else {
            'Execute apenas a tarefa descrita no arquivo anexado. Nao toque em senhas, .env, banco de dados, publicacao nem comandos destrutivos. Ao concluir, resuma objetivamente o que foi feito.'
        }

        $sessionFlag = if (-not [string]::IsNullOrWhiteSpace($SessionId)) { "--session $SessionId " } else { '' }
        $cmdLine = "opencode run --archived --format json $sessionFlag--model $modelId -f `"$taskFile`" `"$promptArg`" < NUL"
        $p = Start-Process -FilePath 'cmd.exe' -ArgumentList '/c', $cmdLine -WorkingDirectory $runDir `
            -RedirectStandardOutput $outFile -RedirectStandardError $errFile -NoNewWindow -PassThru
        $waitMotivo = Wait-OpenCodeWithActivity -Process $p -OutFile $outFile -ErrFile $errFile -IdleSeconds $idleLimit -MaxTotalSeconds $maxTotal
        $sw.Stop()

        if ($waitMotivo) {
            Stop-ProcessTree $p.Id
            Remove-TempWorktree $projFull $createdWt
            Write-DelegateLog $modelId 'falha-retry' $waitMotivo ([int]$sw.ElapsedMilliseconds)
            $tentativas.Add([pscustomobject]@{ modelo = $modelId; status = 'troca-automatica'; motivo = $waitMotivo; ms = [int]$sw.ElapsedMilliseconds }) | Out-Null
            continue
        }

        $outRaw = if (Test-Path -LiteralPath $outFile) { [string](Get-Content -LiteralPath $outFile -Raw -Encoding UTF8 -ErrorAction SilentlyContinue) } else { '' }
        $errText = if (Test-Path -LiteralPath $errFile) { [string](Get-Content -LiteralPath $errFile -Raw -Encoding UTF8 -ErrorAction SilentlyContinue) } else { '' }
        $parsedOut = Read-OpenCodeJsonOutput -RawOut $outRaw
        $outText = $parsedOut.Text
        $errCombined = if ($parsedOut.ErrorText) { "$errText`n$($parsedOut.ErrorText)" } else { $errText }
        if ($parsedOut.SessionId) { $winnerSessionId = $parsedOut.SessionId }

        if (("$errCombined`n$outRaw" -match '(?i)permission denied') -and [string]::IsNullOrWhiteSpace($outText)) {
            Remove-TempWorktree $projFull $createdWt
            Write-DelegateLog $modelId 'bloqueado' 'permissao-negada' ([int]$sw.ElapsedMilliseconds)
            $tentativas.Add([pscustomobject]@{ modelo = $modelId; status = 'parado'; motivo = 'permissao-negada'; ms = [int]$sw.ElapsedMilliseconds }) | Out-Null
            Emit-Result @{ ok = $false; fallbackGemini = $false; motivoParada = 'permissao-negada'; erro = 'Interrompido por permissao negada no OpenCode.'; tentativas = $tentativas.ToArray() } 1
        }

        $hasJsonErr = -not [string]::IsNullOrWhiteSpace($parsedOut.ErrorText)
        $retryReason = Get-OpenCodeRetryReason -OutText $outText -ErrText $errCombined -HasJsonError:$hasJsonErr
        if ($retryReason) {
            Remove-TempWorktree $projFull $createdWt
            Write-DelegateLog $modelId 'falha-retry' $retryReason ([int]$sw.ElapsedMilliseconds)
            $tentativas.Add([pscustomobject]@{ modelo = $modelId; status = 'troca-automatica'; motivo = $retryReason; ms = [int]$sw.ElapsedMilliseconds }) | Out-Null
            continue
        }

        Write-DelegateLog $modelId 'sucesso' 'ok' ([int]$sw.ElapsedMilliseconds)
        $tentativas.Add([pscustomobject]@{ modelo = $modelId; status = 'sucesso'; motivo = 'ok'; ms = [int]$sw.ElapsedMilliseconds }) | Out-Null
        $winnerModel = $modelId; $winnerWorktree = $createdWt; $winnerOutput = $outText
        break
    }

    if ($winnerModel) {
        if ($winnerOutput.Length -gt 4000) { $winnerOutput = $winnerOutput.Substring(0, 4000) + "`n...[truncado]" }
        Emit-Result @{ ok = $true; fallbackGemini = $false; perfil = $perfilEfetivo; modeloUsado = $winnerModel; sessionId = $winnerSessionId; worktree = $winnerWorktree; tentativas = $tentativas.ToArray(); resumo = $winnerOutput } 0
    }
    Emit-Result @{ ok = $false; fallbackGemini = [bool]$filaCfg.fallbackFinalGemini; perfil = $perfilEfetivo; erro = 'Todos os modelos da fila falharam ou expiraram. Retornar ao dev-mes no Gemini.'; tentativas = $tentativas.ToArray() } 1
} finally {
    if ($null -eq $prevConfigContent) { Remove-Item Env:OPENCODE_CONFIG_CONTENT -ErrorAction SilentlyContinue }
    else { $env:OPENCODE_CONFIG_CONTENT = $prevConfigContent }
    if ([string]::IsNullOrWhiteSpace($winnerWorktree)) {
        if (Test-Path -LiteralPath $workBase) { Remove-Item -LiteralPath $workBase -Recurse -Force -ErrorAction SilentlyContinue }
    } else {
        Remove-Item -LiteralPath $taskFile -Force -ErrorAction SilentlyContinue
        Get-ChildItem -LiteralPath $workBase -Filter 'run-*' -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    }
}
