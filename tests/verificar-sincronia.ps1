# Compara a pasta principal (ex.: Downloads\engenheiro-mes) com a copia instalada no Antigravity.
# Apenas leitura: nao copia nem apaga arquivos.

param(
    [string]$PastaPrincipal = (Split-Path -Parent $PSScriptRoot),
    [string]$PastaInstalada = (Join-Path $env:USERPROFILE '.gemini\config\plugins\engenheiro-mes')
)

$ErrorActionPreference = 'Stop'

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
