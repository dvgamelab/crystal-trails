# Vinetas de los epilogos: una por mundo.
#
# POR QUE 420x96 Y NO 320. El ancho logico del juego NO es fijo: con `keep_height` la
# altura son siempre 180 px y el ancho va de 320 (16:9) a 420 (21:9) segun el movil.
# La vineta del prologo se dibujaba a 320 px y en cualquier telefono moderno dejaba
# barras de fondo liso a los lados. Escalarla no es opcion: en pixel art una escala no
# entera produce filas de pixeles de distinto grosor y se ve como un dibujo sucio.
#
# La solucion es dibujar al ancho MAXIMO y componer lo importante en los 320 centrales.
# En un movil estrecho lo que sobra se sale por los lados sin cortar nada que importe;
# en uno ancho se ve entero. Cero escalado y cero barras.
#
# Alto 96: exactamente el hueco que queda por encima del panel de texto.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File tools\gen_story_scenes.ps1

. "$PSScriptRoot\pixelart.ps1"

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$outputDirectory = Join-Path $root 'assets\ui'

$width = 420
$height = 96
# Margen de sangrado: 50 px a cada lado que un movil 16:9 no llega a ver.
$bleed = 50

function New-Scene { return New-Canvas $width $height }

function Set-VerticalGradient($bmp, [int]$y0, [int]$y1, $colors) {
  for ($y = $y0; $y -lt $y1; $y++) {
    $t = ($y - $y0) / [double][Math]::Max(1, $y1 - $y0 - 1)
    $scaled = $t * ($colors.Count - 1)
    $index = [int][Math]::Floor($scaled)
    if ($index -ge $colors.Count - 1) { $index = $colors.Count - 2 }
    $frac = $scaled - $index
    for ($x = 0; $x -lt $width; $x++) {
      $c = if (Test-Dither $x $y $frac) { $colors[$index + 1] } else { $colors[$index] }
      Set-Px $bmp $x $y $c
    }
  }
}

# Silueta de terreno con perfil de ruido. Devuelve la altura por columna para poder
# apoyar cosas encima sin adivinar.
#
# EL PERFIL ES SUAVE A PROPOSITO. La primera version mezclaba dos octavas, una de
# escala 17, y el resultado era un borde que subia y bajaba cada pocos pixeles. Como el
# canto claro se pinta UN pixel por columna, esa dispersion vertical no dibujaba una
# linea: dibujaba una nube de puntos claros repartida por una banda de once pixeles, y
# en pantalla se leia como suciedad. Con una sola octava larga el canto vuelve a ser
# una linea que se sigue con el ojo, que es lo que hace legible una silueta.
function Add-Ridge($bmp, [int]$baseY, [double]$amplitude, [int]$seed, $color, $edge) {
  $tops = New-Object 'int[]' $width
  for ($x = 0; $x -lt $width; $x++) {
    $n = (Get-ValueNoise $x 0 $seed 118.0 0) * 0.78 +
         (Get-ValueNoise $x 0 ($seed + 7) 43.0 0) * 0.22
    $top = $baseY - [int][Math]::Round($amplitude * $n)
    $tops[$x] = $top
    for ($y = $top; $y -lt $height; $y++) {
      Set-Px $bmp $x $y $color
    }
    if ($null -ne $edge) { Set-Px $bmp $x $top $edge }
  }
  return ,$tops
}

function Add-Stars($bmp, [int]$limitY, [int]$seed, $color, [double]$density) {
  for ($y = 0; $y -lt $limitY; $y++) {
    for ($x = 0; $x -lt $width; $x++) {
      if ((Get-Hash01 $x $y $seed) -gt $density) { continue }
      Set-Px $bmp $x $y $color
    }
  }
}

function Get-Hash01([int]$x, [int]$y, [int]$seed) {
  $mask = 0x7FFFFFFF
  $n = ([int64]$x * 374761393L + [int64]$y * 668265263L +
    [int64]$seed * 1442695040L) -band $mask
  $n = (($n -bxor ($n -shr 13)) * 1274126177L) -band $mask
  $n = ($n -bxor ($n -shr 16)) -band $mask
  return ($n % 10000) / 10000.0
}

# Figura de pie: la misma silueta minima que el resto de la interfaz usa para el
# protagonista. No es el sprite del juego -no hace falta- pero comparte proporcion.
function Add-Figure($bmp, [int]$x, [int]$footY, $skin, $tunic, $hair) {
  Set-Rect $bmp ($x - 2) ($footY - 14) 5 4 $hair
  Set-Rect $bmp ($x - 2) ($footY - 11) 5 3 $skin
  Set-Rect $bmp ($x - 3) ($footY - 8) 7 5 $tunic
  Set-Rect $bmp ($x - 2) ($footY - 3) 2 3 $tunic
  Set-Rect $bmp ($x + 1) ($footY - 3) 2 3 $tunic
}

