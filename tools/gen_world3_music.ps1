param([string]$OutputDir = "assets/audio/music")

# Temas de las Tierras Volcanicas.
#
# Los diez niveles sonaban con `theme_ice.wav`. No era un descuido de mezcla: el tema
# del hielo son campanas brillantes en modo mayor a 118, o sea exactamente lo contrario
# de lo que pide un mundo que castiga quedarse quieto. Un bioma no esta terminado
# mientras suene el del bioma anterior.
#
# Se construye con el mismo motor que el del Mundo 2 -cuadrada, campana, bajo- y se
# separa de el en las tres cosas que de verdad cambian el caracter:
#
#   MODO: frigio sobre re. La segunda menor es el intervalo que suena a amenaza sin
#         necesidad de ir mas rapido.
#   REGISTRO: la melodia baja una octava. El hielo canta arriba porque es aire; el
#         volcan pesa.
#   FONDO: donde el hielo llevaba un seno lento de viento, aqui va un RETUMBO -ruido
#         filtrado paso bajo-. El viento silba y la caldera gruñe.
function Write-VolcanoWav {
    param([string]$Path, [double[]]$Notes, [double]$Tempo, [bool]$Boss)
    $rate = 22050
    $beats = 16
    $seconds = 60.0 / $Tempo * $beats
    $samples = [int]($seconds * $rate)
    $data = New-Object byte[] ($samples * 2)
    $phase = 0.0
    $subPhase = 0.0
    $rumble = 0.0
    # Semilla fija: el tema tiene que salir identico en cada generacion o el WAV
    # cambia de bytes sin cambiar de musica y ensucia el historial.
    $random = New-Object System.Random 60313
    for ($i = 0; $i -lt $samples; $i++) {
        $t = $i / [double]$rate
        $beat = $t * $Tempo / 60.0
        $step = [int][math]::Floor($beat * 2.0) % $Notes.Length
        $freq = $Notes[$step]
        $phase += $freq / $rate
        $subPhase += ($freq * 0.5) / $rate
        $within = ($beat * 2.0) - [math]::Floor($beat * 2.0)
        # Ataque seco y caida corta: una nota que se sostiene suena a organo, y el
        # ritmo es lo que empuja a no pararse.
        $env = [math]::Exp(-5.5 * $within)

        # Diente de sierra por suma parcial: mas aspero que la cuadrada del hielo.
        $saw = 2.0 * (($phase % 1.0)) - 1.0
        $sub = if ((($subPhase % 1.0)) -lt 0.5) { 1.0 } else { -1.0 }
        $bassFreq = if ($Boss) { 41.20 } else { 55.0 }
        $bass = 2.0 * ((($t * $bassFreq) % 1.0)) - 1.0

        # Retumbo: ruido blanco pasado por un paso bajo de un polo. El coeficiente
        # bajo deja solo la parte grave, que es lo que se siente como masa.
        $noise = $random.NextDouble() * 2.0 - 1.0
        $rumble = $rumble * 0.985 + $noise * 0.015
        $rumbleGain = if ($Boss) { 2.6 } else { 1.7 }

        $mix = $saw * 0.11 * $env + $sub * 0.10 * $env `
            + $bass * $(if ($Boss) { 0.20 } else { 0.12 }) `
            + $rumble * $rumbleGain
        $value = [int16]([math]::Max(-1.0, [math]::Min(1.0, $mix)) * 28000)
        [BitConverter]::GetBytes($value).CopyTo($data, $i * 2)
    }
    $stream = [IO.File]::Open($Path, [IO.FileMode]::Create)
    $writer = New-Object IO.BinaryWriter($stream)
    $writer.Write([Text.Encoding]::ASCII.GetBytes("RIFF"))
    $writer.Write([int](36 + $data.Length))
    $writer.Write([Text.Encoding]::ASCII.GetBytes("WAVEfmt "))
    $writer.Write([int]16)
    $writer.Write([int16]1)
    $writer.Write([int16]1)
    $writer.Write([int]$rate)
    $writer.Write([int]($rate * 2))
    $writer.Write([int16]2)
    $writer.Write([int16]16)
    $writer.Write([Text.Encoding]::ASCII.GetBytes("data"))
    $writer.Write([int]$data.Length)
    $writer.Write($data)
    $writer.Close()
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null

# Frigio sobre re: re, mib, fa, sol, la, sib, do. La frase sube y cae de golpe.
Write-VolcanoWav (Join-Path $OutputDir "theme_volcano.wav") `
    @(146.83, 155.56, 174.61, 196.00, 220.00, 196.00, 174.61, 155.56,
      146.83, 174.61, 233.08, 220.00, 196.00, 174.61, 155.56, 146.83) 132 $false

# El jefe baja otra octava y aprieta a 152. Mismo modo: es el mismo sitio, mas cerca.
Write-VolcanoWav (Join-Path $OutputDir "theme_volcano_boss.wav") `
    @(73.42, 77.78, 87.31, 73.42, 98.00, 87.31, 77.78, 73.42,
      110.00, 98.00, 87.31, 77.78, 116.54, 110.00, 98.00, 87.31) 152 $true

foreach ($name in @('theme_volcano.wav', 'theme_volcano_boss.wav')) {
    $file = Get-Item (Join-Path $OutputDir $name)
    "{0,-28} {1,8:N1} KB" -f $file.Name, ($file.Length / 1KB)
}
