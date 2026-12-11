param(
    [string]$ApiBaseUrl = 'https://210.56.48.107/api',
    [bool]$TrustSelfSignedCertificate = $true
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $projectRoot

try {
    $pubspec = Get-Content pubspec.yaml -Raw
    if ($pubspec -notmatch '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$') {
        throw 'pubspec.yaml version must use semver+build format'
    }
    $appVersion = $Matches[1]
    $appBuild = $Matches[2]

    $defines = @(
        "API_BASE_URL=$ApiBaseUrl",
        "APP_VERSION=$appVersion",
        "APP_BUILD=$appBuild"
    )
    if ($TrustSelfSignedCertificate) {
        $defines += 'ALLOW_SELF_SIGNED_CERT=true'
    }

    & flutter pub get
    if ($LASTEXITCODE -ne 0) {
        throw 'flutter pub get failed'
    }

    & flutter analyze
    if ($LASTEXITCODE -ne 0) {
        throw 'flutter analyze failed'
    }

    & flutter test
    if ($LASTEXITCODE -ne 0) {
        throw 'flutter test failed'
    }

    $dartDefines = @()
    foreach ($define in $defines) {
        $dartDefines += "--dart-define=$define"
    }

    & flutter build apk --release @dartDefines
    if ($LASTEXITCODE -ne 0) {
        throw 'Android APK build failed'
    }

    & flutter build appbundle --release @dartDefines
    if ($LASTEXITCODE -ne 0) {
        throw 'Android AAB build failed'
    }

    Write-Host 'APK: build/app/outputs/flutter-apk/app-release.apk'
    Write-Host 'AAB: build/app/outputs/bundle/release/app-release.aab'
}
finally {
    Pop-Location
}
