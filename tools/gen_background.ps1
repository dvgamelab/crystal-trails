# Genera las capas de fondo a 2x. Segundo intento, con el enfoque corregido.
#
# Uso:  powershell -ExecutionPolicy Bypass -File tools\gen_background.ps1
#
# QUE FALLO LA PRIMERA VEZ, porque condiciona todo lo de aqui. Las montanas se sacaban
# sumando cuatro octavas de ruido y salian LOMAS, no cumbres: manchas azules difusas
# sin silueta reconocible, peores que el fondo plano que sustituian.
#
# La conclusion, y la regla de este archivo: una montana no es ruido. Es una silueta
# con INTENCION — aristas rectas, caras planas grandes, una cumbre dominante y las
# demas subordinadas. Eso se COMPONE. El ruido solo sirve para romper el borde y meter
# grano, nunca para decidir la forma.
#
# Las otras dos lecciones del intento fallido, tambien aplicadas:
#   - La niebla se comia el contraste. Con haze alto la silueta desaparece contra el
#     cielo. Aqui se limita a 0,45 y se aplica sobre formas que ya son fuertes.
#   - Las nubes por umbral son manchas. Un cumulo tiene base plana y copa redondeada:
#     eso es estructura, y aqui se dibuja como tal.
#
# Todas las capas miden 640 de ancho y se repiten, asi que lo que cruza el borde
# derecho se dibuja tambien a la izquierda. Sin eso se ve la costura en cada repeticion.

# OJO: en PowerShell los nombres de variable son INSENSIBLES A MAYUSCULAS. Un $w o un
# $top locales pisan a $W y a $Top, y el fallo es mudo: aqui dejo foliage_near en 11 px
# de ancho en vez de 640, y las colinas practicamente vacias. Los locales de este
# archivo llevan nombres que no chocan con ningun parametro ni con las globales.
. "$PSScriptRoot\pixelart.ps1"

$root = Split-Path -Parent $PSScriptRoot
$W = 640

$SKY_TOP = New-Color  26  62 170
$SKY_HORIZON = New-Color 130 184 240

