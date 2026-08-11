[CmdletBinding()]
param(
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$signingDirectory = [IO.Path]::GetFullPath(
    (Join-Path $env:USERPROFILE 'DVGameLab-Signing'))
if (-not (Test-Path -LiteralPath $signingDirectory -PathType Container)) {
    New-Item -ItemType Directory -Path $signingDirectory | Out-Null
}
$signingDirectory = (Resolve-Path -LiteralPath $signingDirectory).Path

$keyPath = [IO.Path]::GetFullPath(
    (Join-Path $signingDirectory 'crystal-trails-upload.jks'))
$credentialPath = [IO.Path]::GetFullPath(
    (Join-Path $signingDirectory 'crystal-trails-upload.credential.xml'))

foreach ($target in @($keyPath, $credentialPath)) {
    if ([IO.Path]::GetDirectoryName($target) -ne $signingDirectory) {
        throw 'El destino de firma queda fuera del directorio validado.'
    }
    if (Test-Path -LiteralPath $target -PathType Leaf) {
        if (-not $Force) {
            throw "Ya existe $target. Usa -Force solo para rotar la clave."
        }
        Remove-Item -LiteralPath $target -Force
    }
}

$randomBytes = New-Object byte[] 32
$generator = [Security.Cryptography.RandomNumberGenerator]::Create()
try {
    $generator.GetBytes($randomBytes)
} finally {
    $generator.Dispose()
}

$password = ([Convert]::ToBase64String($randomBytes).TrimEnd('=')).Replace('+', '-').Replace('/', '_')
$securePassword = ConvertTo-SecureString $password -AsPlainText -Force
$credential = New-Object Management.Automation.PSCredential(
    'dvgamelab', $securePassword)
$credential | Export-Clixml -LiteralPath $credentialPath

$keytool = Join-Path $env:USERPROFILE '.codex\toolchains\android-webview\jdk17\bin\keytool.exe'
if (-not (Test-Path -LiteralPath $keytool -PathType Leaf)) {
    throw "No se encontro keytool: $keytool"
}

# La contrasena se pasa por una variable temporal, nunca como texto en la linea
# de comandos del proceso ni en el repositorio.
$env:DV_SIGNING_PASSWORD = $password
try {
    & $keytool -genkeypair -alias dvgamelab -keyalg RSA -keysize 4096 -sigalg SHA256withRSA -validity 10000 -dname 'CN=DVGameLab, O=DVGameLab, C=ES' -keystore $keyPath -storetype PKCS12 -storepass:env DV_SIGNING_PASSWORD -keypass:env DV_SIGNING_PASSWORD -noprompt
    if ($LASTEXITCODE -ne 0) {
        throw "keytool no pudo crear la clave (codigo $LASTEXITCODE)."
    }

    & $keytool -list -alias dvgamelab -keystore $keyPath -storepass:env DV_SIGNING_PASSWORD | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw 'No se pudo verificar la clave recien creada.'
    }
} finally {
    Remove-Item -LiteralPath 'Env:DV_SIGNING_PASSWORD' -ErrorAction SilentlyContinue
    $password = $null
    $securePassword = $null
    $credential = $null
    [Array]::Clear($randomBytes, 0, $randomBytes.Length)
}

Get-Item -LiteralPath $keyPath, $credentialPath |
    Select-Object FullName, Length, LastWriteTime
