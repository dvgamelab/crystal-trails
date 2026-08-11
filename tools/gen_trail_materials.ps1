# Materiales del sendero: vegetacion, roca y fuego.
#
# POR QUE EXISTEN. §6.5 pide que anadir una apariencia nueva -"hielo, raices, nubes,
# luz"- sea UN ARCHIVO y no codigo, y `TrailStyle` esta escrito para eso desde el
# principio: textura, fotogramas, color y sonidos. Estaba preparado y vacio.
#
# LA ANATOMIA ES LA DEL CRISTAL, Y ESO NO ES PEREZA. El sendero es la superficie que
# el jugador pisa: su silueta -donde acaba arriba y donde acaba abajo- es informacion
# de juego, no decoracion. Si la vegetacion fuese mas alta que la roca, el mismo salto
# se sentiria distinto segun el personaje y el jugador tendria que reaprender a medir.
# Cambia el material; la caja no.
#
# Cuatro fotogramas de 12x12, como el cristal:
#   0 formandose  ·  1-2 solido (alternan los destellos)  ·  3 expirando
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File tools\gen_trail_materials.ps1

. "$PSScriptRoot\pixelart.ps1"

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$outputDirectory = Join-Path $root 'assets\sprites'

$cell = 12
$frames = 4

# Cada material: cinco tonos de arriba abajo mas el de la corona.
#   Cap    remate superior, el mas claro
#   Light  franja alta
#   Body   cuerpo
#   Dark   bajo
#   Base   linea de apoyo, la mas oscura
#   Crown  el adorno que asoma por encima (brote, cascote, llama)
$materials = @(
  @{
    Name  = 'vegetation'
    Cap   = (New-Color 198 238 150); Light = (New-Color 138 206 106)
    Body  = (New-Color 86 166 78);   Dark  = (New-Color 46 112 62)
    Base  = (New-Color 26 66 44);    Crown = (New-Color 168 226 118)
    # La vegetacion asoma HACIA ARRIBA y cuelga HACIA ABAJO: es lo unico que rompe
    # el rectangulo, y solo con pixeles sueltos que no cambian donde se pisa.
    Sprouts = $true; Roots = $true; Rubble = $false; Flames = $false
  },
  @{
    Name  = 'rock'
    Cap   = (New-Color 176 168 158); Light = (New-Color 138 128 120)
    Body  = (New-Color 102 94 90);   Dark  = (New-Color 68 62 60)
    Base  = (New-Color 38 34 34);    Crown = (New-Color 150 142 132)
    Sprouts = $false; Roots = $false; Rubble = $true; Flames = $false
  },
  @{
    Name  = 'fire'
    Cap   = (New-Color 255 240 190); Light = (New-Color 254 182 60)
    Body  = (New-Color 240 110 18);  Dark  = (New-Color 176 46 12)
    Base  = (New-Color 92 20 12);    Crown = (New-Color 255 214 120)
    Sprouts = $false; Roots = $false; Rubble = $false; Flames = $true
  }
)

function Get-Hash01([int]$x, [int]$y, [int]$seed) {
  $mask = 0x7FFFFFFF
  $n = ([int64]$x * 374761393L + [int64]$y * 668265263L +
    [int64]$seed * 1442695040L) -band $mask
  $n = (($n -bxor ($n -shr 13)) * 1274126177L) -band $mask
  $n = ($n -bxor ($n -shr 16)) -band $mask
  return ($n % 10000) / 10000.0
}

