# Compara a pasta principal da v1 (ex.: Downloads\engenheiro-mes) com a copia instalada no Antigravity.
# Apenas leitura: nao copia nem apaga arquivos.
# Nao se aplica ao plugin v2 do OpenCode (pasta com package.json + index.js), que e
# sincronizado via git push + "opencode plugin update".

param(
    [string]$PastaPrincipal = (Split-Path -Parent $PSScriptRoot),
    [string]$PastaInstalada = (Join-Path $env:USERPROFILE '.gemini\config\plugins\engenheiro-mes')
)

$ErrorActionPreference = 'Stop'

# Se apontarem a pasta do plugin v2 sem informar -PastaInstalada, avisa e sai sem erro.
if (-not $PSBoundParameters.ContainsKey('PastaInstalada') -and (Test-Path -LiteralPath (Join-Path $PastaPrincipal 'package.json') -PathType Leaf)) {
    $pkg = $null
    try { $pkg = Get-Content -LiteralPath (Join-Path $PastaPrincipal 'package.json') -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $pkg = $null }
    if ($null -ne $pkg -and $pkg.name -eq 'engenheiro-mes' -and ($pkg.PSObject.Properties.Name -contains 'opencode')) {
        Write-Host 'SINCRONIA_NAO_APLICAVEL | pasta e o plugin v2 do OpenCode; sincronize via git push + opencode plugin update'
        exit 0
    }
}

if (-not (Test-Path -LiteralPath $PastaPrincipal)) { throw "Pasta principal nao encontrada: $PastaPrincipal" }
if (-not (Test-Path -LiteralPath $PastaInstalada)) { throw "Pasta instalada nao encontrada: $PastaInstalada" }

function Get-ManifestHashes([string]$Base) {
    Get-ChildItem -LiteralPath $Base -Recurse -File | Where-Object {
        $rel = $_.FullName.Substring($Base.Length + 1)
        $rel -notmatch '(^|[\\/])\.git([\\/]|$)'
    } | ForEach-Object {
        [pscustomobject]@{
            Arquivo = $_.FullName.Substring($Base.Length + 1)
            Hash    = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
        }
    } | Sort-Object Arquivo
}

$a = Get-ManifestHashes $PastaPrincipal
$b = Get-ManifestHashes $PastaInstalada
$diffs = @(Compare-Object -ReferenceObject $a -DifferenceObject $b -Property Arquivo, Hash)

if ($diffs.Count -eq 0) {
    Write-Host "SINCRONIA_OK | arquivos=$($a.Count) | diferencas=0"
    exit 0
} else {
    Write-Host "SINCRONIA_DIVERGENTE | diferencas=$($diffs.Count)"
    $diffs | Format-Table -AutoSize
    exit 1
}
