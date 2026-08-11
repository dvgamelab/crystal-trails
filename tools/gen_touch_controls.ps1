# Controles tactiles con el lenguaje visual del HUD.
#
# Uso:  powershell -ExecutionPolicy Bypass -File tools\gen_touch_controls.ps1
#
# POR QUE EXISTE. El HUD dejo de ser un panel de interfaz y paso a ser una PLACA DE ROCA
# con el canto tallado en chaflan y veta de cristal (scripts/ui/hud_frame.gd). Los
# controles tactiles se quedaron atras: discos de blanco al 24 % con un aro palido y un
# contorno casi negro, cuatro colores y silueta de circunferencia. En la misma pantalla
# convivian dos interfaces de dos juegos distintos, y la de abajo es la que el pulgar
# tiene delante toda la partida.
#
# Los siete sprites se generan JUNTOS y con la misma receta por el mismo motivo que los
# iconos del menu: lo que hace que un conjunto se lea como un conjunto no es que cada
# pieza sea bonita, sino que compartan silueta, paleta y direccion de luz.
#
# LA RECETA, que es la de `HudFrame` pixel a pixel:
#
#   1. Silueta OCTOGONAL: rectangulo con las cuatro esquinas cortadas, como una gema
#      tallada. Es la firma del HUD y lo que de un vistazo dice «esto es del mismo
#      juego». El corte no toca el area tactil: `_hit()` sigue midiendo por radio.
#   2. Cuerpo de dos azules tramados en vertical. Tramado ordenado y no color plano:
#      «circulos planos» era literalmente la queja.
#   3. Contorno cerrado sobre el mismo perfil.
#   4. Bisel interior: luz arriba-izquierda, sombra abajo-derecha. La direccion de luz
#      del juego entero (docs/ART_DIRECTION_GUIDE.md).
#   5. Veta de cristal en DOS chaflanes opuestos, no en los cuatro. En los cuatro se lee
#      como un marco de diploma; en dos, como mineral asomando. Es la regla del HUD y
#      aqui sale sola: los dos chaflanes de la diagonal de la luz.
#
# TAMANOS SIN TOCAR (40, 32 y 20 px). El CanvasLayer de los controles y el del HUD se
# escalan los dos por UiTheme.UI_SCALE, asi que dibujar los botones al doble de densidad
# —que es lo que pide docs/ASSET_REQUIREMENTS.md— los dejaria MAS finos que la placa del
# HUD que tienen justo encima. Seria cambiar una discontinuidad por otra.
#
# LOS GLIFOS NO CAMBIAN DE SIGNIFICADO: flecha arriba, arco, arco roto con flecha abajo,
# dos barras y engranaje. Cambia como estan dibujados, no que dicen. Y conservan su color
# de accion —blanco, cian, ambar— porque es lo que los distingue con el pulgar encima.

. "$PSScriptRoot\pixelart.ps1"

$root = Split-Path -Parent $PSScriptRoot
$outDir = Join-Path $root "assets\ui"

# --- Paleta, calcada de scripts/ui/hud_frame.gd ---------------------------------------
#
# Las alfas SI difieren del HUD, y a proposito: estos sprites los multiplica ademas
# Settings.touch_opacity (0,5 por defecto), y se dibujan sobre el terreno de juego y no
# en una esquina. El glifo va casi opaco para que sea SIEMPRE lo mas visible del boton:
# la jerarquia se hornea en el pixel porque la opacidad del ajuste multiplica el sprite
# entero y no puede separarlas.
#
# Y el CANTO CLARO va muy alto (205 de 255) por una razon que solo se ve en una captura
# del nivel real: la placa es azul muy oscuro sobre un suelo de raices y tierra igual de
# oscuro, asi que el cuerpo no aporta contraste ninguno. Lo que dice «aqui hay un boton»
# sobre ese fondo es el filo de cristal, no el relleno. La primera version lo dejaba en
# 150 —la mitad del HUD, que no se multiplica por nada— y los botones desaparecian entre
# las raices, que en un juego tactil no es un problema de estilo sino de jugabilidad.
$BODY_TOP    = New-Color  16  29  56 200
$BODY_BOTTOM = New-Color   9  17  35 200
$OUTLINE     = New-Color   4   7  16 235
$BEVEL_LIGHT = New-Color 112 212 250 205
$BEVEL_DARK  = New-Color  13  41  82 200
$VEIN        = New-Color 153 237 255 255
$GLYPH_SHADE = New-Color   4   7  16 170

