param(
  [string] $OutputDirectory = ''
)

# Pixel art reproducible para los objetos jugables del Mundo 1.
#
# Conserva dimensiones, numero y orden de fotogramas de los enemigos para no tocar
# estados, velocidades, colisiones ni balance. La direccion visual es la del bosque:
# corteza, tierra, musgo y piedra, con cian luminoso reservado para electricidad y
# activacion, y ambar para peligro/recompensa.
#
# Salidas:
#   slug.png       64x12, 4 frames de 16x12
#   puddle.png     32x8,  2 frames de 16x8
#   bat.png        64x12, 4 frames de 16x12
#   shroom.png     48x16, 3 frames de 16x16
#   explosion.png  96x24, 4 frames de 24x24
#   checkpoint.png 32x32, 2 frames de 16x32
#   fragment.png   40x10, 4 frames de 10x10

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\pixelart.ps1"

$projectRoot = Split-Path $PSScriptRoot -Parent
if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
  $OutputDirectory = Join-Path $projectRoot 'assets\sprites'
} elseif (-not [System.IO.Path]::IsPathRooted($OutputDirectory)) {
  $OutputDirectory = Join-Path $projectRoot $OutputDirectory
}

# Paleta del Mundo 1.
$OUTLINE       = New-Color  26  20  32
$CRYSTAL_DARK  = New-Color  12  40  44
$VOID_DARK     = New-Color   9  16  28
$MOSS_DARK     = New-Color  60 133  56
$MOSS          = New-Color  92 176  74
$DIRT_DARK     = New-Color  92  61  43
$DIRT          = New-Color 122  84  58
$STONE_DARK    = New-Color  74  80  94
$STONE         = New-Color 110 116 130
$STONE_LIGHT   = New-Color 140 146 160
$ROOT_DARK     = New-Color 110  74  46
$ROOT_COLOR    = New-Color 150 106  66
$CYAN_DARK     = New-Color  29 138 128
$CYAN          = New-Color  47 184 168
$CRYSTAL       = New-Color 126 242 225
$CRYSTAL_LIGHT = New-Color 199 250 243
$SKIN_SHADOW   = New-Color 217 154 114
$ACCENT        = New-Color 242 225  76
$WHITE         = New-Color 255 255 255

function Set-Ellipse {
  param($Bmp, [int]$Cx, [int]$Cy, [int]$Rx, [int]$Ry, $Color)
  for ($y = $Cy - $Ry; $y -le $Cy + $Ry; $y++) {
    for ($x = $Cx - $Rx; $x -le $Cx + $Rx; $x++) {
      $dx = (($x + 0.5) - $Cx) / [double]$Rx
      $dy = (($y + 0.5) - $Cy) / [double]$Ry
      if (($dx * $dx + $dy * $dy) -le 1.0) {
        Set-Px $Bmp $x $y $Color
      }
    }
  }
}

function Set-Line {
  param($Bmp, [int]$X0, [int]$Y0, [int]$X1, [int]$Y1, $Color)
  $dx = [Math]::Abs($X1 - $X0)
  $sx = if ($X0 -lt $X1) { 1 } else { -1 }
  $dy = -[Math]::Abs($Y1 - $Y0)
  $sy = if ($Y0 -lt $Y1) { 1 } else { -1 }
  $err = $dx + $dy
  while ($true) {
    Set-Px $Bmp $X0 $Y0 $Color
    if ($X0 -eq $X1 -and $Y0 -eq $Y1) { break }
    $e2 = 2 * $err
    if ($e2 -ge $dy) { $err += $dy; $X0 += $sx }
    if ($e2 -le $dx) { $err += $dx; $Y0 += $sy }
  }
}

function Set-Diamond {
  param($Bmp, [int]$Cx, [int]$Cy, [int]$Radius, $Color)
  for ($y = -$Radius; $y -le $Radius; $y++) {
    $half = $Radius - [Math]::Abs($y)
    Set-Rect $Bmp ($Cx - $half) ($Cy + $y) (2 * $half + 1) 1 $Color
  }
}

