# Tira animada de lava para la capa de tiles del Mundo 3.
#
# Sale una celda de 32x32 en ocho fotogramas, tileable en las dos direcciones y con
# el bucle cerrado por construccion:
#
#   - el ruido es periodico con periodo 32, asi que la celda casa consigo misma;
#   - las dos capas se desplazan 4 y 8 px por fotograma, y ocho fotogramas suman 32 y
#     64 px, ambos multiplos del periodo. El fotograma 8 ES el 0.
#
# Dos velocidades distintas es lo que separa "una textura que se desliza" de "algo que
# fluye": con una sola capa el ojo sigue el patron entero moviendose en bloque.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File tools\gen_world3_lava.ps1

. "$PSScriptRoot\pixelart.ps1"

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$outputDirectory = Join-Path $root 'assets\environments\volcano'

$tile = 32
$frames = 8

# La misma rampa de lava que fijo la fase 1 de CT-BL-022 y que usan las hojas de
# atlas: es el unico color caliente del bioma.
$lava = @(
  (New-Color 96 20 10),
  (New-Color 176 46 12),
  (New-Color 240 110 18),
  (New-Color 254 182 60),
  (New-Color 255 244 198)
)

# Rejilla de placas. 16x8 px sobre una celda de 32, o sea 2x4 sitios que se repiten
# exactamente: es lo que hace que el mosaico cierre sin tener que comprobarlo a ojo.
$plateW = 16
$plateH = 8
$gridW = $tile / $plateW
$gridH = $tile / $plateH

# Sitio de Voronoi con indices ENVUELTOS. Envolver aqui, y no en el muestreo, es lo
# que garantiza la periodicidad: la columna 33 consulta literalmente los mismos
# sitios que la 1.
function Get-PlateSite([int]$cx, [int]$cy, [int]$seed) {
  $wx = (($cx % $script:gridW) + $script:gridW) % $script:gridW
  $wy = (($cy % $script:gridH) + $script:gridH) % $script:gridH
  $mask = 0x7FFFFFFF
  $n = [int64]$wx * 374761393L + [int64]$wy * 668265263L + [int64]$seed * 1442695040L
  $n = $n -band $mask
  $n = (($n -bxor ($n -shr 13)) * 1274126177L) -band $mask
  $n = ($n -bxor ($n -shr 16)) -band $mask
  $jx = ($n % 1000) / 1000.0
  $jy = (([int]($n / 1000)) % 1000) / 1000.0
  $tone = (([int]($n / 1000000)) % 1000) / 1000.0
  return @($jx, $jy, $tone)
}

# LA LAVA NO ES RUIDO NARANJA NI UN LABERINTO.
#
# Las dos versiones anteriores usaban ruido plegado -"ridged"- para sacar lineas
# finas. Sacaba lineas, si, pero BUCLES CERRADOS de grosor constante repartidos por
# igual, y eso en pantalla es exactamente un circuito impreso. Se vio en la captura y
# no habia forma de no verlo: parecian garabatos naranjas sobre negro.
#
# Lo que se lee como colada es otra cosa: PLACAS de costra oscura separadas por
# juntas encendidas. Es la misma estructura del basalto del terreno, invertida -alli
# la junta es oscura y aqui es la unica parte luminosa-, y es la inversion que ya
# usa el bioma entero, asi que ademas es coherente.
#
# Las placas son ANCHAS Y BAJAS (16x8) porque una colada avanza: celdas cuadradas dan
# un empedrado quieto. Y encima de la junta corre un segundo ruido mas rapido, que es
# lo que hace que la grieta parezca tener material moviendose dentro en vez de ser
# un dibujo que se desliza entero.
function Get-LavaValue([double]$xs, [double]$y, [double]$flow) {
  $gx = [Math]::Floor($xs / $script:plateW)
  $gy = [Math]::Floor($y / $script:plateH)
  $f1 = [double]::MaxValue
  $f2 = [double]::MaxValue
  $tone = 0.0
  for ($dy = -1; $dy -le 1; $dy++) {
    for ($dx = -1; $dx -le 1; $dx++) {
      $cx = [int]$gx + $dx
      $cy = [int]$gy + $dy
      $site = Get-PlateSite $cx $cy 9161
      $px = $cx * $script:plateW + $site[0] * $script:plateW
      $py = $cy * $script:plateH + $site[1] * $script:plateH
      # La distancia vertical pesa el doble: placas mas anchas que altas.
      $ddx = $px - $xs
      $ddy = ($py - $y) * 2.0
      $d = [Math]::Sqrt($ddx * $ddx + $ddy * $ddy)
      if ($d -lt $f1) {
        $f2 = $f1; $f1 = $d; $tone = $site[2]
      } elseif ($d -lt $f2) { $f2 = $d }
    }
  }
  # `rim` vale 0 justo sobre la junta y crece hacia el centro de la placa.
  $rim = $f2 - $f1
  $seam = [Math]::Max(0.0, 1.0 - $rim / 3.4)
  $seam = $seam * $seam
  # La costra no es plana del todo: cada placa tiene su brillo, muy bajo.
  $crust = 0.06 + 0.10 * $tone
  return [Math]::Min(1.0, $crust + 0.94 * $seam * (0.55 + 0.45 * $flow))
}