# ---------------------------------------------------------------------------
# La placa
# ---------------------------------------------------------------------------

# Mascara octogonal: cuadrado interior INTERSECADO con un rombo. El rombo es quien corta
# las esquinas, y su radio decide cuanto. Un pixel de margen transparente alrededor para
# que el contorno no quede pegado al borde de la textura.
function New-PlateMask([int]$size, [int]$chamfer) {
  $half = ($size - 2) / 2.0
  $c = $size / 2.0
  $r = 2.0 * $half - $chamfer
  $mask = New-Object 'bool[,]' $size, $size
  for ($y = 0; $y -lt $size; $y++) {
    for ($x = 0; $x -lt $size; $x++) {
      $dx = [Math]::Abs(($x + 0.5) - $c)
      $dy = [Math]::Abs(($y + 0.5) - $c)
      $mask[$x, $y] = ($dx -le $half -and $dy -le $half -and ($dx + $dy) -le $r)
    }
  }
  , $mask
}

function Test-Mask($mask, [int]$size, [int]$x, [int]$y) {
  if ($x -lt 0 -or $y -lt 0 -or $x -ge $size -or $y -ge $size) { return $false }
  return $mask[$x, $y]
}

# Cuerpo + contorno + bisel + veta. `Body`/`BodyLow` permiten reutilizar la misma placa
# para el pomo del joystick, que es de cristal y no de roca.
function Add-Plate {
  param($bmp, $mask, [int]$size, [int]$chamfer, $Body = $null, $BodyLow = $null)
  if ($null -eq $Body)    { $Body = $BODY_TOP }
  if ($null -eq $BodyLow) { $BodyLow = $BODY_BOTTOM }
  $c = $size / 2.0
  $half = ($size - 2) / 2.0
  $r = 2.0 * $half - $chamfer

  # 2. Cuerpo tramado, claro arriba y oscuro abajo.
  for ($y = 0; $y -lt $size; $y++) {
    for ($x = 0; $x -lt $size; $x++) {
      if (-not $mask[$x, $y]) { continue }
      $t = $y / ($size - 1.0)
      $col = if (Test-Dither $x $y $t) { $BodyLow } else { $Body }
      Set-Px $bmp $x $y $col
    }
  }

  # 3 y 4. Un pixel del borde es contorno; el siguiente hacia dentro es bisel, y de que
  # lado cae lo decide la diagonal de la luz, no una tabla de casos.
  for ($y = 0; $y -lt $size; $y++) {
    for ($x = 0; $x -lt $size; $x++) {
      if (-not $mask[$x, $y]) { continue }
      $edge = -not ((Test-Mask $mask $size ($x - 1) $y) -and (Test-Mask $mask $size ($x + 1) $y) `
              -and (Test-Mask $mask $size $x ($y - 1)) -and (Test-Mask $mask $size $x ($y + 1)))
      if ($edge) {
        Set-Px $bmp $x $y $OUTLINE
        continue
      }
      $inner = -not ((Test-Mask $mask $size ($x - 2) $y) -and (Test-Mask $mask $size ($x + 2) $y) `
               -and (Test-Mask $mask $size $x ($y - 2)) -and (Test-Mask $mask $size $x ($y + 2)))
      if (-not $inner) { continue }
      $sx = ($x + 0.5) - $c
      $sy = ($y + 0.5) - $c
      $col = if (($sx + $sy) -lt 0.0) { $BEVEL_LIGHT } else { $BEVEL_DARK }
      Set-Px $bmp $x $y $col
    }
  }

  # 5. Veta en los dos chaflanes de la diagonal de la luz: arriba-izquierda y
  # abajo-derecha. El producto de los signos los selecciona sin enumerar esquinas.
  for ($y = 0; $y -lt $size; $y++) {
    for ($x = 0; $x -lt $size; $x++) {
      if (-not $mask[$x, $y]) { continue }
      $sx = ($x + 0.5) - $c
      $sy = ($y + 0.5) - $c
      if (($sx * $sy) -le 0.0) { continue }
      if (([Math]::Abs($sx) + [Math]::Abs($sy)) -lt ($r - 1.2)) { continue }
      Set-Px $bmp $x $y $VEIN
    }
  }
}

