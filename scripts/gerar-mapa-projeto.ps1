# Gera um mapa enxuto e SEMPRE ATUALIZADO das pastas/arquivos de um projeto.
# Somente leitura, zero cota de IA, ignora pastas pesadas de dependencias/build.
# Plataforma: Windows PowerShell.

param(
    [Parameter(Mandatory = $true)][string]$Projeto,
    [int]$MaxProfundidade = 3,
    [int]$MaxLinhas = 120
)

$ErrorActionPreference = 'Stop'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $utf8NoBom

if (-not (Test-Path -LiteralPath $Projeto -PathType Container)) {
    [Console]::Error.WriteLine('Pasta do projeto nao encontrada.')
    exit 1
}

$root = (Resolve-Path -LiteralPath $Projeto).Path.TrimEnd('\')
$userHome = $env:USERPROFILE.TrimEnd('\')
if ($root -match '^[a-zA-Z]:$' -or $root -eq $userHome -or $root -match '(?i)\\\.gemini(\\|$)') {
    [Console]::Error.WriteLine('Pasta bloqueada por seguranca (raiz, usuario ou .gemini).')
    exit 1
}

$ignoreDirs = @(
    'node_modules', '.git', '.next', '.nuxt', 'dist', 'build', 'out',
    '.turbo', '.cache', 'coverage', '__pycache__', '.venv', 'venv',
    'target', 'bin', 'obj', '.svelte-kit', '.parcel-cache'
)

$markers = @('package.json', 'tsconfig.json', 'pyproject.toml', 'requirements.txt', 'Cargo.toml', 'go.mod', 'README.md', 'docker-compose.yml', 'Dockerfile', 'supabase', 'prisma')
$foundMarkers = @($markers | Where-Object { Test-Path -LiteralPath (Join-Path $root $_) })

$lines = New-Object System.Collections.Generic.List[string]
$lines.Add("MAPA: $root (profundidade max: $MaxProfundidade)") | Out-Null
if ($foundMarkers.Count -gt 0) {
    $lines.Add("MARCADORES: $($foundMarkers -join ', ')") | Out-Null
}

function Walk-Dir {
    param([string]$Dir, [int]$Depth, [string]$Indent)
    if ($lines.Count -ge $MaxLinhas -or $Depth -gt $MaxProfundidade) { return }

    $items = @(Get-ChildItem -LiteralPath $Dir -Force -ErrorAction SilentlyContinue | Sort-Object @{ Expression = { -not $_.PSIsContainer } }, Name)
    foreach ($item in $items) {
        if ($lines.Count -ge $MaxLinhas) { break }
        if ($item.PSIsContainer) {
            if ($item.Name -in $ignoreDirs) { continue }
            $lines.Add("$Indent$($item.Name)/") | Out-Null
            if ($Depth -lt $MaxProfundidade) {
                Walk-Dir -Dir $item.FullName -Depth ($Depth + 1) -Indent ($Indent + '  ')
            }
        } else {
            # Marca arquivos sensiveis sem ler conteudo.
            if ($item.Name -match '(?i)(^\.env($|\.(?!example$|sample$|template$))|\.(pem|key|pfx|p12)$)') {
                $lines.Add("$Indent$($item.Name) [protegido]") | Out-Null
            } else {
                $lines.Add("$Indent$($item.Name)") | Out-Null
            }
        }
    }
}

Walk-Dir -Dir $root -Depth 1 -Indent ''
if ($lines.Count -ge $MaxLinhas) {
    $lines.Add("... [truncado em $MaxLinhas linhas; use -MaxProfundidade ou aponte uma subpasta especifica]") | Out-Null
}

[Console]::Out.Write(($lines.ToArray() -join [Environment]::NewLine))
exit 0
