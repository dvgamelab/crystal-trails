param(
  # Hojas a generar. Sin argumento se generan las seis.
  [object[]] $Sheets = @('base', 'terrain', 'strata', 'vents', 'platforms', 'caves')
)

# Autora las seis hojas macro del Mundo 3 (Tierras Volcanicas).
#
# POR QUE SE DIBUJAN EN CODIGO. Las hojas del Mundo 2 se encargaron a un generador de
# imagenes; aqui no hay uno disponible, y bajar el liston no es una opcion. Pero este
# proyecto ya autora casi todo su arte por codigo -tileset, entidades, jefe, controles
# tactiles- y ese camino tiene dos ventajas sobre el otro: es determinista y se
# versiona en texto, asi que una pieza se puede corregir sin volver a encargar nada.
#
# REPARTO. Aqui se define la FORMA de cada macroforma con poligonos y curvas sobre una
# mascara; `tools/world3_atlas.cs` la rellena con MATERIAL. La forma es diseno y el
# material es tecnica, y separarlos permite retocar una sin tocar la otra.
#
# CONTRATO, identico al aprobado para el Mundo 2 para que el resto del pipeline no se
# entere del cambio: lienzo 1536x1024, rejilla estricta 4x3, una pieza centrada y
# entera por celda, fondo transparente y calles anchas entre piezas.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File tools\gen_world3_atlas.ps1
#   pwsh -File tools/gen_world3_atlas.ps1 -Sheets base,caves

. "$PSScriptRoot\pixelart.ps1"

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$outputDirectory = Join-Path $root 'assets\concepts\world3_atlases'

if (-not ('VolcanoAtlas' -as [type])) {
  Add-Type -Path (Join-Path $PSScriptRoot 'world3_atlas.cs')
}

$sheetWidth = 1536
$sheetHeight = 1024

# Paleta de produccion del bioma. La decidio la fase 1 de CT-BL-022 midiendo
# separacion de tono contra la vida roja, la moneda, la camiseta del personaje y el
# mundo de hielo, y la CORRIGIO la revision visual del mundo terminado.
#
# El basalto indigo a 272 grados era defendible sobre el papel y en pantalla salio
# amatista: repisas lavanda coronadas de gris claro, o sea nieve. Ahora hue ~20, de
# casi negro a gris calido, y la ceniza por DEBAJO de la roca en valor: es hollin.
# El unico color que ilumina este bioma es la grieta.
$script:Rock = @(
  (New-Color 9 7 9), (New-Color 19 15 17), (New-Color 31 24 26),
  (New-Color 44 34 35), (New-Color 58 45 45), (New-Color 74 58 56),
  (New-Color 92 73 68), (New-Color 112 90 82), (New-Color 134 110 98)
)
$script:Lava = @(
  (New-Color 96 20 10), (New-Color 176 46 12), (New-Color 240 110 18),
  (New-Color 254 182 60), (New-Color 255 244 198)
)
$script:Ash = @(
  (New-Color 34 27 26), (New-Color 52 42 39), (New-Color 74 61 55)
)

function ConvertTo-IntArray($colors) {
  $values = New-Object 'int[]' $colors.Count
  for ($i = 0; $i -lt $colors.Count; $i++) { $values[$i] = $colors[$i].ToArgb() }
  return ,$values
}

function Get-Hash01([int]$x, [int]$y, [int]$seed) {
  $mask = 0x7FFFFFFF
  $n = ([int64]$x * 374761393L + [int64]$y * 668265263L +
    [int64]$seed * 1442695040L) -band $mask
  $n = (($n -bxor ($n -shr 13)) * 1274126177L) -band $mask
  $n = ($n -bxor ($n -shr 16)) -band $mask
  return ($n % 10000) / 10000.0
}

# ---------------------------------------------------------------------------
# Lienzo de mascara
# ---------------------------------------------------------------------------
#
# La mascara se dibuja con GDI+ en tres canales de gris: el valor de rojo codifica
# que material va en cada pixel. Se usa un Bitmap y no un array porque asi se pueden
# usar poligonos, elipses y curvas, que es lo que permite disenar FORMAS en vez de
# amontonar rectangulos.