# ---------------------------------------------------------------------------
# Los glifos
# ---------------------------------------------------------------------------

function New-PointSet { @{} }
function Add-Point($set, [int]$x, [int]$y) { $set["$x,$y"] = @($x, $y) }
function Test-Point($set, [int]$x, [int]$y) { return $set.ContainsKey("$x,$y") }

function Add-Span($set, [int]$x0, [int]$x1, [int]$y) {
  for ($x = $x0; $x -le $x1; $x++) { Add-Point $set $x $y }
}

# El glifo se dibuja como una pieza con volumen, no como una mancha de color: sombra
# proyectada abajo-derecha SOBRE la placa, canto oscuro donde acaba por abajo o por la
# derecha, y luz solo en las ESQUINAS libres de arriba-izquierda. Es la misma luz que la
# placa.
#
# La asimetria de las dos reglas —el canto con O, la luz con Y— no es un descuido. La
# primera version usaba el vecino en diagonal para las dos y el arco del sendero salia
# BLANCO: en un trazo de dos pixeles de grosor casi ningun pixel tiene vecino en diagonal
# arriba-izquierda, asi que la pasada de luz se lo comia entero y con el, lo unico que
# distingue ese boton del de al lado. El color de la accion tiene que sobrevivir al
# sombreado; el sombreado esta para dar volumen, no para repintar.
function Add-Glyph {
  param($bmp, $mask, [int]$size, $set, $Base, $Light, $Dark)
  foreach ($p in $set.Values) {
    $x = $p[0] + 1; $y = $p[1] + 1
    if (Test-Point $set $x $y) { continue }
    if (-not (Test-Mask $mask $size $x $y)) { continue }
    Set-Px $bmp $x $y $GLYPH_SHADE
  }
  foreach ($p in $set.Values) { Set-Px $bmp $p[0] $p[1] $Base }
  foreach ($p in $set.Values) {
    $down = Test-Point $set $p[0] ($p[1] + 1)
    $right = Test-Point $set ($p[0] + 1) $p[1]
    if (-not ($down -and $right)) { Set-Px $bmp $p[0] $p[1] $Dark }
  }
  foreach ($p in $set.Values) {
    $up = Test-Point $set $p[0] ($p[1] - 1)
    $left = Test-Point $set ($p[0] - 1) $p[1]
    if (-not $up -and -not $left) { Set-Px $bmp $p[0] $p[1] $Light }
  }
}

# Arco del sendero: la parabola que dibuja el juego cuando invocas un puente. Devuelve el
# conjunto de puntos para que el boton de derrumbar pueda pintar SOLO los extremos.
function New-ArcPoints([int]$x0, [int]$x1, [double]$top, [double]$bottom, $keep) {
  $set = New-PointSet
  $mid = ($x0 + $x1) / 2.0
  $span = ($x1 - $x0) / 2.0
  for ($x = $x0; $x -le $x1; $x++) {
    if ($null -ne $keep -and -not (& $keep $x)) { continue }
    $t = ($x - $mid) / $span
    $y = [int][Math]::Round($top + ($bottom - $top) * $t * $t)
    Add-Point $set $x $y
    Add-Point $set $x ($y + 1)
  }
  , $set
}

function Save-Control($bmp, [string]$name) {
  Save-Art $bmp (Join-Path $outDir ($name + ".png"))
  $bmp.Dispose()
}

# ---------------------------------------------------------------------------
# Botones de accion: 32x32, chaflan 8
# ---------------------------------------------------------------------------

$SIZE_BIG = 32
$CHAMFER_BIG = 8

function New-BigPlate {
  $mask = New-PlateMask $SIZE_BIG $CHAMFER_BIG
  $bmp = New-Canvas $SIZE_BIG $SIZE_BIG
  Add-Plate $bmp $mask $SIZE_BIG $CHAMFER_BIG
  return @{ Bmp = $bmp; Mask = $mask }
}