# Apaga un color hacia el negro. Lo usa el fotograma de expiracion: un sendero que se
# va tiene que leerse como que se apaga, no como que cambia de material.
function Get-Dimmed($color, [double]$factor) {
  return New-Color ([int]($color.R * $factor)) ([int]($color.G * $factor)) `
    ([int]($color.B * $factor))
}

function Add-Slab($bmp, [int]$ox, $m, [int]$frame, [double]$dim) {
  $cap   = Get-Dimmed $m.Cap $dim
  $light = Get-Dimmed $m.Light $dim
  $body  = Get-Dimmed $m.Body $dim
  $dark  = Get-Dimmed $m.Dark $dim
  $base  = Get-Dimmed $m.Base $dim
  $crown = Get-Dimmed $m.Crown $dim

  # Cuerpo: las mismas bandas que el cristal, para que la silueta sea identica.
  for ($x = 0; $x -lt $cell; $x++) {
    Set-Px $bmp ($ox + $x) 1 $cap
    Set-Px $bmp ($ox + $x) 2 $light
    for ($y = 3; $y -le 6; $y++) { Set-Px $bmp ($ox + $x) $y $body }
    for ($y = 7; $y -le 8; $y++) { Set-Px $bmp ($ox + $x) $y $dark }
    for ($y = 9; $y -le 10; $y++) { Set-Px $bmp ($ox + $x) $y $base }
    Set-Px $bmp ($ox + $x) 11 (Get-Dimmed $m.Base (0.62 * $dim))
  }

  # Corona: el adorno de arriba, desplazado entre los dos fotogramas solidos. Es lo
  # que hace que un sendero quieto parezca vivo sin animar el cuerpo entero.
  $shift = if ($frame -eq 2) { 1 } else { 0 }

  if ($m.Sprouts) {
    foreach ($x in @(2, 6, 9)) {
      $px = ($x + $shift) % $cell
      Set-Px $bmp ($ox + $px) 0 $crown
      Set-Px $bmp ($ox + $px) 1 $cap
    }
  }
  if ($m.Roots) {
    # Raicillas colgando: van en la fila de apoyo, no por debajo. Sobresalir por abajo
    # invadiria la celda siguiente y el jugador veria el sendero "sucio" al apilarlos.
    foreach ($x in @(1, 5, 8)) {
      Set-Px $bmp ($ox + (($x + $shift) % $cell)) 11 (Get-Dimmed $m.Dark $dim)
    }
  }
  if ($m.Rubble) {
    # Cascotes: dos pixeles y una grieta. La roca es lo mas quieto de los tres.
    foreach ($x in @(3, 8)) {
      Set-Px $bmp ($ox + (($x + $shift) % $cell)) 0 $crown
    }
    for ($y = 3; $y -le 6; $y++) {
      Set-Px $bmp ($ox + 5 + $shift) $y (Get-Dimmed $m.Dark $dim)
    }
  }
  if ($m.Flames) {
    # Llamas: asoman por arriba y el nucleo del cuerpo va al blanco. El fuego es el
    # unico que ilumina desde DENTRO, que es lo que lo separa de la lava del suelo.
    foreach ($x in @(1, 4, 7, 10)) {
      $px = ($x + $shift) % $cell
      if ((Get-Hash01 $px $frame 733) -lt 0.62) { Set-Px $bmp ($ox + $px) 0 $crown }
    }
    for ($x = 0; $x -lt $cell; $x++) {
      if ((($x + $shift * 3) % 4) -ne 0) { continue }
      Set-Px $bmp ($ox + $x) 4 $cap
      Set-Px $bmp ($ox + $x) 5 $light
    }
  }
}

# Fotograma 0: la cruz de formacion del cristal, con el tono medio del material. Es la
# misma figura a proposito: significa "esto todavia no se pisa" y ese mensaje no puede
# cambiar de forma segun el personaje.
function Add-Forming($bmp, [int]$ox, $m) {
  $c = $m.Light
  for ($x = 3; $x -le 8; $x++) { Set-Px $bmp ($ox + $x) 5 $c; Set-Px $bmp ($ox + $x) 6 $c }
  for ($y = 3; $y -le 8; $y++) { Set-Px $bmp ($ox + 5) $y $c; Set-Px $bmp ($ox + 6) $y $c }
}

foreach ($m in $materials) {
  $sheet = New-Canvas ($cell * $frames) $cell
  Add-Forming $sheet 0 $m
  Add-Slab $sheet ($cell * 1) $m 1 1.0
  Add-Slab $sheet ($cell * 2) $m 2 1.0
  # Expirando: el mismo dibujo al 55 %. Sin cambiar de tono se leeria como otro
  # material en vez de como el mismo apagandose.
  Add-Slab $sheet ($cell * 3) $m 1 0.55
  $path = Join-Path $outputDirectory ("trail_segment_{0}.png" -f $m.Name)
  Save-Art $sheet $path | Out-Null
  $file = Get-Item $path
  "{0,-32} {1}x{2}  {3} bytes" -f $file.Name, ($cell * $frames), $cell, $file.Length
  $sheet.Dispose()
}
