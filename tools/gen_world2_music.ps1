param([string]$OutputDir = "assets/audio/music")

function Write-ChiptuneWav {
    param([string]$Path, [double[]]$Notes, [double]$Tempo, [bool]$Boss)
    $rate = 22050
    $beats = 16
    $seconds = 60.0 / $Tempo * $beats
    $samples = [int]($seconds * $rate)
    $data = New-Object byte[] ($samples * 2)
    $phase = 0.0
    $bellPhase = 0.0
    for ($i = 0; $i -lt $samples; $i++) {
        $t = $i / [double]$rate
        $beat = $t * $Tempo / 60.0
        $step = [int][math]::Floor($beat * 2.0) % $Notes.Length
        $freq = $Notes[$step]
        $phase += $freq / $rate
        $bellPhase += ($freq * 2.0) / $rate
        $within = ($beat * 2.0) - [math]::Floor($beat * 2.0)
        $env = [math]::Exp(-4.0 * $within)
        $square = if (($phase % 1.0) -lt 0.5) { 1.0 } else { -1.0 }
        $bell = [math]::Sin(2.0 * [math]::PI * $bellPhase) * $env
        $bassFreq = if ($Boss) { 55.0 } else { 73.42 }
        $bass = if ((($t * $bassFreq) % 1.0) -lt 0.5) { 1.0 } else { -1.0 }
        $wind = [math]::Sin(2.0 * [math]::PI * 0.11 * $t) * 0.05
        $mix = $square * 0.13 + $bell * 0.22 + $bass * $(if ($Boss) {0.16} else {0.08}) + $wind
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
Write-ChiptuneWav (Join-Path $OutputDir "theme_ice.wav") `
    @(440.0, 554.37, 659.25, 880.0, 739.99, 659.25, 554.37, 493.88, 440.0, 659.25, 830.61, 987.77, 880.0, 739.99, 659.25, 554.37) 118 $false
Write-ChiptuneWav (Join-Path $OutputDir "theme_ice_boss.wav") `
    @(110.0, 138.59, 164.81, 123.47, 110.0, 185.0, 164.81, 138.59, 103.83, 123.47, 155.56, 185.0, 207.65, 185.0, 155.56, 123.47) 148 $true