# --- Saltar: flecha arriba, blanca ---
# Blanca y no cian: es la accion que no falla nunca, y el cian esta reservado al sendero.
$plate = New-BigPlate
$set = New-PointSet
Add-Span $set 15 16 8
Add-Span $set 14 17 9
Add-Span $set 13 18 10
Add-Span $set 12 19 11
Add-Span $set 11 20 12
Add-Span $set 10 21 13
Add-Span $set 10 21 14
for ($y = 15; $y -le 23; $y++) { Add-Span $set 14 17 $y }
Add-Glyph $plate.Bmp $plate.Mask $SIZE_BIG $set (New-Color 226 240 252 245) `
    (New-Color 255 255 255 245) (New-Color 138 176 214 245)
Save-Control $plate.Bmp "btn_jump"

# --- Sendero: el arco de cristal, cian ---
# Con dos apoyos en los extremos. Un arco flotando en el aire es justo lo que la fase 3
# quito del escenario; el icono de la accion no iba a contradecirlo.
$plate = New-BigPlate
$set = New-ArcPoints 6 25 9.0 21.0 $null
Add-Span $set 5 7 22
Add-Span $set 24 26 22
Add-Glyph $plate.Bmp $plate.Mask $SIZE_BIG $set (New-Color 120 235 255 245) `
    (New-Color 205 250 255 245) (New-Color 46 138 190 245)
Save-Control $plate.Bmp "btn_trail"

# --- Derrumbar: el mismo arco, roto, y la flecha que cae. Ambar ---
# EL MISMO ARCO, con las mismas cuatro cifras que el boton de al lado: si fuesen dos
# curvas parecidas el glifo dejaria de contar que lo que se rompe es ESO. Le falta el
# tramo alto, y la flecha cae justo por el hueco.
# Ambar y no rojo porque no es dano: es tu propia herramienta.
$plate = New-BigPlate
$set = New-ArcPoints 6 25 9.0 21.0 { param($x) return ($x -le 11 -or $x -ge 20) }
for ($y = 12; $y -le 19; $y++) { Add-Span $set 14 17 $y }
Add-Span $set 11 20 20
Add-Span $set 12 19 21
Add-Span $set 13 18 22
Add-Span $set 14 17 23
Add-Span $set 15 16 24
Add-Glyph $plate.Bmp $plate.Mask $SIZE_BIG $set (New-Color 255 190 90 245) `
    (New-Color 255 226 160 245) (New-Color 170 106 34 245)
Save-Control $plate.Bmp "btn_collapse"

# ---------------------------------------------------------------------------
# Franja superior: 20x20, chaflan 5
# ---------------------------------------------------------------------------

$SIZE_SMALL = 20
$CHAMFER_SMALL = 5

function New-SmallPlate {
  $mask = New-PlateMask $SIZE_SMALL $CHAMFER_SMALL
  $bmp = New-Canvas $SIZE_SMALL $SIZE_SMALL
  Add-Plate $bmp $mask $SIZE_SMALL $CHAMFER_SMALL
  return @{ Bmp = $bmp; Mask = $mask }
}

# --- Pausa: dos barras ---
$plate = New-SmallPlate
$set = New-PointSet
for ($y = 6; $y -le 13; $y++) {
  Add-Span $set 7 8 $y
  Add-Span $set 11 12 $y
}
Add-Glyph $plate.Bmp $plate.Mask $SIZE_SMALL $set (New-Color 214 232 248 245) `
    (New-Color 252 254 255 245) (New-Color 120 158 196 245)
Save-Control $plate.Bmp "btn_pause"