function Test-Sheet {
  param(
    $Bmp,
    [string] $Name,
    [int] $FrameWidth,
    [int] $FrameHeight,
    [int] $Frames,
    [int] $MinimumVisiblePerFrame,
    [int] $MinimumColors = 5
  )
  if ($Bmp.Width -ne $FrameWidth * $Frames -or $Bmp.Height -ne $FrameHeight) {
    throw "$Name tiene $($Bmp.Width)x$($Bmp.Height); se esperaba " +
        "$($FrameWidth * $Frames)x$FrameHeight."
  }
  $alphas = @{}
  $colors = @{}
  $visible = New-Object int[] $Frames
  for ($y = 0; $y -lt $Bmp.Height; $y++) {
    for ($x = 0; $x -lt $Bmp.Width; $x++) {
      $c = $Bmp.GetPixel($x, $y)
      $alphas[[int]$c.A] = $true
      if ($c.A -gt 0) {
        $colors[[int]$c.ToArgb()] = $true
        $frame = [int][Math]::Floor($x / [double]$FrameWidth)
        $visible[$frame]++
      }
    }
  }
  $badAlpha = @($alphas.Keys | Where-Object { $_ -ne 0 -and $_ -ne 255 })
  if ($badAlpha.Count -gt 0) {
    throw "$Name contiene alpha suavizado: $($badAlpha -join ', ')."
  }
  for ($i = 0; $i -lt $Frames; $i++) {
    if ($visible[$i] -lt $MinimumVisiblePerFrame) {
      throw "$Name frame ${i}: solo $($visible[$i]) pixeles visibles."
    }
  }
  if ($colors.Count -lt $MinimumColors) {
    throw "${Name}: solo $($colors.Count) colores visibles."
  }
  "$Name`: frames $($visible -join '/'), $($colors.Count) colores, alpha " +
      "$(($alphas.Keys | Sort-Object) -join '/')"
}

