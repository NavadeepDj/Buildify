$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$envPath = Join-Path $projectRoot '.env'
if (!(Test-Path -LiteralPath $envPath)) {
    throw 'Create the local .env before building the private Android app.'
}
$defines = foreach ($line in Get-Content -LiteralPath $envPath) {
    if ($line -cmatch '^\s*(GITHUB_CLIENT_ID|GITHUB_APP_SLUG)\s*=\s*(.*)$') {
        $key = $Matches[1]
        $value = $Matches[2].Trim().Trim('"').Trim("'")
        if ($value -match '^[a-fA-F0-9]{40}$') {
            throw "Possible secret in $key. Use only the public GitHub App client ID and slug."
        }
        if ($value) { "--dart-define=$key=$value" }
    }
}

Push-Location $projectRoot
try {
    $flutterArgs = @('build', 'apk', '--release')
    $flutterArgs += @($defines)
    & flutter @flutterArgs
    if ($LASTEXITCODE -ne 0) { throw 'Android build failed.' }
} finally {
    Pop-Location
}
