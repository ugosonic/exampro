param([switch]$Preview)
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
  if ($Preview) {
    $env:LIFEUK_PREVIEW = 'true'
    flutter build apk --release --target-platform android-arm64 --obfuscate --split-debug-info=build/symbols/android-preview
  } else {
    Remove-Item Env:LIFEUK_PREVIEW -ErrorAction SilentlyContinue
    # LIFEUK_KEY_PROPERTIES must point to the original upload signing config.
    # The Gradle build refuses production debug signing.
    flutter build appbundle --release --obfuscate --split-debug-info=build/symbols/android-play
  }
  if ($LASTEXITCODE -ne 0) { throw 'Android build failed.' }
} finally { Pop-Location }