$strip = New-Canvas ($tile * $frames) $tile
for ($f = 0; $f -lt $frames; $f++) {
  # Dos velocidades. Las placas avanzan 4 px por fotograma y el material de dentro de
  # la junta, 8: en ocho fotogramas suman 32 y 64, ambos multiplos del periodo, asi
  # que el fotograma 8 ES el 0.
  $plateOffset = $f * 4
  $flowOffset = $f * 8
  for ($y = 0; $y -lt $tile; $y++) {
    for ($x = 0; $x -lt $tile; $x++) {
      $flow = Get-ValueNoise ($x + $flowOffset) $y 7717 6.4 $tile
      $v = Get-LavaValue ($x + $plateOffset) $y $flow

      $scaled = $v * 4.0
      $index = [int][Math]::Floor($scaled)
      if (Test-Dither $x $y ($scaled - $index)) { $index += 1 }
      $index = [Math]::Max(0, [Math]::Min(4, $index))

      Set-Px $strip ($f * $tile + $x) $y $lava[$index]
    }
  }
}

if (-not (Test-Path $outputDirectory)) {
  New-Item -ItemType Directory -Force -Path $outputDirectory | Out-Null
}
Save-Art $strip (Join-Path $outputDirectory 'lava_flow.png')
$strip.Dispose()

# VERIFICACION. No se comparan las columnas 0 y 31 exigiendo que se parezcan: son
# muestras CONSECUTIVAS, asi que un salto de banda entre ellas es tan legitimo como
# en cualquier otro punto del dibujo. Lo que hay que comprobar es la PERIODICIDAD
# EXACTA, que es lo que de verdad significa que la celda cierre.
$periodicity = 0
$loop = 0
$vertical = 0
for ($y = 0; $y -lt $tile; $y += 1) {
  for ($x = 0; $x -lt $tile; $x += 1) {
    $flow1 = Get-ValueNoise $x $y 7717 6.4 $tile
    $flow2 = Get-ValueNoise ($x + $tile) $y 7717 6.4 $tile
    $v1 = Get-LavaValue $x $y $flow1
    $v2 = Get-LavaValue ($x + $tile) $y $flow2
    if ([Math]::Abs($v1 - $v2) -gt 1e-9) { $periodicity++ }

    # Tambien tiene que cerrar EN VERTICAL: las coladas de dos filas de alto existen
    # en los mapas y una junta cortada se ve de inmediato.
    $v3 = Get-LavaValue $x ($y + $tile) $flow1
    if ([Math]::Abs($v1 - $v3) -gt 1e-9) { $vertical++ }

    # Fotograma 8 contra fotograma 0: placas +32, material de la junta +64.
    $f8 = Get-LavaValue ($x + 32) $y (Get-ValueNoise ($x + 64) $y 7717 6.4 $tile)
    if ([Math]::Abs($v1 - $f8) -gt 1e-9) { $loop++ }
  }
}
if ($vertical -gt 0) { throw "la celda no cierra en Y: $vertical muestras" }
if ($periodicity -gt 0) { throw "la celda no cierra en X: $periodicity muestras" }
if ($loop -gt 0) { throw "la animacion no cierra: $loop muestras" }
"lava_flow: {0} fotogramas de {1}x{1}; periodicidad y bucle exactos" -f $frames, $tile