function Save-Checked {
  param($Bmp, [string]$Name, [int]$FrameWidth, [int]$FrameHeight, [int]$Frames,
        [int]$MinimumVisiblePerFrame, [int]$MinimumColors = 5)
  Test-Sheet $Bmp $Name $FrameWidth $FrameHeight $Frames $MinimumVisiblePerFrame `
      $MinimumColors
  Save-Art $Bmp (Join-Path $OutputDirectory $Name)
}

# ---------------------------------------------------------------------------
# Babosa electrica: criatura de sotobosque, no bloque cian.
# ---------------------------------------------------------------------------

function Draw-SlugFrame {
  param($Bmp, [int]$Frame, [int]$Pulse)
  $ox = $Frame * 16
  $bob = if ($Frame % 2 -eq 0) { 0 } else { 1 }

  # Silueta baja e irregular. El sprite base mira a la izquierda, como exige
  # Enemy.flip_h (facing > 0).
  Set-Rect $Bmp ($ox + 3) (6 + $bob) 9 1 $OUTLINE
  Set-Rect $Bmp ($ox + 1) (7 + $bob) 12 1 $OUTLINE
  Set-Rect $Bmp ($ox + 0) (8 + $bob) 14 1 $OUTLINE
  Set-Rect $Bmp ($ox + 1) (9 + $bob) 14 1 $OUTLINE
  Set-Rect $Bmp ($ox + 3) (10 + $bob) 10 1 $OUTLINE
  Set-Px $Bmp ($ox + 3) (5 + $bob) $OUTLINE
  Set-Px $Bmp ($ox + 5) (5 + $bob) $OUTLINE
  Set-Rect $Bmp ($ox + 2) (7 + $bob) 10 1 $STONE_DARK
  Set-Rect $Bmp ($ox + 1) (8 + $bob) 12 1 $DIRT_DARK
  Set-Rect $Bmp ($ox + 2) (9 + $bob) 12 1 $MOSS_DARK
  Set-Rect $Bmp ($ox + 4) (10 + $bob) 8 1 $CYAN_DARK

  # Cabeza musgosa, dos antenas y ojo ambar. La forma indica orientacion aunque
  # el usuario no distinga el color.
  Set-Rect $Bmp ($ox + 1) (7 + $bob) 5 3 $MOSS_DARK
  Set-Rect $Bmp ($ox + 1) (8 + $bob) 4 2 $MOSS
  Set-Rect $Bmp ($ox + 2) (7 + $bob) 4 1 $MOSS
  Set-Px $Bmp ($ox + 2) (5 + $bob) $MOSS
  Set-Px $Bmp ($ox + 4) (5 + $bob) $MOSS
  Set-Px $Bmp ($ox + 2) (6 + $bob) $OUTLINE
  Set-Px $Bmp ($ox + 4) (6 + $bob) $OUTLINE
  Set-Px $Bmp ($ox + 2) (7 + $bob) $ACCENT

  # Placa dorsal de corteza y vena electrica que late.
  Set-Rect $Bmp ($ox + 7) (5 + $bob) 5 3 $OUTLINE
  Set-Rect $Bmp ($ox + 8) (5 + $bob) 3 2 $ROOT_COLOR
  Set-Px $Bmp ($ox + 9) (5 + $bob) $DIRT
  Set-Line $Bmp ($ox + 5) (8 + $bob) ($ox + 12) (9 + $bob) $CYAN
  $sparkX = 6 + ($Pulse % 4) * 2
  Set-Px $Bmp ($ox + $sparkX) (6 + $bob) $CRYSTAL
  Set-Px $Bmp ($ox + $sparkX + 1) (5 + $bob) $CRYSTAL_LIGHT
  Set-Px $Bmp ($ox + 14) (9 + $bob) $MOSS
}

$slug = New-Canvas 64 12
try {
  for ($f = 0; $f -lt 4; $f++) { Draw-SlugFrame $slug $f $f }
  Save-Checked $slug 'slug.png' 16 12 4 55 9
} finally { $slug.Dispose() }

# Charco de savia electrica: misma zona de peligro, ahora con borde organico.
$puddle = New-Canvas 32 8
try {
  for ($f = 0; $f -lt 2; $f++) {
    $ox = $f * 16
    Set-Rect $puddle ($ox + 2) 5 12 2 $OUTLINE
    Set-Rect $puddle ($ox + 4) 4 8 3 $CRYSTAL_DARK
    Set-Rect $puddle ($ox + 3) 5 10 1 $CYAN_DARK
    Set-Rect $puddle ($ox + 5) 4 6 1 $CYAN
    Set-Px $puddle ($ox + 7 + $f * 2) 3 $CRYSTAL
    Set-Px $puddle ($ox + 8 + $f * 2) 2 $CRYSTAL_LIGHT
    Set-Px $puddle ($ox + 1) 6 $MOSS_DARK
    Set-Px $puddle ($ox + 14) 6 $ROOT_DARK
  }
  Save-Checked $puddle 'puddle.png' 16 8 2 24 7
} finally { $puddle.Dispose() }

# ---------------------------------------------------------------------------
# Murcielago de corteza: alas-hoja y nucleo cian.
# ---------------------------------------------------------------------------

function Draw-WingSpans {
  param($Bmp, [int]$Ox, [object[]]$Spans)
  foreach ($span in $Spans) {
    $y = [int]$span[0]
    $x0 = [int]$span[1]
    $x1 = [int]$span[2]
    Set-Rect $Bmp ($Ox + $x0) $y ($x1 - $x0 + 1) 1 $OUTLINE
    # Espejo derecho de la misma ala.
    Set-Rect $Bmp ($Ox + 15 - $x1) $y ($x1 - $x0 + 1) 1 $OUTLINE
    if ($x1 - $x0 -ge 2) {
      Set-Rect $Bmp ($Ox + $x0 + 1) $y ($x1 - $x0 - 1) 1 $MOSS_DARK
      Set-Rect $Bmp ($Ox + 16 - $x1) $y ($x1 - $x0 - 1) 1 $MOSS_DARK
    }
  }
}

function Draw-BatFrame {
  param($Bmp, [int]$Frame)
  $ox = $Frame * 16
  $poses = @(
    @(@(1,1,4), @(2,1,5), @(3,2,6), @(4,3,6), @(5,4,7)),
    @(@(3,0,5), @(4,0,6), @(5,1,6), @(6,2,7)),
    @(@(5,2,7), @(6,1,6), @(7,1,5), @(8,2,5), @(9,3,4)),
    @(@(2,2,6), @(3,1,6), @(4,0,6), @(5,2,7))
  )
  $spans = $poses[$Frame]
  Draw-WingSpans $Bmp $ox $spans

  # Nervaduras de corteza: rompen la masa verde y enlazan ala con cuerpo.
  $outerY = [int]$spans[0][0]
  $outerX = [int]$spans[0][1]
  Set-Line $Bmp ($ox + 7) 5 ($ox + $outerX + 1) $outerY $ROOT_COLOR
  Set-Line $Bmp ($ox + 8) 5 ($ox + 14 - $outerX) $outerY $ROOT_COLOR
  Set-Px $Bmp ($ox + 2) ($outerY + 1) $STONE_LIGHT
  Set-Px $Bmp ($ox + 13) ($outerY + 1) $STONE_LIGHT

  # Cuerpo de semilla acorazada y ojos cian.
  Set-Rect $Bmp ($ox + 6) 3 4 7 $OUTLINE
  Set-Rect $Bmp ($ox + 7) 4 2 5 $DIRT_DARK
  Set-Px $Bmp ($ox + 7) 5 $ROOT_COLOR
  Set-Px $Bmp ($ox + 8) 6 $STONE
  Set-Px $Bmp ($ox + 7) 3 $CRYSTAL
  Set-Px $Bmp ($ox + 8) 3 $CRYSTAL_LIGHT
  Set-Px $Bmp ($ox + 6) 4 $CYAN
  Set-Px $Bmp ($ox + 9) 4 $CYAN
  Set-Px $Bmp ($ox + 7) 10 $OUTLINE
  Set-Px $Bmp ($ox + 8) 10 $OUTLINE
}

$bat = New-Canvas 64 12
try {
  for ($f = 0; $f -lt 4; $f++) { Draw-BatFrame $bat $f }
  Save-Checked $bat 'bat.png' 16 12 4 32 9
} finally { $bat.Dispose() }

# ---------------------------------------------------------------------------
# Hongo explosivo: tres siluetas de telegrafia y explosion de esporas.
# ---------------------------------------------------------------------------

function Draw-ShroomFrame {
  param($Bmp, [int]$Frame)
  $ox = $Frame * 16
  $capTop = @(3, 2, 1)[$Frame]

  # Tallo enraizado.
  Set-Rect $Bmp ($ox + 5) 8 6 7 $OUTLINE
  Set-Rect $Bmp ($ox + 6) 9 4 5 $STONE_DARK
  Set-Rect $Bmp ($ox + 6) 9 2 4 $STONE_LIGHT
  Set-Rect $Bmp ($ox + 4) 14 8 2 $OUTLINE
  Set-Px $Bmp ($ox + 5) 13 $ROOT_COLOR
  Set-Px $Bmp ($ox + 10) 13 $ROOT_DARK

  # Capucha terrosa, mas grande en cada estado. Cada fila tiene un ancho distinto:
  # no hay un rectangulo oculto debajo de la seta.
  if ($Frame -eq 0) {
    Set-Rect $Bmp ($ox + 6) 3 4 1 $OUTLINE
    Set-Rect $Bmp ($ox + 4) 4 8 1 $OUTLINE
    Set-Rect $Bmp ($ox + 3) 5 10 2 $OUTLINE
    Set-Rect $Bmp ($ox + 2) 7 12 1 $OUTLINE
    Set-Rect $Bmp ($ox + 4) 8 8 1 $OUTLINE
    Set-Rect $Bmp ($ox + 6) 4 4 1 $ROOT_COLOR
    Set-Rect $Bmp ($ox + 4) 5 8 2 $DIRT_DARK
    Set-Rect $Bmp ($ox + 3) 7 10 1 $ROOT_COLOR
    Set-Rect $Bmp ($ox + 5) 5 3 1 $SKIN_SHADOW
  } elseif ($Frame -eq 1) {
    Set-Rect $Bmp ($ox + 6) 2 5 1 $OUTLINE
    Set-Rect $Bmp ($ox + 4) 3 9 1 $OUTLINE
    Set-Rect $Bmp ($ox + 3) 4 11 2 $OUTLINE
    Set-Rect $Bmp ($ox + 2) 6 13 2 $OUTLINE
    Set-Rect $Bmp ($ox + 3) 8 11 2 $OUTLINE
    Set-Rect $Bmp ($ox + 6) 3 5 1 $ROOT_COLOR
    Set-Rect $Bmp ($ox + 4) 4 9 2 $DIRT_DARK
    Set-Rect $Bmp ($ox + 3) 6 11 2 $ROOT_COLOR
    Set-Rect $Bmp ($ox + 4) 8 9 1 $DIRT_DARK
    Set-Rect $Bmp ($ox + 5) 4 3 1 $SKIN_SHADOW
  } else {
    Set-Rect $Bmp ($ox + 6) 1 5 1 $OUTLINE
    Set-Rect $Bmp ($ox + 4) 2 9 1 $OUTLINE
    Set-Rect $Bmp ($ox + 2) 3 13 2 $OUTLINE
    Set-Rect $Bmp ($ox + 1) 5 14 4 $OUTLINE
    Set-Rect $Bmp ($ox + 2) 9 12 2 $OUTLINE
    Set-Rect $Bmp ($ox + 6) 2 5 1 $ROOT_COLOR
    Set-Rect $Bmp ($ox + 4) 3 9 2 $DIRT_DARK
    Set-Rect $Bmp ($ox + 2) 5 12 3 $ROOT_COLOR
    Set-Rect $Bmp ($ox + 3) 8 10 2 $DIRT_DARK
    Set-Rect $Bmp ($ox + 5) 3 3 1 $SKIN_SHADOW
  }

  # Musgo y pustulas: en telegrafia pasan de ambar a blanco-cian.
  Set-Rect $Bmp ($ox + 3) ($capTop + 2) 3 2 $MOSS_DARK
  Set-Rect $Bmp ($ox + 4) ($capTop + 2) 2 1 $MOSS
  Set-Px $Bmp ($ox + 11) ($capTop + 3) $MOSS_DARK
  Set-Px $Bmp ($ox + 12) ($capTop + 4) $MOSS
  $warning = if ($Frame -eq 0) { $ACCENT } elseif ($Frame -eq 1) { $CRYSTAL } `
      else { $CRYSTAL_LIGHT }
  Set-Rect $Bmp ($ox + 7) ($capTop + 1) 2 2 $warning
  Set-Px $Bmp ($ox + 3 + $Frame) ($capTop + 3) $ACCENT
  Set-Px $Bmp ($ox + 12 - $Frame) ($capTop + 2) $warning
  # Gills y pequeñas raices cuelgan del borde; rompen la barra horizontal.
  Set-Rect $Bmp ($ox + 4) (8 + $Frame) 2 2 $ROOT_DARK
  Set-Px $Bmp ($ox + 5) (9 + $Frame) $ROOT_COLOR
  Set-Rect $Bmp ($ox + 10) (8 + $Frame) 2 2 $DIRT_DARK
  Set-Px $Bmp ($ox + 10) (9 + $Frame) $ROOT_COLOR
  if ($Frame -eq 2) {
    Set-Px $Bmp ($ox + 1) 8 $CYAN
    Set-Px $Bmp ($ox + 14) 7 $CYAN
    Set-Px $Bmp ($ox + 8) 12 $ACCENT
  }
}