function Set-Rect($bmp, [int]$x, [int]$y, [int]$w, [int]$h, $color) {
  for ($j = 0; $j -lt $h; $j++) {
    for ($i = 0; $i -lt $w; $i++) { Set-Px $bmp ($x + $i) ($y + $j) $color }
  }
}

# ---------------------------------------------------------------------------
# Bosque: la Cascara Antigua abierta y el guardian saliendo. Mira al NORTE, que es
# a donde apunta el texto del epilogo.
# ---------------------------------------------------------------------------
$scene = New-Scene
Set-VerticalGradient $scene 0 62 @(
  (New-Color 14 12 38), (New-Color 26 22 58), (New-Color 44 36 74),
  (New-Color 74 52 82))
Add-Stars $scene 44 1301 (New-Color 190 210 255) 0.0035
# Cumbres blancas al fondo, a la derecha: es el mundo siguiente, y el epilogo las nombra.
$far = Add-Ridge $scene 74 9.0 1409 (New-Color 40 44 82) (New-Color 96 118 168)
for ($x = 250; $x -lt $width; $x++) {
  $peak = 70 - [int](14 * [Math]::Sin(($x - 250) / 54.0))
  for ($y = $peak; $y -lt $far[$x]; $y++) { Set-Px $scene $x $y (New-Color 52 58 96) }
  Set-Px $scene $x $peak (New-Color 214 232 255)
  Set-Px $scene $x ($peak + 1) (New-Color 150 176 214)
}
$ground = Add-Ridge $scene 92 6.0 1511 (New-Color 22 46 40) (New-Color 58 112 74)
# Caparazon abierto, a la izquierda del centro.
$shellX = 150
Set-Rect $scene ($shellX - 26) ($ground[$shellX] - 20) 52 20 (New-Color 46 38 34)
Set-Rect $scene ($shellX - 22) ($ground[$shellX] - 24) 44 6 (New-Color 70 58 48)
for ($i = 0; $i -lt 44; $i++) {
  Set-Px $scene ($shellX - 22 + $i) ($ground[$shellX] - 25) (New-Color 116 96 70)
}
# La grieta por donde ha salido: luz verde.
Set-Rect $scene ($shellX - 4) ($ground[$shellX] - 22) 8 22 (New-Color 24 20 18)
Set-Rect $scene ($shellX - 2) ($ground[$shellX] - 20) 4 20 (New-Color 92 214 128)
Add-Figure $scene 206 $ground[206] (New-Color 242 206 166) (New-Color 64 204 198) `
  (New-Color 106 66 38)
Save-Art $scene (Join-Path $outputDirectory 'story_epilogue_forest.png') | Out-Null
$scene.Dispose()

# ---------------------------------------------------------------------------
# Hielo: la tortuga blanca despierta y el cielo del SUR encendido.
# ---------------------------------------------------------------------------
$scene = New-Scene
Set-VerticalGradient $scene 0 66 @(
  (New-Color 10 18 44), (New-Color 22 40 78), (New-Color 44 74 118),
  (New-Color 96 118 150))
Add-Stars $scene 40 1607 (New-Color 214 236 255) 0.0030
# El resplandor naranja del volcan, al fondo a la derecha: es lo que el texto anuncia.
for ($y = 40; $y -lt 70; $y++) {
  for ($x = 300; $x -lt $width; $x++) {
    $t = (($x - 300) / 120.0) * (1.0 - [Math]::Abs($y - 60) / 22.0)
    if ($t -le 0.05) { continue }
    if (-not (Test-Dither $x $y ([Math]::Min(1.0, $t)))) { continue }
    Set-Px $scene $x $y (New-Color 168 84 52)
  }
}
$peaks = Add-Ridge $scene 72 13.0 1709 (New-Color 60 86 124) (New-Color 176 214 246)
$snow = Add-Ridge $scene 92 5.0 1811 (New-Color 178 202 226) (New-Color 236 248 255)
# La tortuga: cupula ancha y baja, con la nieve haciendole cumbre encima.
$turtleX = 168
for ($i = -34; $i -le 34; $i++) {
  $h = [int](20.0 * [Math]::Sqrt([Math]::Max(0.0, 1.0 - ($i / 34.0) * ($i / 34.0))))
  for ($y = $snow[$turtleX + $i] - $h; $y -lt $snow[$turtleX + $i]; $y++) {
    Set-Px $scene ($turtleX + $i) $y (New-Color 226 240 250)
  }
  Set-Px $scene ($turtleX + $i) ($snow[$turtleX + $i] - $h) (New-Color 255 255 255)
  if ([Math]::Abs($i) -lt 26 -and ($i % 9) -eq 0) {
    Set-Px $scene ($turtleX + $i) ($snow[$turtleX + $i] - $h + 4) (New-Color 150 186 214)
  }
}
# Cabeza asomando a la izquierda del caparazon.
Set-Rect $scene ($turtleX - 46) ($snow[$turtleX - 46] - 12) 12 8 (New-Color 206 226 240)
Set-Px $scene ($turtleX - 44) ($snow[$turtleX - 44] - 9) (New-Color 60 130 176)
Add-Figure $scene 250 $snow[250] (New-Color 242 206 166) (New-Color 64 204 198) `
  (New-Color 106 66 38)
