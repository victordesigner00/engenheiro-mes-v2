# Regras e funcoes auxiliares de analise estatica para pre-validar.ps1 (engenheiro-mes v0.10.2).
# Mantem pre-validar.ps1 enxuto e modular; todas as regex usam MatchTimeout contra ReDoS.

function Test-SafeRegex {
    param([string]$InputText, [string]$Pattern, [System.Text.RegularExpressions.RegexOptions]$Options = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    try {
        return [regex]::IsMatch($InputText, $Pattern, $Options, [TimeSpan]::FromMilliseconds(500))
    } catch {
        return $false
    }
}

function Remove-CommentLines {
    param([string[]]$Lines)
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($ln in @($Lines)) {
        $t = ([string]$ln).Trim()
        if ($t -match '^(?://|#|\*|/\*|<!--)') { continue }
        $out.Add([string]$ln) | Out-Null
    }
    return ($out.ToArray() -join "`n")
}

function Test-IsTestFile {
    param([string]$RelPath)
    return (Test-SafeRegex $RelPath '(?:^|[\\/])(?:tests?|__tests__|spec)[\\/]|\.(?:test|spec)\.[^\\/]+$|_test\.(?:go|py|rb|ts|js)$')
}

function Test-IsFrontendFile {
    param([string]$RelPath, [string]$Ext, [string]$Content = '')
    if (Test-IsTestFile $RelPath) { return $false }
    if (Test-SafeRegex $RelPath '(?:^|[\\/])(?:pages|app)[\\/]api[\\/]|(?:^|[\\/])route\.(?:js|ts|mjs)$|(?:^|[\\/])(?:server|backend|functions|supabase|prisma|scripts)[\\/]') { return $false }
    if ($Content -match '(?m)^\s*["'']use server["'']') { return $false }
    if ($Content -match '(?m)^\s*["'']use client["'']') { return $true }
    if ($Ext -in @('.tsx', '.jsx', '.vue', '.svelte', '.html')) { return $true }
    if ($Ext -in @('.js', '.ts', '.mjs') -and (Test-SafeRegex $RelPath '(?:^|[\\/])(?:components?|pages?|views?|frontend|client|ui|hooks?)[\\/]')) { return $true }
    return $false
}

function Test-MixedIndentation {
    param([string[]]$Lines)
    $temTab = $false; $temEspaco = $false
    foreach ($ln in @($Lines)) {
        $t = [string]$ln
        if ([string]::IsNullOrWhiteSpace($t)) { continue }
        $trim = $t.TrimStart()
        if ($trim -match '^(?://|#|\*|/\*)') { continue }
        if ($t -match '^(?:\t+ +| +\t+)\S') { return $true }
        if ($t -match '^\t+\S') { $temTab = $true }
        elseif ($t -match '^ +\S') { $temEspaco = $true }
        if ($temTab -and $temEspaco) { return $true }
    }
    return $false
}

function Invoke-CodeQualityChecks {
    param([string]$Rel, [string]$Ext, [string[]]$Lines, [int]$LimiteLinhas)
    $erros = New-Object System.Collections.Generic.List[string]
    $avisos = New-Object System.Collections.Generic.List[string]
    $monolitos = New-Object System.Collections.Generic.List[string]
    $indentacao = New-Object System.Collections.Generic.List[string]
    $frontAlerts = New-Object System.Collections.Generic.List[string]
    $secAlerts = New-Object System.Collections.Generic.List[string]

    if ($Lines.Count -gt $LimiteLinhas) {
        $monolitos.Add("F4:$Rel ($($Lines.Count) linhas)") | Out-Null
        $avisos.Add("F4 (arquivo acima de $LimiteLinhas linhas): $Rel ($($Lines.Count))") | Out-Null
    }
    if (Test-MixedIndentation $Lines) {
        $indentacao.Add("F3:$Rel") | Out-Null
        $avisos.Add("F3 (indentacao mista tab + espaco): $Rel") | Out-Null
    }

    $semComentarios = Remove-CommentLines $Lines
    $isTest = Test-IsTestFile $Rel
    $isFront = Test-IsFrontendFile $Rel $Ext $semComentarios
    $reOpts = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::Singleline

    if ($isFront) {
        $f1Pat = '(?:SUPABASE_SERVICE_ROLE_KEY|SUPABASE_SERVICE_KEY|\bservice_role\b|\bserviceRoleKey\b)'
        if (Test-SafeRegex $semComentarios $f1Pat) {
            $erros.Add("F1 (chave privilegiada service_role no front-end): $Rel") | Out-Null
        }
        $f2Pat = '(?:\bsupabase\.(?:from|rpc)\s*\(|\bprisma\.[a-z_][a-z0-9_]*|\b(?:pool|db)\.query\s*\(|\bknex\s*\(|\bmongoose\.[a-z_]+|\bSELECT\s+(?:\*|[a-z0-9_."]+(?:\s*,\s*[a-z0-9_."]+)*)\s+FROM\s+[a-z0-9_."]+|\bINSERT\s+INTO\s+[a-z0-9_."]+\s*(?:\(|VALUES\b|SELECT\b)|\bDELETE\s+FROM\s+[a-z0-9_."]+\s*(?:WHERE\b|;|["''`])|\bUPDATE\s+[a-z0-9_."]+\s+SET\s+[a-z0-9_]+\s*=)'
        if (Test-SafeRegex $semComentarios $f2Pat $reOpts) {
            $frontAlerts.Add("F2:$Rel") | Out-Null
            $avisos.Add("F2 (acesso a banco/SQL no front-end - mover para camada API): $Rel") | Out-Null
        }
    }

    if (-not $isTest -and $Ext -ne '.css') {
        $s1Pat = '(?:(?<!\.)\beval\s*\(|(?-i:\b(?:new\s+)?Function\s*\()|\bdangerouslySetInnerHTML\b|\.(?:innerHTML|outerHTML)\s*=(?!=)|\binsertAdjacentHTML\s*\(|\bdocument\.writeln?\s*\(|\bv-html\s*=|\{@html\b)'
        if (Test-SafeRegex $semComentarios $s1Pat) {
            $secAlerts.Add("S1:$Rel") | Out-Null
            $avisos.Add("S1 (eval/XSS potencial): $Rel") | Out-Null
        }
        $sqlKw = '\b(?:SELECT\s+[^`"'']{0,120}\bFROM|INSERT\s+INTO|UPDATE\s+[^`"'']{0,60}\bSET|DELETE\s+FROM)\b'
        $s2Pat = "(?:``[^``]{0,200}$sqlKw[^``]{0,160}\$\{|`"[^`"]{0,200}$sqlKw[^`"]{0,200}`"\s*\+\s*[a-z_`$(]|'[^']{0,200}$sqlKw[^']{0,200}'\s*\+\s*[a-z_`$(]|\bf[`"'][^`"']{0,200}$sqlKw[^`"']{0,200}\{)"
        if (Test-SafeRegex $semComentarios $s2Pat) {
            $secAlerts.Add("S2:$Rel") | Out-Null
            $avisos.Add("S2 (SQL concatenado/interpolado - risco de SQL Injection): $Rel") | Out-Null
        }
        $s3Pat = '(?:\brejectUnauthorized\s*:\s*false\b|\bNODE_TLS_REJECT_UNAUTHORIZED\s*=\s*[''"]?0|\bInsecureSkipVerify\s*:\s*true\b|\bssl\._create_unverified_context\b|\bverify\s*=\s*(?:False|0)\b|http://(?!(?:localhost|127\.0\.0\.1|0\.0\.0\.0|\[::1\]|example\.com|www\.w3\.org|www\.apache\.org|schemas\.[a-z0-9.-]+)(?::\d+|/|\?|#|$)))'
        if (Test-SafeRegex $semComentarios $s3Pat) {
            $secAlerts.Add("S3:$Rel") | Out-Null
            $avisos.Add("S3 (HTTP sem TLS ou verificacao de certificado desligada): $Rel") | Out-Null
        }
        $s4Pat = '(?:\{[^{}]{0,400}(?:origin\s*:\s*(?:\[\s*)?[''"`]\*[''"`])[^{}]{0,400}(?:credentials\s*:\s*true)\b|\{[^{}]{0,400}(?:credentials\s*:\s*true)[^{}]{0,400}(?:origin\s*:\s*(?:\[\s*)?[''"`]\*[''"`])|\([^()]{0,400}allow_origins\s*=\s*\[\s*[''"]\*[''"][^()]{0,400}allow_credentials\s*=\s*True\b|\([^()]{0,400}allow_credentials\s*=\s*True\b[^()]{0,400}allow_origins\s*=\s*\[\s*[''"]\*[''"]|Access-Control-Allow-Origin[''"]?\s*[:,]\s*[''"]\*[''"][\s\S]{0,200}Access-Control-Allow-Credentials[''"]?\s*[:,]\s*[''"]?true|Access-Control-Allow-Credentials[''"]?\s*[:,]\s*[''"]?true[\s\S]{0,200}Access-Control-Allow-Origin[''"]?\s*[:,]\s*[''"]\*[''"])'
        if (Test-SafeRegex $semComentarios $s4Pat $reOpts) {
            $secAlerts.Add("S4:$Rel") | Out-Null
            $erros.Add("S4 (CORS aberto '*' com credenciais habilitadas): $Rel") | Out-Null
        }
    }

    return [pscustomobject]@{
        Erros = $erros; Avisos = $avisos; Monolitos = $monolitos
        Indentacao = $indentacao; FrontAlerts = $frontAlerts; SecAlerts = $secAlerts
    }
}