$shroom = New-Canvas 48 16
try {
  for ($f = 0; $f -lt 3; $f++) { Draw-ShroomFrame $shroom $f }
  Save-Checked $shroom 'shroom.png' 16 16 3 65 10
} finally { $shroom.Dispose() }

function Draw-Spore {
  param($Bmp, [int]$Cx, [int]$Cy, [int]$Radius, $Outer, $Inner)
  Set-Disc $Bmp $Cx $Cy ($Radius + 1) $OUTLINE
  Set-Disc $Bmp ($Cx - 1) ($Cy - 1) $Radius $Outer
  if ($Radius -ge 2) {
    Set-Disc $Bmp ($Cx - 1) ($Cy - 2) ([Math]::Max(1, $Radius - 2)) $Inner
  }
}

$explosion = New-Canvas 96 24
try {
  # 0: nucleo comprimido.
  Draw-Spore $explosion 12 12 4 $ROOT_COLOR $ACCENT
  Set-Diamond $explosion 12 11 2 $CRYSTAL_LIGHT

  # 1: primeras bolsas de esporas.
  $o = 24
  Draw-Spore $explosion ($o + 8) 12 4 $ROOT_COLOR $ACCENT
  Draw-Spore $explosion ($o + 15) 10 5 $SKIN_SHADOW $CRYSTAL
  Draw-Spore $explosion ($o + 13) 16 4 $DIRT $ACCENT
  Set-Px $explosion ($o + 4) 6 $MOSS
  Set-Px $explosion ($o + 20) 17 $CYAN

  # 2: expansion maxima, silueta lobulada.
  $o = 48
  Draw-Spore $explosion ($o + 7) 8 5 $ROOT_COLOR $ACCENT
  Draw-Spore $explosion ($o + 16) 8 4 $SKIN_SHADOW $CRYSTAL
  Draw-Spore $explosion ($o + 6) 17 4 $DIRT $ACCENT
  Draw-Spore $explosion ($o + 16) 16 6 $ROOT_COLOR $CRYSTAL_LIGHT
  Set-Diamond $explosion ($o + 12) 12 4 $ACCENT
  Set-Diamond $explosion ($o + 12) 12 2 $WHITE
  Set-Px $explosion ($o + 2) 3 $MOSS
  Set-Px $explosion ($o + 22) 4 $CYAN
  Set-Px $explosion ($o + 21) 20 $ROOT_COLOR

  # 3: esporas separadas; desaparece el nucleo, pero no mediante alpha suavizado.
  $o = 72
  Draw-Spore $explosion ($o + 4) 5 2 $DIRT $ACCENT
  Draw-Spore $explosion ($o + 18) 4 2 $SKIN_SHADOW $CRYSTAL
  Draw-Spore $explosion ($o + 3) 17 2 $ROOT_COLOR $ACCENT
  Draw-Spore $explosion ($o + 20) 18 2 $CYAN_DARK $CRYSTAL
  Draw-Spore $explosion ($o + 10) 2 1 $MOSS $MOSS
  Draw-Spore $explosion ($o + 13) 21 1 $DIRT $ACCENT
  Set-Px $explosion ($o + 8) 11 $CRYSTAL_LIGHT
  Set-Px $explosion ($o + 15) 12 $ACCENT
  Set-Px $explosion ($o + 11) 15 $MOSS
  Save-Checked $explosion 'explosion.png' 24 24 4 55 10
} finally { $explosion.Dispose() }