$script:MaskBody = [System.Drawing.Color]::FromArgb(255, 1, 1, 1)
$script:MaskHot = [System.Drawing.Color]::FromArgb(255, 2, 2, 2)
$script:MaskCrystal = [System.Drawing.Color]::FromArgb(255, 3, 3, 3)
$script:MaskClear = [System.Drawing.Color]::FromArgb(255, 0, 0, 0)

function New-MaskGraphics($bitmap) {
  $g = [System.Drawing.Graphics]::FromImage($bitmap)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::None
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  return $g
}

function Get-MaskBytes($bitmap) {
  $rect = [System.Drawing.Rectangle]::new(0, 0, $bitmap.Width, $bitmap.Height)
  $data = $bitmap.LockBits($rect,
    [System.Drawing.Imaging.ImageLockMode]::ReadOnly,
    [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  try {
    $length = $bitmap.Width * $bitmap.Height
    $pixels = New-Object 'int[]' $length
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $pixels, 0, $length)
    $mask = New-Object 'byte[]' $length
    for ($i = 0; $i -lt $length; $i++) {
      $mask[$i] = [byte](($pixels[$i] -shr 16) -band 0xFF)
    }
    return ,$mask
  } finally { $bitmap.UnlockBits($data) }
}

function Copy-BufferToBitmap($buffer, $bitmap) {
  $rect = [System.Drawing.Rectangle]::new(0, 0, $bitmap.Width, $bitmap.Height)
  $data = $bitmap.LockBits($rect,
    [System.Drawing.Imaging.ImageLockMode]::WriteOnly,
    [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  try {
    [System.Runtime.InteropServices.Marshal]::Copy(
      $buffer, 0, $data.Scan0, $buffer.Length)
  } finally { $bitmap.UnlockBits($data) }
}

# ---------------------------------------------------------------------------
# Primitivas de silueta
# ---------------------------------------------------------------------------
#
# Cada una devuelve una forma IRREGULAR: los vertices se desplazan con el hash
# estable, de modo que dos llamadas con parametros distintos no dan la misma pieza.
# Es lo que evita que doce celdas se lean como el mismo rectangulo con otro tamano.

function Get-RoughTop([int]$x0, [int]$x1, [int]$y, [int]$amplitude, [int]$seed) {
  $points = New-Object System.Collections.ArrayList
  $step = 9
  for ($x = $x0; $x -le $x1; $x += $step) {
    $wave = $amplitude * (0.55 * [Math]::Sin(($x + $seed) / 23.0) +
      0.45 * (Get-Hash01 $x $y $seed))
    [void]$points.Add([System.Drawing.Point]::new($x, $y + [int][Math]::Round($wave)))
  }
  $wave = $amplitude * (Get-Hash01 $x1 $y $seed)
  [void]$points.Add([System.Drawing.Point]::new($x1, $y + [int][Math]::Round($wave)))
  return @($points.ToArray())
}

## Cornisa: masa horizontal con remate roto arriba y bajo mordido.
function Add-Ledge($g, $brush, [int]$x, [int]$y, [int]$w, [int]$h, [int]$seed) {
  $top = Get-RoughTop $x ($x + $w) $y 11 $seed
  $points = New-Object System.Collections.ArrayList
  foreach ($p in $top) { [void]$points.Add($p) }
  # Bajo irregular, recorrido a la inversa.
  for ($px = $x + $w; $px -ge $x; $px -= 11) {
    $bite = 14 * (Get-Hash01 $px ($y + $h) ($seed + 5))
    [void]$points.Add([System.Drawing.Point]::new(
      $px, $y + $h - [int][Math]::Round($bite)))
  }
  $g.FillPolygon($brush, @($points.ToArray()))
}

## Columnata: grupo de prismas verticales de alturas distintas.
function Add-Colonnade($g, $brush, [int]$x, [int]$y, [int]$w, [int]$h, [int]$seed) {
  $count = 4 + [int](3 * (Get-Hash01 $x $y $seed))
  $columnWidth = [int]($w / $count)
  for ($i = 0; $i -lt $count; $i++) {
    $cx = $x + $i * $columnWidth
    $drop = [int](0.34 * $h * (Get-Hash01 $cx $y ($seed + $i)))
    $lean = [int](6 * ((Get-Hash01 $y $cx ($seed + 11)) - 0.5))
    $points = @(
      [System.Drawing.Point]::new($cx + 2, $y + $drop),
      [System.Drawing.Point]::new($cx + $columnWidth - 2 + $lean, $y + $drop + 6),
      [System.Drawing.Point]::new($cx + $columnWidth - 4, $y + $h),
      [System.Drawing.Point]::new($cx + 3, $y + $h)
    )
    $g.FillPolygon($brush, $points)
  }
}

## Arco derrumbado: dos pies y un dintel con el hueco abierto.
function Add-Arch($g, $brush, $clear, [int]$x, [int]$y, [int]$w, [int]$h, [int]$seed) {
  Add-Ledge $g $brush $x $y $w ([int]($h * 0.34)) $seed
  $legWidth = [int]($w * 0.22)
  $g.FillRectangle($brush, $x, $y, $legWidth, $h)
  $g.FillRectangle($brush, $x + $w - $legWidth, $y + [int](6 * (Get-Hash01 $x $y $seed)),
    $legWidth, $h)
  # El hueco: una elipse recortada bajo el dintel.
  $holeWidth = $w - 2 * $legWidth + 8
  $holeHeight = [int]($h * 0.82)
  $g.FillEllipse($clear, $x + $legWidth - 4, $y + [int]($h * 0.22),
    $holeWidth, $holeHeight * 2)
  $g.FillRectangle($clear, $x + $legWidth - 4, $y + [int]($h * 0.5),
    $holeWidth, $h)
}

## Agujas: grupo de conos de alturas alternas.
function Add-Spires($g, $brush, [int]$x, [int]$y, [int]$w, [int]$h, [int]$seed) {
  $count = 3 + [int](3 * (Get-Hash01 $x $y $seed))
  for ($i = 0; $i -lt $count; $i++) {
    $cx = $x + [int]($w * ($i + 0.5) / $count)
    $half = [int]($w / ($count * 2.1)) + 4
    $tall = [int]($h * (0.45 + 0.55 * (Get-Hash01 $cx $i ($seed + 7))))
    $tilt = [int](8 * ((Get-Hash01 $i $cx ($seed + 13)) - 0.5))
    $points = @(
      [System.Drawing.Point]::new($cx + $tilt, $y + $h - $tall),
      [System.Drawing.Point]::new($cx + $half, $y + $h),
      [System.Drawing.Point]::new($cx - $half, $y + $h)
    )
    $g.FillPolygon($brush, $points)
  }
}

## Monton de bloques.
##
## Se apilan EN HILERAS de abajo arriba, cada una con menos piezas y solapando con la
## de debajo. La primera version los sembraba al azar dentro del rectangulo y el
## resultado eran fragmentos flotando: un monton se lee porque las piedras se apoyan
## unas en otras, no porque haya muchas.
function Add-Rubble($g, $brush, [int]$x, [int]$y, [int]$w, [int]$h, [int]$seed) {
  $baseHeight = 30
  Add-Ledge $g $brush $x ($y + $h - $baseHeight) $w $baseHeight ($seed + 21)

  $tiers = 3
  $tierHeight = [int](($h - $baseHeight) / $tiers)
  for ($tier = 0; $tier -lt $tiers; $tier++) {
    $count = 5 - $tier
    # Cada hilera es mas estrecha: el monton se estrecha hacia arriba.
    $inset = [int]($w * 0.12 * $tier)
    $tierWidth = $w - 2 * $inset
    $by = $y + $h - $baseHeight - ($tier + 1) * $tierHeight + 8
    for ($i = 0; $i -lt $count; $i++) {
      $slot = $tierWidth / [double]$count
      $bx = $x + $inset + [int]($slot * $i) +
        [int]($slot * 0.25 * (Get-Hash01 ($x + $i) ($by + $tier) $seed))
      $bw = [int]($slot * (0.95 + 0.45 * (Get-Hash01 $bx $by ($seed + 3))))
      $bh = [int]($tierHeight * (0.95 + 0.5 * (Get-Hash01 $by $bx ($seed + 4))))
      $points = @(
        [System.Drawing.Point]::new($bx, $by + [int]($bh * 0.28)),
        [System.Drawing.Point]::new($bx + [int]($bw * 0.32), $by),
        [System.Drawing.Point]::new($bx + $bw, $by + [int]($bh * 0.20)),
        [System.Drawing.Point]::new($bx + [int]($bw * 0.86), $by + $bh + 10),
        [System.Drawing.Point]::new($bx + [int]($bw * 0.14), $by + $bh + 10)
      )
      $g.FillPolygon($brush, $points)
    }
  }
}

## Fleco: barra horizontal con goterones colgando, como lava que solidifico cayendo.
function Add-Fringe($g, $brush, [int]$x, [int]$y, [int]$w, [int]$h, [int]$seed) {
  Add-Ledge $g $brush $x $y $w ([int]($h * 0.30)) $seed
  $cursor = $x + 6
  while ($cursor -lt $x + $w - 10) {
    $dropWidth = 9 + [int](17 * (Get-Hash01 $cursor $y ($seed + 2)))
    $dropLength = [int]($h * (0.25 + 0.72 * (Get-Hash01 $y $cursor ($seed + 3))))
    $points = @(
      [System.Drawing.Point]::new($cursor, $y + [int]($h * 0.16)),
      [System.Drawing.Point]::new($cursor + $dropWidth, $y + [int]($h * 0.16)),
      [System.Drawing.Point]::new($cursor + [int]($dropWidth * 0.62),
        $y + [int]($h * 0.22) + $dropLength),
      [System.Drawing.Point]::new($cursor + [int]($dropWidth * 0.34),
        $y + [int]($h * 0.20) + [int]($dropLength * 0.86))
    )
    $g.FillPolygon($brush, $points)
    $cursor += $dropWidth + 6 + [int](14 * (Get-Hash01 $cursor $dropLength ($seed + 9)))
  }
}

## Colada: charco de lava con la superficie rota.
##
## Una elipse perfecta se lee como un huevo pegado encima de la roca. Lo que hace que
## parezca liquido contenido es que el borde SIGA la piedra: superficie casi plana con
## ondulacion corta arriba, y un fondo ancho que se hunde en la masa.
function Add-Pool($g, $brush, [int]$x, [int]$y, [int]$w, [int]$h, [int]$seed) {
  $points = New-Object System.Collections.ArrayList
  $steps = 16
  for ($i = 0; $i -le $steps; $i++) {
    $t = $i / [double]$steps
    $px = $x + [int]($w * $t)
    # Los extremos suben para encontrarse con la orilla; el centro queda plano.
    $lip = [Math]::Sin([Math]::PI * $t)
    $ripple = 4.0 * [Math]::Sin($t * 17.0 + $seed) +
      3.0 * (Get-Hash01 $px $y ($seed + $i))
    [void]$points.Add([System.Drawing.Point]::new(
      $px, $y + [int][Math]::Round($h * 0.30 * (1.0 - $lip) + $ripple)))
  }
  for ($i = $steps; $i -ge 0; $i--) {
    $t = $i / [double]$steps
    $px = $x + [int]($w * $t)
    $lip = [Math]::Sin([Math]::PI * $t)
    [void]$points.Add([System.Drawing.Point]::new(
      $px, $y + $h - [int][Math]::Round($h * 0.22 * (1.0 - $lip))))
  }
  $g.FillPolygon($brush, @($points.ToArray()))
}

## Talud: rampa de un lado a otro.
function Add-Slope($g, $brush, [int]$x, [int]$y, [int]$w, [int]$h,
    [bool]$risesRight, [int]$seed) {
  # EN ESCALONES, no en rampa. Una hipotenusa recta se lee como una cuna geometrica;
  # el basalto columnar se rompe por juntas verticales, asi que su perfil sube a
  # peldanos de anchura y altura desiguales. Ademas casa con las columnas que el
  # material dibuja debajo.
  $points = New-Object System.Collections.ArrayList
  $steps = 6
  $previous = 0.0
  for ($i = 0; $i -le $steps; $i++) {
    $t = $i / [double]$steps
    $height = if ($risesRight) { $t } else { 1.0 - $t }
    # Cada peldano se adelanta o se retrasa respecto a la rampa ideal.
    $height = [Math]::Max(0.04, [Math]::Min(1.0,
      $height + 0.16 * ((Get-Hash01 ($x + $i) $y ($seed + $i)) - 0.5)))
    $px0 = $x + [int]($w * $t)
    $px1 = $x + [int]($w * [Math]::Min(1.0, ($i + 1) / [double]$steps))
    # Contrahuella: sube en vertical desde la altura anterior.
    [void]$points.Add([System.Drawing.Point]::new(
      $px0, $y + $h - [int]($h * 0.90 * $previous)))
    [void]$points.Add([System.Drawing.Point]::new(
      $px0, $y + $h - [int]($h * 0.90 * $height)))
    # Huella: tramo horizontal con el canto mordido.
    $bite = [int](7 * (Get-Hash01 $px1 $height ($seed + 11)))
    [void]$points.Add([System.Drawing.Point]::new(
      $px1, $y + $h - [int]($h * 0.90 * $height) + $bite))
    $previous = $height
  }
  [void]$points.Add([System.Drawing.Point]::new($x + $w, $y + $h))
  [void]$points.Add([System.Drawing.Point]::new($x, $y + $h))
  $g.FillPolygon($brush, @($points.ToArray()))
}

## Chimenea: cono truncado con la boca abierta.
function Add-Chimney($g, $brush, $clear, [int]$x, [int]$y, [int]$w, [int]$h, [int]$seed) {
  $mouth = [int]($w * 0.38)
  # Las laderas se quiebran en tramos en vez de ser dos rectas: un cono liso se lee
  # como un trapecio de cartulina y no como una chimenea reventada.
  $points = New-Object System.Collections.ArrayList
  [void]$points.Add([System.Drawing.Point]::new($x + [int](($w - $mouth) / 2), $y))
  [void]$points.Add([System.Drawing.Point]::new($x + [int](($w + $mouth) / 2), $y + 5))
  $steps = 5
  for ($i = 1; $i -le $steps; $i++) {
    $t = $i / [double]$steps
    $edge = [int](($w + $mouth) / 2) + [int](($w - ($w + $mouth) / 2) * $t)
    $jag = [int](16 * (Get-Hash01 ($x + $i) $y ($seed + $i)))
    [void]$points.Add([System.Drawing.Point]::new(
      $x + $edge + $jag, $y + [int]($h * $t)))
  }
  for ($i = $steps; $i -ge 1; $i--) {
    $t = $i / [double]$steps
    $edge = [int](($w - $mouth) / 2) - [int]((($w - $mouth) / 2) * $t)
    $jag = [int](16 * (Get-Hash01 $y ($x + $i) ($seed + $i)))
    [void]$points.Add([System.Drawing.Point]::new(
      $x + $edge - $jag, $y + [int]($h * $t)))
  }
  $g.FillPolygon($brush, @($points.ToArray()))
  $g.FillEllipse($clear, $x + [int](($w - $mouth) / 2) + 5, $y - 6, $mouth - 10, 22)
}

## Grieta ramificada.
##
## Una roca no se rompe siguiendo una curva. La primera version trazaba una senoide
## con un pincel de nueve pixeles y salia un ARCO PINTADO, que era lo peor de la hoja.
## Aqui el recorrido avanza en tramos RECTOS con giros bruscos, como una fractura de
## verdad, y las ramas salen en angulo desde los vertices y se van estrechando.
function Add-Fissure($g, $color, [int]$x, [int]$y, [int]$w, [int]$h, [int]$seed) {
  $points = New-Object System.Collections.ArrayList
  $steps = 7
  $py = $y + [int]($h * (0.25 + 0.5 * (Get-Hash01 $x $y $seed)))
  for ($i = 0; $i -le $steps; $i++) {
    $px = $x + [int]($w * $i / [double]$steps)
    [void]$points.Add([System.Drawing.Point]::new($px, $py))
    # Giro brusco: el signo se alterna y la magnitud cambia en cada tramo.
    $turn = (0.5 - (Get-Hash01 $px $i ($seed + $i))) * $h * 0.55
    $py = $y + [int][Math]::Max(6, [Math]::Min($h - 6, ($py - $y) + $turn))
  }
  $main = @($points.ToArray())

  # Finas a proposito. Con cinco pixeles la grieta deja de leerse como una rotura de
  # la roca y pasa a parecer una rama luminosa pintada por encima; el resplandor que
  # la rodea lo pone despues el derrame del nucleo, no el grosor del trazo.
  $trunk = [System.Drawing.Pen]::new($color, 3.0)
  $limb = [System.Drawing.Pen]::new($color, 2.0)
  $twig = [System.Drawing.Pen]::new($color, 1.0)
  try {
    $g.DrawLines($trunk, $main)
    for ($branch = 1; $branch -lt $main.Count - 1; $branch += 2) {
      $anchor = $main[$branch]
      $reach = 28 + [int](46 * (Get-Hash01 $anchor.X $anchor.Y ($seed + $branch)))
      $side = if (((Get-Hash01 $anchor.Y $anchor.X ($seed + 5)) -gt 0.5)) { 1 } else { -1 }
      $mid = [System.Drawing.Point]::new(
        $anchor.X + [int]($reach * 0.55),
        $anchor.Y + $side * [int]($reach * 0.62))
      $tip = [System.Drawing.Point]::new(
        $mid.X + [int]($reach * 0.5),
        $mid.Y + $side * [int]($reach * 0.28))
      $g.DrawLine($limb, $anchor, $mid)
      $g.DrawLine($twig, $mid, $tip)
    }
  } finally { $trunk.Dispose(); $limb.Dispose(); $twig.Dispose() }
}

# ---------------------------------------------------------------------------
# Composicion de las hojas
# ---------------------------------------------------------------------------
#
# Cada celda declara que primitivas la componen. La rejilla es 4x3 y cada celda mide
# 384x341; se deja un margen para que la pieza quede entera y aislada, que es lo que
# `Get-AtlasCellBounds` espera al recortarla.

function Invoke-Cell {
  param($g, $brushBody, $brushHot, $brushCrystal, $clear,
    [int]$col, [int]$row, [string]$kind, [int]$seed)

  $cellWidth = [int]($sheetWidth / 4)
  $cellHeight = [int]($sheetHeight / 3)
  $left = $col * $cellWidth
  $top = $row * $cellHeight
  $margin = 30
  $x = $left + $margin
  $y = $top + $margin
  $w = $cellWidth - 2 * $margin
  $h = $cellHeight - 2 * $margin

  switch ($kind) {
    'ledge'      { Add-Ledge $g $brushBody $x ($y + [int]($h * 0.28)) $w ([int]($h * 0.70)) $seed }
    'ledge_thin' { Add-Ledge $g $brushBody $x ($y + [int]($h * 0.46)) $w ([int]($h * 0.40)) $seed }
    'colonnade'  { Add-Colonnade $g $brushBody $x ($y + [int]($h * 0.10)) $w ([int]($h * 0.88)) $seed }
    'arch'       { Add-Arch $g $brushBody $clear $x $y $w $h $seed }
    'spires'     { Add-Spires $g $brushBody $x $y $w $h $seed }
    'rubble'     { Add-Rubble $g $brushBody $x $y $w $h $seed }
    'fringe'     { Add-Fringe $g $brushBody $x $y $w $h $seed }
    'slope_r'    { Add-Slope $g $brushBody $x $y $w $h $true $seed }
    'slope_l'    { Add-Slope $g $brushBody $x $y $w $h $false $seed }
    'chimney'    { Add-Chimney $g $brushBody $clear $x $y $w $h $seed }
    'wall'       {
      Add-Ledge $g $brushBody $x $y $w $h $seed
      Add-Fissure $g $brushHot.Color ($x + 20) ($y + 30) ($w - 40) ($h - 60) $seed
    }
    'fissures'   {
      Add-Ledge $g $brushBody $x ($y + [int]($h * 0.12)) $w ([int]($h * 0.84)) $seed
      Add-Fissure $g $brushHot.Color ($x + 16) ($y + 40) ($w - 32) ([int]($h * 0.42)) $seed
      Add-Fissure $g $brushHot.Color ($x + 24) ($y + [int]($h * 0.52)) ($w - 48) ([int]($h * 0.34)) ($seed + 31)
    }
    'crystals'   {
      Add-Rubble $g $brushBody $x ($y + [int]($h * 0.34)) $w ([int]($h * 0.64)) $seed
      Add-Spires $g $brushCrystal $x ($y + [int]($h * 0.10)) $w ([int]($h * 0.62)) ($seed + 17)
    }
    'lava_pool'  {
      Add-Ledge $g $brushBody $x ($y + [int]($h * 0.40)) $w ([int]($h * 0.58)) $seed
      Add-Pool $g $brushHot ($x + 22) ($y + [int]($h * 0.38)) ($w - 44) ([int]($h * 0.30)) $seed
    }
    'platform'   {
      Add-Ledge $g $brushBody $x ($y + [int]($h * 0.34)) $w ([int]($h * 0.30)) $seed
      Add-Fringe $g $brushBody $x ($y + [int]($h * 0.52)) $w ([int]($h * 0.42)) ($seed + 9)
    }
    'pillar'     {
      $narrow = [int]($w * 0.42)
      Add-Colonnade $g $brushBody ($x + [int](($w - $narrow) / 2)) $y $narrow $h $seed
    }
    'debris'     {
      Add-Rubble $g $brushBody $x ($y + [int]($h * 0.46)) $w ([int]($h * 0.52)) $seed
    }
    default      { throw "Primitiva desconocida: $kind" }
  }
}

# Contenido de cada hoja. Doce celdas, con papeles equivalentes a los del Mundo 2 para
# que el generador de niveles pueda reutilizar el mismo reparto de roles.
$script:SheetPlans = @{
  base = @('ledge', 'ledge_thin', 'fringe', 'wall',
           'fissures', 'rubble', 'crystals', 'fringe',
           'spires', 'debris', 'lava_pool', 'chimney')
  terrain = @('ledge', 'ledge_thin', 'slope_r', 'slope_l',
              'ledge', 'wall', 'pillar', 'ledge_thin',
              'slope_l', 'slope_r', 'pillar', 'fringe')
  strata = @('fissures', 'wall', 'fissures', 'wall',
             'rubble', 'debris', 'rubble', 'spires',
             'fissures', 'rubble', 'wall', 'debris')
  vents = @('chimney', 'lava_pool', 'chimney', 'spires',
            'crystals', 'chimney', 'lava_pool', 'crystals',
            'debris', 'spires', 'rubble', 'chimney')
  platforms = @('platform', 'platform', 'ledge_thin', 'platform',
                'pillar', 'colonnade', 'pillar', 'colonnade',
                'fringe', 'platform', 'ledge_thin', 'debris')
  caves = @('wall', 'arch', 'fringe', 'arch',
            'crystals', 'lava_pool', 'crystals', 'chimney',
            'fissures', 'rubble', 'crystals', 'spires')
}

function New-Sheet([string]$name) {
  $plan = $script:SheetPlans[$name]
  if ($null -eq $plan) { throw "Hoja desconocida: $name" }

  $maskBitmap = New-Object System.Drawing.Bitmap $sheetWidth, $sheetHeight,
    ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $seedBase = 3300 + ($name.GetHashCode() -band 0x3FF)
  try {
    $g = New-MaskGraphics $maskBitmap
    $clearBrush = [System.Drawing.SolidBrush]::new($script:MaskClear)
    $bodyBrush = [System.Drawing.SolidBrush]::new($script:MaskBody)
    $hotBrush = [System.Drawing.SolidBrush]::new($script:MaskHot)
    $crystalBrush = [System.Drawing.SolidBrush]::new($script:MaskCrystal)
    try {
      $g.FillRectangle($clearBrush, 0, 0, $sheetWidth, $sheetHeight)
      # Las piezas se dibujan encima unas de otras dentro de su celda, asi que el
      # modo pasa a SourceOver salvo para los recortes explicitos.
      $g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceOver
      for ($index = 0; $index -lt 12; $index++) {
        $col = $index % 4
        # [int] REDONDEA, no trunca: [int](3/4) vale 1 y [int](7/4) vale 2. Con eso,
        # cuatro de las doce piezas aterrizaban en la fila de al lado, se solapaban
        # entre si y dejaban dos celdas vacias.
        $row = [int][Math]::Floor($index / 4.0)
        Invoke-Cell $g $bodyBrush $hotBrush $crystalBrush $clearBrush `
          $col $row $plan[$index] ($seedBase + $index * 37)
      }
    } finally {
      $clearBrush.Dispose(); $bodyBrush.Dispose()
      $hotBrush.Dispose(); $crystalBrush.Dispose(); $g.Dispose()
    }

    if ($env:WORLD3_DUMP_MASK) {
      # Vuelca la mascara amplificada a escala visible. Los codigos 1..3 son casi
      # negros y a simple vista la imagen parece vacia; multiplicarlos permite ver
      # la SILUETA sin el material encima, que es donde se diagnostica una forma.
      $dump = New-Canvas $sheetWidth $sheetHeight
      for ($py = 0; $py -lt $sheetHeight; $py++) {
        for ($px = 0; $px -lt $sheetWidth; $px++) {
          $c = $maskBitmap.GetPixel($px, $py)
          $v = [Math]::Min(255, $c.R * 80)
          Set-Px $dump $px $py (New-Color $v $v $v)
        }
      }
      Save-Art $dump (Join-Path $env:WORLD3_DUMP_MASK "mask_$name.png") | Out-Null
      $dump.Dispose()
    }

    $mask = Get-MaskBytes $maskBitmap
    $buffer = New-Object 'int[]' ($sheetWidth * $sheetHeight)
    [VolcanoAtlas]::Configure($buffer, $mask, $sheetWidth, $sheetHeight,
      $seedBase, (ConvertTo-IntArray $script:Rock),
      (ConvertTo-IntArray $script:Lava), (ConvertTo-IntArray $script:Ash))
    [VolcanoAtlas]::BuildDepth()
    [VolcanoAtlas]::PaintBody()
    [VolcanoAtlas]::PaintAsh()
    [VolcanoAtlas]::PaintEdges()
    [VolcanoAtlas]::PaintGlow(0.22, 2.6)

    # Ninguna celda puede salir vacia: el recortador del pipeline falla si lo hace.
    # Se revisan las doce antes de abortar, para que un fallo diga QUE piezas estan
    # mal y no solo la primera.
    $empty = New-Object System.Collections.ArrayList
    for ($row = 0; $row -lt 3; $row++) {
      for ($col = 0; $col -lt 4; $col++) {
        $coverage = [VolcanoAtlas]::CellCoverage($col, $row)
        if ($coverage -lt 4000) {
          [void]$empty.Add("($col,$row)=$($plan[$row * 4 + $col]):$coverage px")
        }
      }
    }
    if ($empty.Count -gt 0) {
      throw "$name : celdas sin cuerpo suficiente -> $($empty -join ', ')"
    }

    $output = New-Canvas $sheetWidth $sheetHeight
    try {
      Copy-BufferToBitmap $buffer $output
      if (-not (Test-Path $outputDirectory)) {
        New-Item -ItemType Directory -Force -Path $outputDirectory | Out-Null
      }
      $path = Join-Path $outputDirectory "world3_${name}_alpha.png"
      Save-Art $output $path | Out-Null
      $opaque = 0
      for ($i = 0; $i -lt $mask.Length; $i++) { if ($mask[$i] -ne 0) { $opaque++ } }
      "{0,-10} {1}x{2}  opacos={3:N0} ({4:P1} del lienzo)" -f `
        $name, $sheetWidth, $sheetHeight, $opaque,
        ($opaque / [double]($sheetWidth * $sheetHeight))
    } finally { $output.Dispose() }
  } finally { $maskBitmap.Dispose() }
}

$names = New-Object System.Collections.ArrayList
foreach ($value in $Sheets) {
  foreach ($part in @(([string]$value) -split ',')) {
    $trimmed = $part.Trim()
    if ($trimmed.Length -gt 0) { [void]$names.Add($trimmed) }
  }
}

foreach ($name in $names) { New-Sheet $name }

"Hojas del Mundo 3 autoradas en assets/concepts/world3_atlases"
