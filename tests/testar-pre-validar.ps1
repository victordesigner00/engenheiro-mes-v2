# Testes automaticos versionados do portao zero-cota (scripts/pre-validar.ps1).
# Cobre F1-F4, S1-S4, bypasses apontados na revisao adversaria, falsos positivos e pasta sem Git.

$ErrorActionPreference = 'Stop'
$scriptDir = Split-Path -Parent $PSScriptRoot
$gatePath = Join-Path $scriptDir 'scripts\pre-validar.ps1'
$script:asserts = 0

function Assert-True {
    param([bool]$Cond, [string]$Msg)
    $script:asserts++
    if (-not $Cond) { throw "FALHA: $Msg" }
}

$tmp = Join-Path $env:TEMP ('mes-gate-suite-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path "$tmp\repo\src\components\api" -Force | Out-Null
New-Item -ItemType Directory -Path "$tmp\repo\src\app\users" -Force | Out-Null
New-Item -ItemType Directory -Path "$tmp\repo\src\lib" -Force | Out-Null
New-Item -ItemType Directory -Path "$tmp\repo\api" -Force | Out-Null
New-Item -ItemType Directory -Path "$tmp\nogit" -Force | Out-Null

try {
    # 1. Pasta sem Git deve emitir aviso explicito
    $rNoGit = (powershell -NoProfile -ExecutionPolicy Bypass -File $gatePath -Projeto "$tmp\nogit") | ConvertFrom-Json
    Assert-True ($rNoGit.ok -and -not $rNoGit.gitDetectado -and ($rNoGit.avisos -join ' ') -match 'sem Git') 'Pasta sem Git deve avisar.'

    $repo = "$tmp\repo"
    git -C $repo init -q
    git -C $repo config user.email "t@example.com"
    git -C $repo config user.name "T"

    # 2. Codigo limpo (comentarios, ===, function() anonima, model.eval(), Apache URL, UI strings, route.ts, src/lib) -> ZERO alertas!
    $cleanUi = @(
        "// Nunca use service_role no front-end"
        "export function Card({ el, name }: any) {"
        "  const fn = function() { return 1; };"
        "  if (el.innerHTML === '') return null;"
        "  const msg = ``Clique para delete o item `${name}``;"
        "  const m1 = 'Please select ' + name;"
        "  const m2 = 'Update ' + name;"
        "  const lic = 'http://www.apache.org/licenses/LICENSE-2.0';"
        "  const tip = 'Please select an option from the list';"
        "  return <div>{fn()} {msg} {m1} {m2} {lic} {tip}</div>;"
        "}"
    ) -join "`n"
    Set-Content -LiteralPath "$repo\src\components\Card.tsx" -Value $cleanUi -Encoding UTF8
    Set-Content -LiteralPath "$repo\src\app\users\route.ts" -Value "export const k = process.env.SUPABASE_SERVICE_ROLE_KEY;" -Encoding UTF8
    Set-Content -LiteralPath "$repo\src\lib\supabaseAdmin.ts" -Value "export const k = process.env.SUPABASE_SERVICE_ROLE_KEY;" -Encoding UTF8
    Set-Content -LiteralPath "$repo\api\ok.js" -Value "export const q = (db, id) => db.query('SELECT id FROM users WHERE id = `$1', [id]);`nexport const sqlConst = 'SELECT id FROM users' as const;" -Encoding UTF8
    Set-Content -LiteralPath "$repo\api\cors_ok.js" -Value "const a = { origin: '*' };`nconst b = { credentials: true };" -Encoding UTF8
    Set-Content -LiteralPath "$repo\api\ml.py" -Value "model.eval()" -Encoding UTF8
    git -C $repo add -A
    $rClean = (powershell -NoProfile -ExecutionPolicy Bypass -File $gatePath -Projeto $repo) | ConvertFrom-Json
    Assert-True ($rClean.ok -and @($rClean.avisos).Count -eq 0) "Falso positivo em codigo limpo: $($rClean | ConvertTo-Json -Compress)"
    git -C $repo commit -q -m "inicial"

    # 3. Bypasses e casos criticos devem ser pegos!
    Set-Content -LiteralPath "$repo\src\components\api\client.tsx" -Value "`t const k = serviceRoleKey;`nsupabase.rpc('fn');" -Encoding UTF8
    Set-Content -LiteralPath "$repo\api\ind.js" -Value " `tconst a = 1;" -Encoding UTF8
    Set-Content -LiteralPath "$repo\api\cors_py.py" -Value 'app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_credentials=True)' -Encoding UTF8
    Set-Content -LiteralPath "$repo\api\cors_hdr.js" -Value 'res.set({ "Access-Control-Allow-Credentials": "true", "Access-Control-Allow-Origin": "*" });' -Encoding UTF8
    $badApi = @(
        "el.innerHTML = x;"
        'const q = "SELECT * FROM users WHERE email = ''" + email + "''";'
        "const u = 'http://localhost.evil.com/api';"
        "const c = { origin: '*', credentials: true };"
    ) -join "`n"
    Set-Content -LiteralPath "$repo\api\bad.js" -Value $badApi -Encoding UTF8
    $longLine = 'SELECT ' + ('a ' * 25000)
    Set-Content -LiteralPath "$repo\api\long.js" -Value $longLine -Encoding UTF8

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $rBad = (powershell -NoProfile -ExecutionPolicy Bypass -File $gatePath -Projeto $repo) | ConvertFrom-Json
    $sw.Stop()

    $errs = ($rBad.erros -join ' | ')
    $secs = ($rBad.segurancaAlertas -join ',')
    Assert-True (-not $rBad.ok) 'Deveria bloquear F1+S4.'
    Assert-True ($errs -match 'F1') "Nao pegou F1 em src/components/api: $errs"
    Assert-True ($secs -match 'S4:api\\bad\.js|S4:api/bad\.js') "Nao pegou S4 JS: $secs"
    Assert-True ($secs -match 'S4:api\\cors_py\.py|S4:api/cors_py\.py') "Nao pegou S4 FastAPI: $secs"
    Assert-True ($secs -match 'S4:api\\cors_hdr\.js|S4:api/cors_hdr\.js') "Nao pegou S4 headers invertidos: $secs"
    Assert-True (@($rBad.frontApiAlertas).Count -ge 1) 'Nao pegou F2 (supabase.rpc).'
    Assert-True (($rBad.indentacaoMista -join ',') -match 'client\.tsx') 'Nao pegou F3 (tab+espaco).'
    Assert-True (($rBad.indentacaoMista -join ',') -match 'ind\.js') 'Nao pegou F3 (espaco+tab).'
    Assert-True ($secs -match 'S1:api\\bad\.js|S1:api/bad\.js') "Nao pegou S1: $secs"
    Assert-True ($secs -match 'S2:api\\bad\.js|S2:api/bad\.js') "Nao pegou S2 (aspa simples): $secs"
    Assert-True ($secs -match 'S3:api\\bad\.js|S3:api/bad\.js') "Nao pegou S3 (localhost.evil.com): $secs"
    Assert-True ($sw.ElapsedMilliseconds -lt 10000) "Tempo alto/possivel ReDoS: $($sw.ElapsedMilliseconds)ms"

    Write-Host "PRE_VALIDAR_SUITE_OK | asserts=$($script:asserts) | falhas=0 | ms=$($sw.ElapsedMilliseconds)"
} finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}
