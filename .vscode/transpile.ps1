param(
    [string]$TargetFile = "ALL",
    [string]$WorkspaceRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = "Stop"
$root = if ($WorkspaceRoot) { $WorkspaceRoot } else { Split-Path -Parent $PSScriptRoot }

# 1. Load .env from project root if present
$envFile = Join-Path $root ".env"
if (Test-Path $envFile) {
    Get-Content $envFile | Where-Object { $_ -match '^\s*[^#].*=' } | ForEach-Object {
        $k, $v = $_ -split '=', 2
        [Environment]::SetEnvironmentVariable($k.Trim(), $v.Trim(), 'Process')
    }
}

$butane = Join-Path $root ".vscode\bin\butane.exe"

function Build-ButaneFile([string]$buPath) {
    $content = Get-Content -Raw -Path $buPath
    $expanded = [regex]::Replace($content, '\$\{([A-Za-z0-9_]+)\}', {
        param($m)
        $val = [Environment]::GetEnvironmentVariable($m.Groups[1].Value, 'Process')
        if ($null -ne $val) { $val } else { $m.Value }
    })

    $outFile = [System.IO.Path]::ChangeExtension($buPath, ".ign")
    $expanded | & $butane --pretty --strict --files-dir $root --output $outFile
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    Write-Host "Built: $outFile" -ForegroundColor Green
}

if ($TargetFile -eq "ALL") {
    # Build common/*.bu first so merged .ign files are up to date
    Get-ChildItem -Path (Join-Path $root "common") -Filter "*.bu" -ErrorAction SilentlyContinue | ForEach-Object { Build-ButaneFile $_.FullName }
    Get-ChildItem -Path (Join-Path $root "hosts") -Filter "*.bu" -Recurse -ErrorAction SilentlyContinue | ForEach-Object { Build-ButaneFile $_.FullName }
} else {
    Build-ButaneFile $TargetFile
}
