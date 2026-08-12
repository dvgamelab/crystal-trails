[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Get-CertificateFingerprint {
    param([Parameter(Mandatory)][AllowEmptyString()][string[]]$Text)

    $match = [regex]::Match(
        ($Text -join "`n"),
        'SHA256:\s*([0-9A-F:]+)',
        [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $match.Success) {
        throw 'No se encontró una huella SHA-256 de certificado.'
    }
    return $match.Groups[1].Value.Replace(':', '').ToUpperInvariant()
}

function Invoke-GodotExport {
    param(
        [Parameter(Mandatory)][string]$Preset,
        [Parameter(Mandatory)][string]$Output
    )

    $logStem = Join-Path $env:TEMP `
        ("crystaltrails-export-{0}" -f ($Preset -replace '[^a-zA-Z0-9]', '-'))
    $stdout = "$logStem.out"
    $stderr = "$logStem.err"
    $arguments = '--headless --path "{0}" --export-release "{1}" "{2}"' -f `
        $script:workspace, $Preset, $Output
    $process = Start-Process -FilePath $script:godot -ArgumentList $arguments `
        -RedirectStandardOutput $stdout -RedirectStandardError $stderr `
        -NoNewWindow -PassThru
    $deadline = [DateTime]::UtcNow.AddMinutes(15)
    $lastLength = -1L
    $stableChecks = 0
    $completedOutput = $false
    while (-not $process.HasExited -and [DateTime]::UtcNow -lt $deadline) {
        Start-Sleep -Seconds 2
        $process.Refresh()
        if (-not (Test-Path -LiteralPath $Output -PathType Leaf)) {
            continue
        }
        $length = (Get-Item -LiteralPath $Output).Length
        $log = Get-Content -LiteralPath $stdout -Raw -ErrorAction SilentlyContinue
        if ($length -gt 0 -and $length -eq $lastLength -and
                $log -match '\[ DONE \].*export') {
            $stableChecks += 1
        } else {
            $stableChecks = 0
        }
        $lastLength = $length
        if ($stableChecks -ge 5) {
            # Godot 4.7 puede quedarse inactivo después de anunciar que terminó. El
            # archivo ya lleva 10 s estable; se detiene el proceso y las verificaciones
            # criptográficas/estructurales de abajo deciden si es una salida válida.
            Stop-Process -Id $process.Id -Force
            $process.WaitForExit()
            $completedOutput = $true
            break
        }
    }
    if (-not $process.HasExited) {
        try { $process.Kill() } catch {}
        throw "Godot agotó 15 minutos exportando '$Preset'."
    }
    $process.WaitForExit()
    $process.Refresh()
    if (-not $completedOutput -and $process.ExitCode -ne 0) {
        $tail = (Get-Content -LiteralPath $stderr -Tail 40 -ErrorAction SilentlyContinue) -join "`n"
        throw "Godot no pudo exportar '$Preset' (código $($process.ExitCode)).`n$tail"
    }
    if (-not (Test-Path -LiteralPath $Output -PathType Leaf)) {
        throw "Godot no generó el archivo esperado: $Output"
    }
}

$workspace = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$projectFile = Join-Path $workspace 'project.godot'
$presetsFile = Join-Path $workspace 'export_presets.cfg'
$projectText = Get-Content -LiteralPath $projectFile -Raw -Encoding UTF8
$versionMatch = [regex]::Match($projectText, '(?m)^config/version="([0-9]+)"\r?$')
if (-not $versionMatch.Success) {
    throw 'project.godot no contiene una versión Android numérica.'
}
$version = [int]$versionMatch.Groups[1].Value
$apkOutput = Join-Path $workspace "builds\crystaltrails-v$version.apk"
$bundleOutput = Join-Path $workspace "builds\crystaltrails-v$version.aab"

$presetsText = Get-Content -LiteralPath $presetsFile -Raw -Encoding UTF8
$expectedPresetValues = @(
    "export_path=`"builds/crystaltrails-v$version.apk`"",
    "export_path=`"builds/crystaltrails-v$version.aab`""
)
foreach ($expected in $expectedPresetValues) {
    if (-not $presetsText.Contains($expected)) {
        throw "La versión del preset no coincide con project.godot: $expected"
    }
}
if ([regex]::Matches($presetsText, "(?m)^version/code=$version\r?$").Count -ne 2 -or
        [regex]::Matches($presetsText, "(?m)^version/name=`"$version`"\r?$").Count -ne 2) {
    throw "Los dos presets Android deben declarar versionCode/versionName $version."
}

$godot = Join-Path $env:USERPROFILE `
    '.codex\toolchains\godot4\4.7-stable\Godot_v4.7-stable_win64_console.exe'
$jdkRoot = Join-Path $env:USERPROFILE '.codex\toolchains\android-webview\jdk17'
$jdk = Join-Path $jdkRoot 'bin'
$sdk = Join-Path $env:USERPROFILE '.codex\toolchains\android-webview\sdk'
$gradle = Join-Path $workspace 'android\build\gradlew.bat'
$pluginProject = Join-Path $workspace 'tools\android_reminders'
$pluginBuilt = Join-Path $pluginProject `
    'build\outputs\aar\crystaltrails-reminders-release.aar'
$pluginTarget = Join-Path $workspace 'android\plugins\CrystalTrailsReminders.aar'
$bundleValidator = Join-Path $workspace 'tools\bundletool_validation'
$key = Join-Path $env:USERPROFILE 'DVGameLab-Signing\crystal-trails-upload.jks'
$credentialFile = Join-Path $env:USERPROFILE `
    'DVGameLab-Signing\crystal-trails-upload.credential.xml'

foreach ($required in @(
        $godot, $gradle, $key, $credentialFile,
        (Join-Path $pluginProject 'build.gradle'),
        (Join-Path $pluginProject 'libs\godot-lib.jar'))) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Falta el archivo requerido: $required"
    }
}

$env:JAVA_HOME = $jdkRoot
$env:ANDROID_HOME = $sdk
$env:ANDROID_SDK_ROOT = $sdk

# El proyecto exporta el AAR ya compilado. Reconstruirlo aquí evita publicar código
# Java antiguo cuando las fuentes de notificaciones hayan cambiado.
& $gradle -p $pluginProject --no-daemon --rerun-tasks assembleRelease
if ($LASTEXITCODE -ne 0 -or
        -not (Test-Path -LiteralPath $pluginBuilt -PathType Leaf)) {
    throw 'No se pudo reconstruir CrystalTrailsReminders.aar.'
}
Copy-Item -LiteralPath $pluginBuilt -Destination $pluginTarget -Force
$pluginEntries = & (Join-Path $jdk 'jar.exe') tf $pluginTarget
if ($LASTEXITCODE -ne 0 -or
        $pluginEntries -notcontains 'classes.jar' -or
        $pluginEntries -notcontains 'AndroidManifest.xml' -or
        $pluginEntries -notcontains 'res/drawable/ic_stat_crystal_trails.xml') {
    throw 'El AAR de recordatorios está incompleto.'
}
$pluginHash = Get-FileHash -LiteralPath $pluginTarget -Algorithm SHA256

$credential = $null
$password = $null
$expectedFingerprint = $null
try {
    $credential = Import-Clixml -LiteralPath $credentialFile
    if ($credential.UserName -ne 'dvgamelab') {
        throw 'La credencial no pertenece al alias dvgamelab.'
    }
    $password = $credential.GetNetworkCredential().Password
    $env:DV_SIGNING_PASSWORD = $password
    $keyCertificate = & (Join-Path $jdk 'keytool.exe') -list -v `
        -alias dvgamelab -keystore $key -storepass:env DV_SIGNING_PASSWORD
    if ($LASTEXITCODE -ne 0) {
        throw 'No se pudo leer el certificado de la clave de subida.'
    }
    $expectedFingerprint = Get-CertificateFingerprint -Text $keyCertificate

    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $key
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = 'dvgamelab'
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $password
    # Borrar únicamente las dos salidas de esta versión impide validar por accidente
    # un archivo anterior si la exportación no llega a escribir nada.
    foreach ($oldOutput in @($apkOutput, $bundleOutput)) {
        if (Test-Path -LiteralPath $oldOutput -PathType Leaf) {
            Remove-Item -LiteralPath $oldOutput -Force
        }
    }
    Invoke-GodotExport -Preset 'Android' -Output $apkOutput
    Invoke-GodotExport -Preset 'Android Play' -Output $bundleOutput
} finally {
    foreach ($secretName in @(
            'GODOT_ANDROID_KEYSTORE_RELEASE_PATH',
            'GODOT_ANDROID_KEYSTORE_RELEASE_USER',
            'GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD',
            'DV_SIGNING_PASSWORD')) {
        Remove-Item -LiteralPath "Env:$secretName" -ErrorAction SilentlyContinue
    }
    $password = $null
    $credential = $null
}

$buildTools = Get-ChildItem -LiteralPath (Join-Path $sdk 'build-tools') -Directory |
    Where-Object {
        (Test-Path -LiteralPath (Join-Path $_.FullName 'apksigner.bat')) -and
        (Test-Path -LiteralPath (Join-Path $_.FullName 'aapt2.exe')) -and
        (Test-Path -LiteralPath (Join-Path $_.FullName 'zipalign.exe'))
    } |
    Sort-Object { [version]$_.Name } -Descending |
    Select-Object -First 1
if ($null -eq $buildTools) {
    throw 'No se encontraron apksigner, aapt2 y zipalign en Android build-tools.'
}
$apksigner = Join-Path $buildTools.FullName 'apksigner.bat'
$aapt2 = Join-Path $buildTools.FullName 'aapt2.exe'
$zipalign = Join-Path $buildTools.FullName 'zipalign.exe'

$apkSignature = & $apksigner verify --verbose --print-certs $apkOutput 2>&1
if ($LASTEXITCODE -ne 0) {
    throw "apksigner rechazó el APK:`n$($apkSignature -join "`n")"
}
$apkFingerprintMatch = [regex]::Match(
    ($apkSignature -join "`n"),
    'Signer #1 certificate SHA-256 digest:\s*([0-9a-f]+)',
    [Text.RegularExpressions.RegexOptions]::IgnoreCase)
if (-not $apkFingerprintMatch.Success -or
        $apkFingerprintMatch.Groups[1].Value.ToUpperInvariant() -ne $expectedFingerprint) {
    throw 'El APK no está firmado con la clave de subida esperada.'
}

$bundleSignature = & (Join-Path $jdk 'jarsigner.exe') -verify $bundleOutput 2>&1
if ($LASTEXITCODE -ne 0) {
    throw "jarsigner rechazó el AAB:`n$($bundleSignature -join "`n")"
}
$bundleCertificate = & (Join-Path $jdk 'keytool.exe') -printcert -jarfile $bundleOutput
if ($LASTEXITCODE -ne 0 -or
        (Get-CertificateFingerprint -Text $bundleCertificate) -ne $expectedFingerprint) {
    throw 'El AAB no está firmado con la clave de subida esperada.'
}

& $zipalign -c -P 16 -v 4 $apkOutput | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw 'El APK no supera la comprobación zipalign de 16 KiB.'
}

$badging = & $aapt2 dump badging $apkOutput
if ($LASTEXITCODE -ne 0) {
    throw 'aapt2 no pudo inspeccionar el APK.'
}
$badgingText = $badging -join "`n"
if ($badgingText -notmatch "package: name='com\.crystaltrails\.game' versionCode='$version' versionName='$version'" -or
        $badgingText -notmatch "sdkVersion:'24'" -or
        $badgingText -notmatch "targetSdkVersion:'36'" -or
        $badgingText -notmatch "native-code:.*'armeabi-v7a'" -or
        $badgingText -notmatch "native-code:.*'arm64-v8a'" -or
        $badgingText -match "native-code:.*'x86(_64)?'") {
    throw 'El APK no contiene el paquete, versión, target o arquitecturas esperados.'
}

$manifest = & $aapt2 dump xmltree $apkOutput --file AndroidManifest.xml
if ($LASTEXITCODE -ne 0) {
    throw 'aapt2 no pudo leer AndroidManifest.xml.'
}
$manifestText = $manifest -join "`n"
foreach ($requiredManifestValue in @(
        'android.permission.POST_NOTIFICATIONS',
        'android.permission.RECEIVE_BOOT_COMPLETED',
        'CrystalTrailsReminders',
        'ReminderReceiver',
        'ReminderBootReceiver')) {
    if (-not $manifestText.Contains($requiredManifestValue)) {
        throw "Falta en el manifest fusionado: $requiredManifestValue"
    }
}
if ($manifestText.Contains('android.permission.SCHEDULE_EXACT_ALARM')) {
    throw 'El paquete pide alarmas exactas aunque los recordatorios son inexactos.'
}
if ($manifestText.Contains('android.permission.USE_EXACT_ALARM')) {
    throw 'El paquete pide USE_EXACT_ALARM aunque los recordatorios son inexactos.'
}
if ($manifestText -match 'android:debuggable[^\r\n]*0xffffffff' -or
        $manifestText -match 'android:testOnly[^\r\n]*0xffffffff') {
    throw 'El APK release está marcado como debuggable o testOnly.'
}

& $gradle -p $bundleValidator --no-daemon validateBundle "-Pbundle=$bundleOutput"
if ($LASTEXITCODE -ne 0) {
    throw 'bundletool rechazó el AAB.'
}

$bundleEntries = & (Join-Path $jdk 'jar.exe') tf $bundleOutput
if ($LASTEXITCODE -ne 0 -or
        -not ($bundleEntries -match '^base/lib/armeabi-v7a/') -or
        -not ($bundleEntries -match '^base/lib/arm64-v8a/') -or
        ($bundleEntries -match '^base/lib/x86(_64)?/')) {
    throw 'El AAB no contiene exactamente las arquitecturas móviles esperadas.'
}

$artifacts = Get-Item -LiteralPath $apkOutput, $bundleOutput
$hashes = Get-FileHash -LiteralPath $apkOutput, $bundleOutput -Algorithm SHA256
$artifacts | Select-Object FullName, Length, LastWriteTime
[PSCustomObject]@{
    Version = $version
    Package = 'com.crystaltrails.game'
    MinSdk = 24
    TargetSdk = 36
    Architectures = 'armeabi-v7a, arm64-v8a'
    SignerMatchesUploadKey = $true
    ReminderAarSHA256 = $pluginHash.Hash
    Bundletool = '1.18.0 validate: OK'
}
$hashes | Select-Object Algorithm, Hash, Path