# ---------------------------------------------------------------------------
# Checkpoint: menhir enraizado, runa apagada/activa.
# ---------------------------------------------------------------------------

function Draw-CheckpointFrame {
  param($Bmp, [int]$Frame)
  $ox = $Frame * 16

  # Raices de apoyo y poste de corteza.
  Set-Rect $Bmp ($ox + 3) 29 10 3 $OUTLINE
  Set-Rect $Bmp ($ox + 4) 29 8 2 $ROOT_DARK
  Set-Px $Bmp ($ox + 2) 31 $ROOT_COLOR
  Set-Px $Bmp ($ox + 13) 31 $ROOT_COLOR
  Set-Rect $Bmp ($ox + 6) 13 5 18 $OUTLINE
  Set-Rect $Bmp ($ox + 7) 14 3 16 $ROOT_DARK
  Set-Line $Bmp ($ox + 8) 15 ($ox + 8) 29 $ROOT_COLOR
  Set-Line $Bmp ($ox + 7) 20 ($ox + 4) 24 $OUTLINE
  Set-Line $Bmp ($ox + 8) 20 ($ox + 5) 24 $ROOT_COLOR
  Set-Line $Bmp ($ox + 10) 22 ($ox + 12) 26 $OUTLINE
  Set-Line $Bmp ($ox + 9) 22 ($ox + 11) 26 $ROOT_COLOR
  Set-Px $Bmp ($ox + 9) 19 $DIRT
  Set-Px $Bmp ($ox + 7) 24 $DIRT

  # Losa irregular, construida fila a fila: no hay un cartel rectangular oculto.
  Set-Px $Bmp ($ox + 4) 3 $OUTLINE
  Set-Px $Bmp ($ox + 11) 3 $OUTLINE
  Set-Rect $Bmp ($ox + 3) 4 10 1 $OUTLINE
  Set-Rect $Bmp ($ox + 2) 5 12 2 $OUTLINE
  Set-Rect $Bmp ($ox + 1) 7 14 5 $OUTLINE
  Set-Rect $Bmp ($ox + 2) 12 12 2 $OUTLINE
  Set-Rect $Bmp ($ox + 4) 14 8 1 $OUTLINE
  Set-Rect $Bmp ($ox + 4) 5 8 2 $STONE_DARK
  Set-Rect $Bmp ($ox + 3) 7 10 5 $STONE_DARK
  Set-Rect $Bmp ($ox + 4) 12 8 2 $STONE_DARK
  Set-Rect $Bmp ($ox + 4) 6 7 3 $STONE
  Set-Rect $Bmp ($ox + 5) 5 5 2 $STONE_LIGHT
  Set-Px $Bmp ($ox + 12) 8 $DIRT
  Set-Px $Bmp ($ox + 3) 11 $ROOT_COLOR

  # Musgo superior y raiz que cruza la piedra.
  Set-Rect $Bmp ($ox + 4) 3 4 2 $MOSS_DARK
  Set-Rect $Bmp ($ox + 5) 3 3 1 $MOSS
  Set-Rect $Bmp ($ox + 10) 4 3 2 $MOSS_DARK
  Set-Px $Bmp ($ox + 11) 4 $MOSS
  Set-Line $Bmp ($ox + 4) 12 ($ox + 7) 14 $ROOT_COLOR

  # Runa con forma distinta en ambos estados, no solo distinto color.
  if ($Frame -eq 0) {
    Set-Diamond $Bmp ($ox + 8) 9 3 $CRYSTAL_DARK
    Set-Diamond $Bmp ($ox + 8) 9 1 $CYAN_DARK
  } else {
    Set-Px $Bmp ($ox + 8) 4 $CRYSTAL
    Set-Px $Bmp ($ox + 3) 9 $CYAN
    Set-Px $Bmp ($ox + 13) 9 $CYAN
    Set-Diamond $Bmp ($ox + 8) 9 4 $CRYSTAL_DARK
    Set-Diamond $Bmp ($ox + 8) 9 3 $CYAN
    Set-Diamond $Bmp ($ox + 7) 8 2 $CRYSTAL
    Set-Px $Bmp ($ox + 7) 7 $CRYSTAL_LIGHT
    Set-Px $Bmp ($ox + 6) 7 $WHITE
  }
}

