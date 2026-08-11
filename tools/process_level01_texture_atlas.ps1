# Convierte el atlas de trabajo con fondo magenta en una fuente RGBA limpia.
#
# El generador de imagen introduce pequeñas variaciones alrededor del #FF00FF,
# así que no basta con borrar un color exacto. Se estima el croma desde el borde
# completo, se aplica una máscara suave por distancia RGB y se elimina el color
# del fondo de los píxeles de contorno.

param(
  [Alias('Source')]
  [string]$SourceAsset = 'assets\concepts\level01_texture_atlas\forest_decal_atlas_chroma.png',
  [Alias('Output')]
  [string]$OutputAsset = 'assets\concepts\level01_texture_atlas\forest_decal_atlas_alpha.png'
)

. "$PSScriptRoot\pixelart.ps1"

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$sourcePath = if ([System.IO.Path]::IsPathRooted($SourceAsset)) {
  $SourceAsset
} else {
  Join-Path $root $SourceAsset
}
$outputPath = if ([System.IO.Path]::IsPathRooted($OutputAsset)) {
  $OutputAsset
} else {
  Join-Path $root $OutputAsset
}

if (-not (Test-Path -LiteralPath $sourcePath)) {
  throw "Falta el atlas fuente: $sourcePath"
}

$source = [System.Drawing.Bitmap]::new($sourcePath)
$sourceWidth = $source.Width
$sourceHeight = $source.Height
$border = 8
$sumR = 0L; $sumG = 0L; $sumB = 0L; $samples = 0L
for ($y = 0; $y -lt $source.Height; $y++) {
  for ($x = 0; $x -lt $source.Width; $x++) {
    if ($x -ge $border -and $x -lt $source.Width - $border -and
        $y -ge $border -and $y -lt $source.Height - $border) { continue }
    $pixel = $source.GetPixel($x, $y)
    $sumR += $pixel.R; $sumG += $pixel.G; $sumB += $pixel.B; $samples++
  }
}
$keyR = $sumR / [double]$samples
$keyG = $sumG / [double]$samples
$keyB = $sumB / [double]$samples

$transparentDistance = 62.0
$opaqueDistance = 205.0
$output = New-Canvas $source.Width $source.Height
$transparent = 0L; $partial = 0L; $opaque = 0L

for ($y = 0; $y -lt $source.Height; $y++) {
  for ($x = 0; $x -lt $source.Width; $x++) {
    $pixel = $source.GetPixel($x, $y)
    $dr = $pixel.R - $keyR
    $dg = $pixel.G - $keyG
    $db = $pixel.B - $keyB
    $distance = [Math]::Sqrt($dr * $dr + $dg * $dg + $db * $db)

    if ($distance -le $transparentDistance) {
      $transparent++
      continue
    }

    if ($distance -ge $opaqueDistance) {
      $outR = [int]$pixel.R; $outG = [int]$pixel.G; $outB = [int]$pixel.B
      $magentaExcess = [Math]::Min($outR, $outB) - $outG
      if ($magentaExcess -gt 80) {
        # Variaciones oscuras del propio croma: se convierten en contorno neutro.
        $neutral = [Math]::Min(45, [int]($outG * 0.8 + 8))
        $outR = $neutral + 6; $outG = $neutral + 4; $outB = $neutral
      } elseif ($magentaExcess -gt 35) {
        $outR = [Math]::Min($outR, $outG + 12)
        $outB = [Math]::Min($outB, $outG + 10)
      }
      if ([Math]::Min($outR, $outB) - $outG -gt 10) {
        # El azul es la parte del derrame que convierte un borde cálido en violeta.
        $outB = [Math]::Min($outB, $outG + 6)
      }
      Set-Px $output $x $y (New-Color $outR $outG $outB 255)
      $opaque++
      continue
    }

    $t = ($distance - $transparentDistance) /
      ($opaqueDistance - $transparentDistance)
    # Smoothstep: conserva el pixel art opaco y suaviza solo el halo de croma.
    $alpha01 = $t * $t * (3.0 - 2.0 * $t)
    $alpha = [Math]::Max(1, [Math]::Min(254, [int][Math]::Round($alpha01 * 255.0)))

    # Desmezcla el color de fondo estimado para que no quede un filo magenta.
    $outR = [int][Math]::Round(($pixel.R - (1.0 - $alpha01) * $keyR) /
      [Math]::Max(0.02, $alpha01))
    $outG = [int][Math]::Round(($pixel.G - (1.0 - $alpha01) * $keyG) /
      [Math]::Max(0.02, $alpha01))
    $outB = [int][Math]::Round(($pixel.B - (1.0 - $alpha01) * $keyB) /
      [Math]::Max(0.02, $alpha01))
    $outR = [Math]::Max(0, [Math]::Min(255, $outR))
    $outG = [Math]::Max(0, [Math]::Min(255, $outG))
    $outB = [Math]::Max(0, [Math]::Min(255, $outB))
    if ($alpha -lt 64) {
      $transparent++
      continue
    }
    $magentaExcess = [Math]::Min($outR, $outB) - $outG
    if ($magentaExcess -gt 80) {
      $neutral = [Math]::Min(45, [int]($outG * 0.8 + 8))
      $outR = $neutral + 6; $outG = $neutral + 4; $outB = $neutral
    } elseif ($magentaExcess -gt 35) {
      $outR = [Math]::Min($outR, $outG + 12)
      $outB = [Math]::Min($outB, $outG + 10)
    }
    if ([Math]::Min($outR, $outB) - $outG -gt 10) {
      $outB = [Math]::Min($outB, $outG + 6)
    }
    # La fuente es pixel art: el borde final debe ser duro, no semitransparente.
    Set-Px $output $x $y (New-Color $outR $outG $outB 255)
    $partial++
  }
}

$source.Dispose()
Save-Art $output $outputPath

$lastX = $output.Width - 1
$lastY = $output.Height - 1
foreach ($point in @(@(0, 0), @($lastX, 0), @(0, $lastY), @($lastX, $lastY))) {
  if ((Get-Px $output $point[0] $point[1]).A -ne 0) {
    $output.Dispose()
    throw "La esquina $($point[0]),$($point[1]) no quedó transparente"
  }
}

$total = $output.Width * $output.Height
$output.Dispose()

"Atlas RGBA: {0}x{1}; key {2:N1},{3:N1},{4:N1}; transparente {5:P1}; borde endurecido {6:P1}; opaco {7:P1}" -f `
  $sourceWidth, $sourceHeight, $keyR, $keyG, $keyB, ($transparent / $total), `
  ($partial / $total), ($opaque / $total)