function Get-SkyColor([double]$t) {
  $t = [Math]::Max(0.0, [Math]::Min(1.0, $t))
  New-Color `
    ([int]($SKY_TOP.R + ($SKY_HORIZON.R - $SKY_TOP.R) * $t)) `
    ([int]($SKY_TOP.G + ($SKY_HORIZON.G - $SKY_TOP.G) * $t)) `
    ([int]($SKY_TOP.B + ($SKY_HORIZON.B - $SKY_TOP.B) * $t))
}

function Add-Haze($color, [double]$haze, [double]$skyT = 0.8) {
  $sky = Get-SkyColor $skyT
  New-Color `
    ([int]($color.R + ($sky.R - $color.R) * $haze)) `
    ([int]($color.G + ($sky.G - $color.G) * $haze)) `
    ([int]($color.B + ($sky.B - $color.B) * $haze)) `
    $color.A
}

# ---------------------------------------------------------------------------
# Macizo compuesto: la pieza central
# ---------------------------------------------------------------------------
#
# Un macizo se define por su CUMBRE y sus dos faldas, con pendientes distintas a cada
# lado para que no sea un triangulo isosceles de libro. Se rellena por columnas hasta
# la base, y la cara izquierda va iluminada y la derecha en sombra: direccion unica en
# todo el juego, arriba-izquierda a 45 grados.
function Add-Massif {
  param($bmp, [int]$PeakX, [int]$PeakY, [int]$BaseY,
        [double]$SlopeLeft, [double]$SlopeRight,
        $Ramp, [double]$Haze, [int]$SnowDepth = 0, $SnowRamp = $null,
        [int]$Seed = 0, [int]$Width = 640)
  # Se dibuja tres veces: centrado, una copia a la izquierda y otra a la derecha. Asi
  # un macizo que cruza el borde aparece entero al repetirse la capa.
  foreach ($shift in @(-$Width, 0, $Width)) {
    $px = $PeakX + $shift
    for ($x = 0; $x -lt $Width; $x++) {
      $dx = $x - $px
      $slope = if ($dx -lt 0) { $SlopeLeft } else { $SlopeRight }
      $top = $PeakY + [int]([Math]::Abs($dx) * $slope)
      if ($top -ge $BaseY) { continue }

      # Borde dentado leve: rompe la recta perfecta sin deshacer la silueta.
      $jag = [int](2.0 * ((Get-ValueNoise $x 0 ($Seed + 17) 8.0 $Width) - 0.5))
      $top += $jag

      $lit = ($dx -lt 0)
      for ($y = $top; $y -lt $BaseY; $y++) {
        $d = $y - $top
        if ($SnowDepth -gt 0 -and $null -ne $SnowRamp -and $d -lt $SnowDepth) {
          # La nieve termina en un borde irregular, no en una linea recta.
          $edge = $SnowDepth + [int](3.0 * ((Get-ValueNoise $x 3 ($Seed + 41) 6.0 $Width) - 0.5))
          if ($d -lt $edge) {
            $idx = if ($lit) { 6 } else { 3 }
            Set-Px $bmp $x $y (Add-Haze $SnowRamp[$idx] $Haze)
            continue
          }
        }
        # Cara iluminada / cara en sombra, y la falda mas oscura por abajo.
        $idx = if ($lit) { 5 } else { 2 }
        if ($d -gt 46) { $idx = [Math]::Max(0, $idx - 1) }
        # Arista de la cumbre: un filo claro que define la silueta contra el cielo.
        if ($d -eq 0) { $idx = if ($lit) { 6 } else { 4 } }
        Set-Px $bmp $x $y (Add-Haze $Ramp[$idx] $Haze)
      }
    }
  }
}

# ---------------------------------------------------------------------------
# 1. Cielo
# ---------------------------------------------------------------------------

$sky = New-Canvas 8 360
for ($y = 0; $y -lt 360; $y++) {
  $t = [Math]::Pow($y / 359.0, 1.5)
  $c = Get-SkyColor $t
  for ($x = 0; $x -lt 8; $x++) { Set-Px $sky $x $y $c }
}
Save-Art $sky (Join-Path $root 'assets\backgrounds\sky_gradient.png')
$sky.Dispose()

# ---------------------------------------------------------------------------
# 2. Nubes: cumulos con base plana y copa redondeada
# ---------------------------------------------------------------------------

$clouds = New-Canvas $W 128
function Add-Cumulus {
  param($bmp, [int]$Cx, [int]$BaseY, [int]$Scale, [int]$Width)
  foreach ($shift in @(-$Width, 0, $Width)) {
    $cx = $Cx + $shift
    # Copa: tres bollos de tamano decreciente. Es lo que da la silueta de cumulo.
    $lobes = @(
      @{ dx = 0;                 r = $Scale * 1.00; dy = 0 },
      @{ dx = -[int]($Scale*0.9); r = $Scale * 0.68; dy = [int]($Scale*0.30) },
      @{ dx =  [int]($Scale*0.95);r = $Scale * 0.60; dy = [int]($Scale*0.38) },
      @{ dx = -[int]($Scale*1.7); r = $Scale * 0.40; dy = [int]($Scale*0.55) },
      @{ dx =  [int]($Scale*1.6); r = $Scale * 0.42; dy = [int]($Scale*0.52) }
    )
    foreach ($l in $lobes) {
      Set-Disc $bmp ($cx + $l.dx) ($BaseY - $l.r + $l.dy) $l.r (New-Color 236 244 255)
    }
    # Base plana: lo que separa una nube de una bola de algodon.
    for ($x = $cx - $Scale * 2; $x -le $cx + $Scale * 2; $x++) {
      for ($y = $BaseY; $y -lt $BaseY + 3; $y++) {
        $c = Get-Px $bmp $x ($y - 1)
        if ($c.A -ge 200) { Set-Px $bmp $x $y (New-Color 236 244 255) }
      }
    }
    # Sombra propia en la parte baja: volumen.
    for ($x = $cx - $Scale * 2; $x -le $cx + $Scale * 2; $x++) {
      for ($y = $BaseY - [int]($Scale * 0.45); $y -lt $BaseY + 3; $y++) {
        $c = Get-Px $bmp $x $y
        if ($c.A -ge 200) { Set-Px $bmp $x $y (New-Color 196 214 242) }
      }
    }
  }
}
Add-Cumulus $clouds 90  70 15 $W
Add-Cumulus $clouds 300 58 20 $W
Add-Cumulus $clouds 520 76 13 $W
Add-Cumulus $clouds 420 40 10 $W
# Niebla de distancia sobre todas.
for ($y = 0; $y -lt 128; $y++) {
  for ($x = 0; $x -lt $W; $x++) {
    $c = Get-Px $clouds $x $y
    if ($c.A -lt 200) { continue }
    Set-Px $clouds $x $y (Add-Haze $c 0.22 0.5)
  }
}
Save-Art $clouds (Join-Path $root 'assets\backgrounds\clouds_far.png')
$clouds.Dispose()

# ---------------------------------------------------------------------------
# 3. Montanas: una cumbre dominante y las demas subordinadas
# ---------------------------------------------------------------------------

$MH = 160
$mountains = New-Canvas $W $MH
$rock = New-Ramp -Steps 7 -Base (New-Color 86 104 166)
$snow = New-Ramp -Steps 7 -Base (New-Color 224 232 248)

# Cordillera de atras: mas palida, mas baja, sin nieve. Es fondo del fondo.
Add-Massif $mountains 120 62  $MH 0.52 0.44 $rock 0.52 0 $null 101 $W
Add-Massif $mountains 380 54  $MH 0.46 0.55 $rock 0.52 0 $null 107 $W
Add-Massif $mountains 560 68  $MH 0.50 0.48 $rock 0.52 0 $null 113 $W

# Cordillera principal. LA cumbre del cuadro va descentrada: una montana en el centro
# exacto parte la composicion en dos mitades iguales y se ve artificial.
Add-Massif $mountains 250 18  $MH 0.44 0.38 $rock 0.24 16 $snow 201 $W
Add-Massif $mountains 100 46  $MH 0.50 0.42 $rock 0.24 10 $snow 207 $W
Add-Massif $mountains 470 34  $MH 0.40 0.52 $rock 0.24 13 $snow 213 $W
Add-Massif $mountains 610 58  $MH 0.55 0.45 $rock 0.24 0  $null 219 $W

Save-Art $mountains (Join-Path $root 'assets\backgrounds\mountains.png')
$mountains.Dispose()

# ---------------------------------------------------------------------------
# 4. Colinas
# ---------------------------------------------------------------------------

$HH = 112
$hills = New-Canvas $W $HH
$green = New-Ramp -Steps 7 -Base (New-Color 54 116 78)

# Lomas redondeadas: discos muy achatados, no macizos angulosos. Es lo que las
# distingue de las montanas de detras.
function Add-Hill {
  param($bmp, [int]$Cx, [int]$Top, [int]$RadiusX, [int]$BaseY, $Ramp,
        [double]$Haze, [int]$Width)
  foreach ($shift in @(-$Width, 0, $Width)) {
    $cx = $Cx + $shift
    for ($x = $cx - $RadiusX; $x -le $cx + $RadiusX; $x++) {
      if ($x -lt -2 -or $x -ge $Width + 2) { continue }
      $t = ($x - $cx) / [double]$RadiusX
      $h = [Math]::Sqrt([Math]::Max(0.0, 1.0 - $t * $t))
      $colTop = $BaseY - [int](($BaseY - $Top) * $h)
      for ($y = $colTop; $y -lt $BaseY; $y++) {
        $d = $y - $colTop
        # Cresta iluminada, ladera izquierda clara, derecha oscura.
        $idx = if ($d -lt 3) { 6 } elseif ($t -lt 0) { 4 } else { 2 }
        if ($d -gt 24) { $idx = [Math]::Max(0, $idx - 1) }
        Set-Px $bmp $x $y (Add-Haze $Ramp[$idx] $Haze 0.9)
      }
    }
  }
}
Add-Hill $hills 80  44 130 $HH $green 0.30 $W
Add-Hill $hills 330 30 160 $HH $green 0.30 $W
Add-Hill $hills 560 48 120 $HH $green 0.30 $W
Add-Hill $hills 200 62 100 $HH $green 0.12 $W
Add-Hill $hills 460 58 110 $HH $green 0.12 $W

Save-Art $hills (Join-Path $root 'assets\backgrounds\hills.png')
$hills.Dispose()

# ---------------------------------------------------------------------------
# 5. Silueta de bosque
# ---------------------------------------------------------------------------

$FH = 96
$forest = New-Canvas $W $FH
$dark = New-Ramp -Steps 7 -Base (New-Color 32 72 60)

# Coniferas de alturas variadas. Antes era una fila de arboles identicos, que era el
# patron mas visible del fondo entero.
$treeX = @(10, 38, 62, 95, 128, 150, 182, 214, 240, 268, 300, 332, 356, 388, 420,
           448, 476, 505, 532, 560, 590, 616)
foreach ($tx in $treeX) {
  $h = 30 + [int](34 * (Get-ValueNoise ($tx * 7) 0 5150 40.0 $W))
  $treeW = 9 + [int](7 * (Get-ValueNoise ($tx * 3) 5 5151 40.0 $W))
  foreach ($shift in @(-$W, 0, $W)) {
    $cx = $tx + $shift
    # Conifera: tres pisos triangulares, el de abajo mas ancho.
    for ($tier = 0; $tier -lt 3; $tier++) {
      $ty = $FH - $h + [int]($h * 0.28 * $tier)
      $tw = [int]($treeW * (0.55 + 0.25 * $tier))
      $th = [int]($h * 0.42)
      for ($k = 0; $k -lt $th; $k++) {
        $half = [int]($tw * ($k / [double]$th))
        for ($dx = -$half; $dx -le $half; $dx++) {
          $idx = if ($dx -lt -$half * 0.35) { 4 } elseif ($dx -gt $half * 0.45) { 1 } else { 3 }
          Set-Px $forest ($cx + $dx) ($ty + $k) $dark[$idx]
        }
      }
    }
    Set-Rect $forest ($cx - 2) ($FH - 16) 4 16 $dark[1]
  }
}
# Masa continua que une las bases.
for ($x = 0; $x -lt $W; $x++) {
  for ($y = $FH - 12; $y -lt $FH; $y++) { Set-Px $forest $x $y $dark[2] }
}
for ($y = 0; $y -lt $FH; $y++) {
  $haze = 0.26 * (1.0 - $y / [double]$FH)
  for ($x = 0; $x -lt $W; $x++) {
    $c = Get-Px $forest $x $y
    if ($c.A -lt 250) { continue }
    Set-Px $forest $x $y (Add-Haze $c $haze 0.95)
  }
}
Save-Art $forest (Join-Path $root 'assets\backgrounds\forest_silhouette.png')
$forest.Dispose()

# ---------------------------------------------------------------------------
# 6. Vegetacion cercana
# ---------------------------------------------------------------------------

$NH = 80
$near = New-Canvas $W $NH
$leaf = New-Ramp -Steps 7 -Base (New-Color 40 88 56)
$bushX = @(20, 78, 140, 205, 262, 320, 385, 445, 500, 560, 615)
foreach ($bx in $bushX) {
  $r = 16 + [int](12 * (Get-ValueNoise ($bx * 5) 0 6160 40.0 $W))
  foreach ($shift in @(-$W, 0, $W)) {
    $cx = $bx + $shift
    Set-Disc $near $cx ($NH - $r * 0.5) $r $leaf[2]
    Set-Disc $near ($cx - $r * 0.45) ($NH - $r * 0.85) ($r * 0.6) $leaf[4]
    Set-Disc $near ($cx + $r * 0.5) ($NH - $r * 0.6) ($r * 0.5) $leaf[1]
  }
}
Set-Rect $near 0 ($NH - 10) $W 10 $leaf[1]
Save-Art $near (Join-Path $root 'assets\backgrounds\foliage_near.png')
$near.Dispose()