$checkpoint = New-Canvas 32 32
try {
  Draw-CheckpointFrame $checkpoint 0
  Draw-CheckpointFrame $checkpoint 1
  Save-Checked $checkpoint 'checkpoint.png' 16 32 2 145 12
} finally { $checkpoint.Dispose() }

# Fragmento de energia: 10x10 por frame (antes 8x8). El nodo conserva su colision
# de 9x9 y el HUD sigue cabiendo; en el mapa, el escalado entero x2 lo deja en 20x20.
function Draw-FragmentFrame {
  param($Bmp, [int]$Frame)
  $ox = $Frame * 10
  $shift = @(0, 1, 0, -1)[$Frame]
  Set-Diamond $Bmp ($ox + 5) 5 4 $OUTLINE
  Set-Diamond $Bmp ($ox + 5) 5 3 $DIRT_DARK
  Set-Diamond $Bmp ($ox + 5 + $shift) 5 2 $ACCENT
  Set-Px $Bmp ($ox + 4 + $shift) 3 $CRYSTAL_LIGHT
  Set-Px $Bmp ($ox + 5 + $shift) 3 $WHITE
  Set-Px $Bmp ($ox + 3) 6 $ROOT_COLOR
  Set-Px $Bmp ($ox + 6) 7 $SKIN_SHADOW
}

$fragment = New-Canvas 40 10
try {
  for ($f = 0; $f -lt 4; $f++) { Draw-FragmentFrame $fragment $f }
  Save-Checked $fragment 'fragment.png' 10 10 4 38 7
} finally { $fragment.Dispose() }

# Previews con vecino mas proximo, fuera del paquete Android.
$previewDir = Join-Path $projectRoot 'builds\world1_entity_previews'
if (-not (Test-Path $previewDir)) {
  New-Item -ItemType Directory -Force -Path $previewDir | Out-Null
}
foreach ($entry in @(
    @('slug.png', 8), @('puddle.png', 8), @('bat.png', 8),
    @('shroom.png', 8), @('explosion.png', 4),
    @('checkpoint.png', 6), @('fragment.png', 8))) {
  Export-Zoom -Source (Join-Path $OutputDirectory $entry[0]) `
      -Target (Join-Path $previewDir $entry[0]) -Scale ([int]$entry[1]) `
      -Background $VOID_DARK
}

"Generacion terminada: $OutputDirectory"