# --- Ajustes: engranaje ---
# Seis dientes y agujero. El agujero NO se recorta: se deja el cuerpo de la placa, que es
# lo que hace que el engranaje parezca tallado EN la piedra y no pegado encima.
#
# Los dientes MUERDEN el disco (5,4 de radio contra 5,1 de distancia al centro). La
# primera version los dejaba separados y el icono se leia como un copo de nieve: en 20 px
# un diente que no toca el cuerpo deja de ser un diente y pasa a ser una punta suelta.
$plate = New-SmallPlate
$set = New-PointSet
for ($y = 0; $y -lt $SIZE_SMALL; $y++) {
  for ($x = 0; $x -lt $SIZE_SMALL; $x++) {
    $dx = ($x + 0.5) - 10.0
    $dy = ($y + 0.5) - 10.0
    $d = [Math]::Sqrt($dx * $dx + $dy * $dy)
    $inside = ($d -le 5.4)
    if (-not $inside) {
      foreach ($k in 0..5) {
        $ang = $k * [Math]::PI / 3.0
        $tx = [Math]::Cos($ang) * 5.1
        $ty = [Math]::Sin($ang) * 5.1
        $ddx = $dx - $tx; $ddy = $dy - $ty
        if (($ddx * $ddx + $ddy * $ddy) -le (2.4 * 2.4)) { $inside = $true; break }
      }
    }
    if ($inside -and $d -gt 2.1) { Add-Point $set $x $y }
  }
}
Add-Glyph $plate.Bmp $plate.Mask $SIZE_SMALL $set (New-Color 196 214 236 245) `
    (New-Color 244 250 255 245) (New-Color 104 138 178 245)
Save-Control $plate.Bmp "btn_gear"

# ---------------------------------------------------------------------------
# Joystick
# ---------------------------------------------------------------------------

# --- Base: 40x40, chaflan 10, con la guia del recorrido ---
# La guia es informacion, no adorno: este joystick SOLO tiene eje horizontal (§5.1) y sin
# una marca que lo diga el jugador prueba a subir con el pulgar y concluye que no responde.
# El canal va oscuro arriba y claro abajo —la luz al reves que la placa— porque es un
# surco excavado, no un relieve.
$SIZE_JOY = 40
$CHAMFER_JOY = 10
$mask = New-PlateMask $SIZE_JOY $CHAMFER_JOY
$bmp = New-Canvas $SIZE_JOY $SIZE_JOY
Add-Plate $bmp $mask $SIZE_JOY $CHAMFER_JOY
for ($x = 9; $x -le 30; $x++) {
  if (-not (Test-Mask $mask $SIZE_JOY $x 19)) { continue }
  Set-Px $bmp $x 19 $BEVEL_DARK
  Set-Px $bmp $x 20 (New-Color 112 212 250 150)
}
foreach ($x in @(8, 9, 30, 31)) {
  for ($y = 17; $y -le 22; $y++) {
    if (-not (Test-Mask $mask $SIZE_JOY $x $y)) { continue }
    if ($y -eq 19 -or $y -eq 20) { continue }
    Set-Px $bmp $x $y $VEIN
  }
}
Save-Control $bmp "joy_base"

# --- Pomo: 20x20, la unica pieza de CRISTAL y no de roca ---
# Va casi opaco y con la paleta del material del juego porque es el elemento que da
# realimentacion de posicion: el codigo ya le sube la alfa un 25 % sobre el resto, y el
# arte tira en la misma direccion en lugar de pelearse con ello.
#
# Y va SIN tramar, que es la excepcion a la receta: los dos tonos de la roca se llevan
# tres pasos de luminosidad y en 20 px de cristal claro eso no es textura, es un tablero
# de ajedrez. El cuerpo va liso y el volumen lo ponen la faceta y el destello.
$crystal = New-Ramp -Steps 7 -Base (New-Color 108 206 240)
$mask = New-PlateMask $SIZE_SMALL $CHAMFER_SMALL
$bmp = New-Canvas $SIZE_SMALL $SIZE_SMALL
$body = New-Color $crystal[4].R $crystal[4].G $crystal[4].B 235
Add-Plate $bmp $mask $SIZE_SMALL $CHAMFER_SMALL -Body $body -BodyLow $body
# Faceta y destello: un pomo liso se lee como una pegatina.
foreach ($p in @(@(7, 6), @(8, 6), @(7, 7))) {
  Set-Px $bmp $p[0] $p[1] (New-Color 255 255 255 245)
}
foreach ($p in @(@(11, 12), @(12, 12), @(12, 11))) {
  Set-Px $bmp $p[0] $p[1] (New-Color $crystal[0].R $crystal[0].G $crystal[0].B 235)
}
Save-Control $bmp "joy_knob"
