[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$workspace = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$output = Join-Path $workspace 'builds\crystaltrails-v41.aab'
$godot = Join-Path $env:USERPROFILE '.codex\toolchains\godot4\4.7-stable\Godot_v4.7-stable_win64.exe'
$jdkRoot = Join-Path $env:USERPROFILE '.codex\toolchains\android-webview\jdk17'
$jdk = Join-Path $jdkRoot 'bin'
$sdk = Join-Path $env:USERPROFILE '.codex\toolchains\android-webview\sdk'
$key = Join-Path $env:USERPROFILE 'DVGameLab-Signing\crystal-trails-upload.jks'
$credentialFile = Join-Path $env:USERPROFILE 'DVGameLab-Signing\crystal-trails-upload.credential.xml'

foreach ($required in @($godot, $key, $credentialFile)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Falta el archivo requerido: $required"
    }
}

$credential = Import-Clixml -LiteralPath $credentialFile
if ($credential.UserName -ne 'dvgamelab') {
    throw 'La credencial no pertenece al alias dvgamelab.'
}
$password = $credential.GetNetworkCredential().Password

$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $key
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = 'dvgamelab'
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $password
$env:JAVA_HOME = $jdkRoot
$env:ANDROID_HOME = $sdk
$env:ANDROID_SDK_ROOT = $sdk
try {
    $godotArguments = '--headless --path "{0}" --export-release "Android Play" "{1}"' -f $workspace, $output
    $godotProcess = Start-Process -FilePath $godot -ArgumentList $godotArguments -PassThru -WindowStyle Hidden
    $godotProcess.WaitForExit()
    $godotProcess.Refresh()
    if ($godotProcess.ExitCode -ne 0) {
        throw "Godot terminó con código $($godotProcess.ExitCode)"
    }
} finally {
    Remove-Item -LiteralPath 'Env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH' -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath 'Env:GODOT_ANDROID_KEYSTORE_RELEASE_USER' -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath 'Env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD' -ErrorAction SilentlyContinue
    $password = $null
    $credential = $null
}

if (-not (Test-Path -LiteralPath $output -PathType Leaf)) {
    throw "Godot no generó el AAB esperado: $output"
}

$signatureOutput = & (Join-Path $jdk 'jarsigner.exe') -verify $output 2>&1
$signatureExitCode = $LASTEXITCODE
if ($signatureExitCode -ne 0) {
    $signatureTail = ($signatureOutput | Select-Object -Last 20) -join "`n"
    throw "jarsigner rechazó el AAB con código $signatureExitCode`n$signatureTail"
}

$bundleCertificate = & (Join-Path $jdk 'keytool.exe') -printcert -jarfile $output
if ($LASTEXITCODE -ne 0) {
    throw 'No se pudo leer el certificado del AAB.'
}
$bundleFingerprintMatch = [regex]::Match(
    ($bundleCertificate -join "`n"), 'SHA256:\s*([0-9A-F:]+)',
    [Text.RegularExpressions.RegexOptions]::IgnoreCase)
if (-not $bundleFingerprintMatch.Success) {
    throw 'No se encontró la huella SHA256 del certificado del AAB.'
}

$verificationCredential = Import-Clixml -LiteralPath $credentialFile
$verificationPassword = $verificationCredential.GetNetworkCredential().Password
$env:DV_SIGNING_PASSWORD = $verificationPassword
try {
    $keyCertificate = & (Join-Path $jdk 'keytool.exe') -list -v -alias dvgamelab -keystore $key -storepass:env DV_SIGNING_PASSWORD
    if ($LASTEXITCODE -ne 0) {
        throw 'No se pudo leer el certificado de la clave de subida.'
    }
} finally {
    Remove-Item -LiteralPath 'Env:DV_SIGNING_PASSWORD' -ErrorAction SilentlyContinue
    $verificationPassword = $null
    $verificationCredential = $null
}
$keyFingerprintMatch = [regex]::Match(
    ($keyCertificate -join "`n"), 'SHA256:\s*([0-9A-F:]+)',
    [Text.RegularExpressions.RegexOptions]::IgnoreCase)
if (-not $keyFingerprintMatch.Success) {
    throw 'No se encontró la huella SHA256 de la clave de subida.'
}
if ($bundleFingerprintMatch.Groups[1].Value -ne $keyFingerprintMatch.Groups[1].Value) {
    throw 'El AAB no está firmado con la clave de subida esperada.'
}

$hash = Get-FileHash -LiteralPath $output -Algorithm SHA256
Get-Item -LiteralPath $output | Select-Object FullName, Length, LastWriteTime
[PSCustomObject]@{
    CertificateSHA256 = $bundleFingerprintMatch.Groups[1].Value
}
$hash | Select-Object Algorithm, Hash, Path
