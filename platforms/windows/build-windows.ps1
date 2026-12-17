$ErrorActionPreference = "Stop"

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..\")
$webApp = Join-Path $repoRoot "platforms\web-tv-app"
$nativeRoot = Join-Path $PSScriptRoot "native"
$webOutput = Join-Path $nativeRoot "Web"

Push-Location $webApp
try {
    if (Test-Path "package-lock.json") {
        npm ci
    } else {
        npm install
    }
    npm run build
}
finally {
    Pop-Location
}

if (-not (Test-Path (Join-Path $webApp "dist\index.html"))) {
    throw "The web TV build did not produce dist/index.html."
}

Remove-Item $webOutput -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $webOutput | Out-Null
Copy-Item (Join-Path $webApp "dist\*") $webOutput -Recurse -Force

Push-Location $nativeRoot
try {
    dotnet restore DRIFT.Windows.csproj -r win-x64
    dotnet build DRIFT.Windows.csproj -c Release -r win-x64 --no-restore
    dotnet restore DRIFT.Windows.csproj -r win-arm64
    dotnet build DRIFT.Windows.csproj -c Release -r win-arm64 --no-restore
}
finally {
    Pop-Location
}