Save-Art $scene (Join-Path $outputDirectory 'story_epilogue_ice.png') | Out-Null
$scene.Dispose()

# ---------------------------------------------------------------------------
# Volcan: el golem apagado, el Guerrero de Lava saliendo de la colada y la grieta de
# cristal al fondo. Las tres cosas que cuenta el epilogo, en ese orden de izquierda a
# derecha, que es como se lee.
# ---------------------------------------------------------------------------
$scene = New-Scene
Set-VerticalGradient $scene 0 70 @(
  (New-Color 20 12 14), (New-Color 44 20 20), (New-Color 82 34 26),
  (New-Color 132 58 34))
# Pavesas subiendo, no estrellas: mismo criterio que el cielo del mundo 3.
for ($y = 24; $y -lt 68; $y++) {
  for ($x = 0; $x -lt $width; $x++) {
    if ((Get-Hash01 $x $y 1907) -gt (0.0016 * (($y - 24) / 44.0))) { continue }
    Set-Px $scene $x $y (New-Color 255 206 110)
    Set-Px $scene $x ($y - 1) (New-Color 214 84 20)
  }
}
# El canto de la pared de la caldera es BRASA, no piedra clara: es la unica luz que
# tiene sentido en este bioma, y ademas ata la vineta con el mundo que se acaba de
# jugar. Un canto gris aqui se leia como nieve, que es el error del que este mundo
# acaba de salir.
$rim = Add-Ridge $scene 74 9.0 2003 (New-Color 26 19 20) (New-Color 150 54 22)
$floor = Add-Ridge $scene 92 3.0 2111 (New-Color 38 29 28) (New-Color 74 56 50)
# Golem caido, a la izquierda: bloques sin luz dentro.
$golemX = 92
Set-Rect $scene ($golemX - 20) ($floor[$golemX] - 26) 40 26 (New-Color 44 34 33)
Set-Rect $scene ($golemX - 14) ($floor[$golemX] - 34) 28 9 (New-Color 34 26 26)
for ($i = 0; $i -lt 5; $i++) {
  Set-Px $scene ($golemX - 12 + $i * 6) ($floor[$golemX] - 18) (New-Color 70 54 50)
}
# Colada cruzando el centro, con la figura del Guerrero saliendo de ella.
for ($x = 150; $x -lt 260; $x++) {
  for ($y = $floor[$x] - 6; $y -lt $floor[$x]; $y++) {
    $t = 1.0 - ($floor[$x] - $y) / 6.0
    $c = if ($t -gt 0.66) { New-Color 255 244 198 }
         elseif ($t -gt 0.34) { New-Color 240 110 18 }
         else { New-Color 176 46 12 }
    Set-Px $scene $x $y $c
  }
}
# A la ORILLA de la colada, no encima. Una figura de pie sobre la lava contradice la
# unica regla que el jugador acaba de aprender a base de morir.
Add-Figure $scene 284 $floor[284] (New-Color 156 122 118) (New-Color 226 87 28) `
  (New-Color 255 194 78)
# Grieta de cristal en la pared de la caldera, a la derecha.
for ($i = 0; $i -lt 26; $i++) {
  $x = 330 + [int](6 * [Math]::Sin($i / 3.4))
  $y = $rim[$x] + $i
  Set-Px $scene $x $y (New-Color 168 214 255)
  Set-Px $scene ($x + 1) $y (New-Color 96 140 200)
  if (($i % 5) -eq 0) { Set-Px $scene ($x - 1) $y (New-Color 226 246 255) }
}
Save-Art $scene (Join-Path $outputDirectory 'story_epilogue_volcano.png') | Out-Null
$scene.Dispose()

foreach ($name in @('story_epilogue_forest.png', 'story_epilogue_ice.png',
    'story_epilogue_volcano.png')) {
  $file = Get-Item (Join-Path $outputDirectory $name)
  "{0,-32} {1}x{2}  {3} bytes" -f $file.Name, $width, $height, $file.Length
}
