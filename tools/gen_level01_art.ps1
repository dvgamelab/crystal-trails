# Hornea el arte exclusivo del primer nivel como una ilustracion continua.
#
# La rejilla ASCII sigue siendo la autoridad de colision. Este script solo sustituye
# su representacion visual: una textura global evita que el grano, las raices y los
# estratos vuelvan a empezar cada 32 px.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File tools\gen_level01_art.ps1

. "$PSScriptRoot\pixelart.ps1"

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tile = 32
$configPath = Join-Path $root 'resources\levels\level_01.tres'

$raw = Get-Content -Raw -LiteralPath $configPath
$match = [regex]::Match($raw, 'map = "(?<map>(?:[^"\\]|\\.)*)"')
if (-not $match.Success) { throw "No se encontro el mapa de level_01.tres" }
$mapText = $match.Groups['map'].Value.Replace('\n', "`n").Replace('\"', '"')
$rows = @($mapText -split "`n")
$mapH = $rows.Count
$mapW = ($rows | ForEach-Object Length | Measure-Object -Maximum).Maximum
$worldW = $mapW * $tile
$worldH = $mapH * $tile

function Symbol-At([int]$cx, [int]$cy) {
  if ($cy -lt 0 -or $cy -ge $mapH -or $cx -lt 0 -or $cx -ge $rows[$cy].Length) {
    return '.'
  }
  return [string]$rows[$cy][$cx]
}

function Material-AtPixel([int]$px, [int]$py) {
  if ($px -lt 0 -or $py -lt 0 -or $px -ge $worldW -or $py -ge $worldH) { return '.' }
  # PowerShell convierte double->int redondeando. Aquí necesitamos truncar hacia
  # abajo: de lo contrario la máscara cambia de celda a mitad de cada tile.
  Symbol-At ([int][Math]::Floor($px / [double]$tile)) `
    ([int][Math]::Floor($py / [double]$tile))
}

function Is-TerrainSymbol([string]$s) { $s -in @('#', 'S') }
function Is-SoilPixel([int]$x, [int]$y) { (Material-AtPixel $x $y) -eq '#' }
function Is-StonePixel([int]$x, [int]$y) { (Material-AtPixel $x $y) -eq 'S' }

function Hash01([int]$x, [int]$y, [int]$seed) {
  $mask = 0x7FFFFFFF
  $n = ([int64]$x * 374761393L + [int64]$y * 668265263L +
    [int64]$seed * 1442695040L) -band $mask
  $n = (($n -bxor ($n -shr 13)) * 1274126177L) -band $mask
  $n = ($n -bxor ($n -shr 16)) -band $mask
  return ($n % 10000) / 10000.0
}

function Blend-Color($a, $b, [double]$t) {
  $t = [Math]::Max(0.0, [Math]::Min(1.0, $t))
  New-Color `
    ([int]($a.R + ($b.R - $a.R) * $t)) `
    ([int]($a.G + ($b.G - $a.G) * $t)) `
    ([int]($a.B + ($b.B - $a.B) * $t)) `
    ([int]($a.A + ($b.A - $a.A) * $t))
}

function Fill-RectFast($bmp, [int]$x, [int]$y, [int]$w, [int]$h, $color) {
  if ($w -le 0 -or $h -le 0) { return }
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  $brush = New-Object System.Drawing.SolidBrush $color
  $g.FillRectangle($brush, $x, $y, $w, $h)
  $brush.Dispose()
  $g.Dispose()
}

function Paint-DiscClipped {
  param($bmp, [int]$cx, [int]$cy, [int]$r, $light, $base, $shadow,
        [string]$material = '#')
  for ($dy = -$r; $dy -le $r; $dy++) {
    for ($dx = -$r; $dx -le $r; $dx++) {
      if ($dx * $dx + $dy * $dy -gt $r * $r) { continue }
      $px = $cx + $dx; $py = $cy + $dy
      if ((Material-AtPixel $px $py) -ne $material) { continue }
      $c = if ($dx + $dy -lt -$r * 0.35) { $light } `
        elseif ($dx + $dy -gt $r * 0.55) { $shadow } else { $base }
      Set-Px $bmp $px $py $c
    }
  }
}

function Draw-PathClipped {
  param($bmp, $points, [int]$width, $light, $base, $shadow,
        [string]$material = '#')
  for ($segment = 0; $segment -lt $points.Count - 1; $segment++) {
    $a = $points[$segment]; $b = $points[$segment + 1]
    $steps = [Math]::Max([Math]::Abs($b.X - $a.X), [Math]::Abs($b.Y - $a.Y))
    if ($steps -lt 1) { $steps = 1 }
    for ($step = 0; $step -le $steps; $step++) {
      $t = $step / [double]$steps
      $px = [int][Math]::Round($a.X + ($b.X - $a.X) * $t)
      $py = [int][Math]::Round($a.Y + ($b.Y - $a.Y) * $t)
      for ($off = -$width; $off -le $width; $off++) {
        if ((Material-AtPixel ($px + $off) $py) -ne $material) { continue }
        $c = if ($off -lt 0) { $light } elseif ($off -eq $width) { $shadow } else { $base }
        Set-Px $bmp ($px + $off) $py $c
      }
    }
  }
}

function Find-SurfaceY([int]$x, [string]$material = '#') {
  for ($y = 0; $y -lt $worldH; $y++) {
    if ((Material-AtPixel $x $y) -eq $material -and
        (Material-AtPixel $x ($y - 1)) -ne $material) { return $y }
  }
  return -1
}

function Convert-ForestSource {
  param(
    [string]$path,
    [ValidateSet('forest', 'plant', 'stone')][string]$palette = 'forest',
    [int]$scale = 1,
    [double]$depth = 0.0,
    [string]$dropRgb = ''
  )

  if (-not (Test-Path -LiteralPath $path)) {
    throw "Falta la fuente CC0 documentada: $path"
  }

  $source = [System.Drawing.Bitmap]::new($path)
  $graded = New-Canvas $source.Width $source.Height
  $leafDark = New-Color 8 34 32
  $leafLight = New-Color 105 164 82
  $barkDark = New-Color 19 34 32
  $barkLight = New-Color 121 111 73
  $stoneDark = New-Color 34 45 44
  $stoneLight = New-Color 129 139 124
  $haze = New-Color 18 62 64
  $dropParts = if ($dropRgb) { @($dropRgb -split ',' | ForEach-Object {[int]$_}) } else { @() }

  for ($y = 0; $y -lt $source.Height; $y++) {
    for ($x = 0; $x -lt $source.Width; $x++) {
      $pixel = $source.GetPixel($x, $y)
      if ($pixel.A -eq 0) { continue }
      if ($dropParts.Count -eq 3 -and $pixel.R -eq $dropParts[0] -and
          $pixel.G -eq $dropParts[1] -and $pixel.B -eq $dropParts[2]) { continue }
      $luma = (0.2126 * $pixel.R + 0.7152 * $pixel.G + 0.0722 * $pixel.B) / 255.0
      $isLeaf = $palette -eq 'plant' -or
        ($palette -eq 'forest' -and $pixel.G -gt $pixel.R * 1.08 -and
          $pixel.G -gt $pixel.B * 1.04)
      $target = if ($palette -eq 'stone') {
        Blend-Color $stoneDark $stoneLight ([Math]::Pow($luma, 0.78))
      } elseif ($isLeaf) {
        Blend-Color $leafDark $leafLight ([Math]::Pow($luma, 0.82))
      } else {
        Blend-Color $barkDark $barkLight ([Math]::Pow($luma, 0.86))
      }
      if ($depth -gt 0.0) {
        $target = Blend-Color $target $haze $depth
      }
      Set-Px $graded $x $y (New-Color $target.R $target.G $target.B $pixel.A)
    }
  }
  $source.Dispose()

  if ($scale -eq 1) { return $graded }

  $scaled = New-Canvas ($graded.Width * $scale) ($graded.Height * $scale)
  $graphics = [System.Drawing.Graphics]::FromImage($scaled)
  $graphics.CompositingMode =
    [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  $graphics.InterpolationMode =
    [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $graphics.PixelOffsetMode =
    [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $graphics.DrawImage($graded, 0, 0, $scaled.Width, $scaled.Height)
  $graphics.Dispose()
  $graded.Dispose()
  return $scaled
}

function Draw-BitmapLayer {
  param($target, $source, [int]$x, [int]$y, [bool]$flipX = $false)

  $drawSource = $source
  if ($flipX) {
    $drawSource = $source.Clone()
    $drawSource.RotateFlip([System.Drawing.RotateFlipType]::RotateNoneFlipX)
  }

  $graphics = [System.Drawing.Graphics]::FromImage($target)
  $graphics.CompositingMode =
    [System.Drawing.Drawing2D.CompositingMode]::SourceOver
  $graphics.InterpolationMode =
    [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $graphics.PixelOffsetMode =
    [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $graphics.DrawImageUnscaled($drawSource, $x, $y)
  $graphics.Dispose()

  if ($flipX) { $drawSource.Dispose() }
}

function New-AtlasSprite {
  param($atlas, $rect, [int]$targetWidth)

  $sourceRect = [System.Drawing.Rectangle]::new(
    [int]$rect[0], [int]$rect[1], [int]$rect[2], [int]$rect[3])
  $crop = $atlas.Clone(
    $sourceRect, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $targetHeight = [Math]::Max(1, [int][Math]::Round(
    $sourceRect.Height * $targetWidth / [double]$sourceRect.Width))
  $sprite = New-Canvas $targetWidth $targetHeight
  $graphics = [System.Drawing.Graphics]::FromImage($sprite)
  $graphics.CompositingMode =
    [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  $graphics.InterpolationMode =
    [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $graphics.PixelOffsetMode =
    [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $graphics.DrawImage($crop, 0, 0, $sprite.Width, $sprite.Height)
  $graphics.Dispose()
  $crop.Dispose()
  return $sprite
}

function Draw-AtlasAsset {
  param(
    $target, $atlas, $rect, [int]$targetWidth,
    [int]$x, [int]$y, [bool]$flipX = $false
  )
  $sprite = New-AtlasSprite $atlas $rect $targetWidth
  Draw-BitmapLayer $target $sprite $x $y $flipX
  $sprite.Dispose()
}

function Paint-RootBezierClipped {
  param(
    $bmp, $p0, $p1, $p2, $p3,
    [double]$startRadius, [double]$endRadius,
    $ramp, [string]$material = '#'
  )

  $distance = [Math]::Abs($p3.X - $p0.X) + [Math]::Abs($p3.Y - $p0.Y)
  $steps = [Math]::Max(18, [int]($distance * 0.72))
  for ($step = 0; $step -le $steps; $step++) {
    $t = $step / [double]$steps
    $u = 1.0 - $t
    $x = [int][Math]::Round(
      $u * $u * $u * $p0.X +
      3.0 * $u * $u * $t * $p1.X +
      3.0 * $u * $t * $t * $p2.X +
      $t * $t * $t * $p3.X)
    $y = [int][Math]::Round(
      $u * $u * $u * $p0.Y +
      3.0 * $u * $u * $t * $p1.Y +
      3.0 * $u * $t * $t * $p2.Y +
      $t * $t * $t * $p3.Y)
    $radius = [Math]::Max(1, [int][Math]::Round(
      $startRadius + ($endRadius - $startRadius) * $t))
    Paint-DiscClipped $bmp $x $y ($radius + 1) $ramp[1] $ramp[0] $ramp[0] $material
    Paint-DiscClipped $bmp ($x - 1) ($y - 1) $radius `
      $ramp[6] $ramp[4] $ramp[2] $material
  }
}

function Paint-BoulderClipped {
  param(
    $bmp, [int]$cx, [int]$cy, [int]$rx, [int]$ry,
    $ramp, $moss, [string]$material = '#'
  )

  for ($dy = -$ry - 1; $dy -le $ry + 1; $dy++) {
    for ($dx = -$rx - 1; $dx -le $rx + 1; $dx++) {
      $px = $cx + $dx; $py = $cy + $dy
      if ((Material-AtPixel $px $py) -ne $material) { continue }
      $shape = ($dx * $dx) / [double]($rx * $rx) +
        ($dy * $dy) / [double]($ry * $ry)
      $roughness = 0.06 * [Math]::Sin(($dx + $cx) * 0.73) +
        0.04 * [Math]::Sin(($dy - $cy) * 1.17)
      if ($shape -gt 1.0 + $roughness) { continue }
      $color = if ($shape -gt 0.82) {
        $ramp[0]
      } elseif ($dx + $dy -lt -[Math]::Min($rx, $ry) * 0.28) {
        $ramp[5]
      } elseif ($dx + $dy -gt [Math]::Min($rx, $ry) * 0.56) {
        $ramp[1]
      } else {
        $ramp[3]
      }
      Set-Px $bmp $px $py $color
    }
  }

  # Una faceta y una costura ancha hacen que la roca se lea como masa, no como mota.
  for ($k = 0; $k -lt [Math]::Max(3, [int]($rx * 0.55)); $k++) {
    $px = $cx - [int]($rx * 0.45) + $k
    $py = $cy - [int]($ry * 0.35) + [int]($k * 0.23)
    if ((Material-AtPixel $px $py) -eq $material) { Set-Px $bmp $px $py $ramp[6] }
  }
  for ($dx = -$rx + 3; $dx -le $rx - 3; $dx += 2) {
    if ((Hash01 ($cx + $dx) $cy 2077) -lt 0.44) { continue }
    $topY = $cy - [int]($ry * [Math]::Sqrt(
      [Math]::Max(0.0, 1.0 - ($dx * $dx) / [double]($rx * $rx))))
    if ((Material-AtPixel ($cx + $dx) $topY) -eq $material) {
      Set-Px $bmp ($cx + $dx) $topY $moss[5]
      Set-Px $bmp ($cx + $dx) ($topY + 1) $moss[3]
    }
  }
}

# ---------------------------------------------------------------------------
# Fondo forestal de una sola pantalla a resolucion nativa.
# ---------------------------------------------------------------------------

$bgW = 640; $bgH = 360
$bg = New-Canvas $bgW $bgH
$skyTop = New-Color 10 42 55
$skyBottom = New-Color 70 146 126
for ($y = 0; $y -lt $bgH; $y++) {
  $t = [Math]::Pow($y / [double]($bgH - 1), 1.15)
  $line = Blend-Color $skyTop $skyBottom $t
  Fill-RectFast $bg 0 $y $bgW 1 $line
}

# Rayos de luz discretos, tramados para no introducir degradados suaves.
$shaft = New-Color 139 205 153
for ($y = 28; $y -lt 316; $y++) {
  for ($x = 0; $x -lt $bgW; $x++) {
    $logicalX = $x / 2.0; $logicalY = $y / 2.0
    $inside = (($logicalX - $logicalY * 0.42) -gt 22 -and
      ($logicalX - $logicalY * 0.42) -lt 39) -or
      (($logicalX - $logicalY * 0.28) -gt 116 -and
      ($logicalX - $logicalY * 0.28) -lt 128)
    if ($inside -and (Hash01 $x $y 801) -gt 0.45) {
      Set-Px $bg $x $y (Blend-Color (Get-Px $bg $x $y) $shaft 0.18)
    }
  }
}

# Las formas complejas proceden del pack CC0 documentado. Se recolorean y montan
# a varias escalas: el fondo conserva el lenguaje 16-bit, pero no la paleta lima
# original ni la repetición literal del ejemplo del autor.
$cc0LayerRoot = Join-Path $root 'assets\third_party\sunnyland_tall_forest_cc0\layers'
$backLayer = Convert-ForestSource (Join-Path $cc0LayerRoot 'back.png') `
  'forest' 1 0.72 '150,182,36'
for ($x = -20; $x -lt $bgW; $x += 137) {
  Draw-BitmapLayer $bg $backLayer $x 88 (([int](($x + 20) / 137)) % 2 -ne 0)
}
$backLayer.Dispose()

$farLayer = Convert-ForestSource (Join-Path $cc0LayerRoot 'far.png') `
  'forest' 1 0.48 '55,72,44'
$farPlacements = @(
  @{x=-58; flip=$false}, @{x=109; flip=$true}, @{x=294; flip=$false},
  @{x=467; flip=$true}, @{x=626; flip=$false}
)
foreach ($placement in $farPlacements) {
  Draw-BitmapLayer $bg $farLayer $placement.x 118 $placement.flip
}
$farLayer.Dispose()

# Un árbol menor cierra la profundidad central; dos árboles a 2x enmarcan la
# cámara y aportan raíces, hojas y ramas de escala macro sin tocar el gameplay.
$middleFar = Convert-ForestSource (Join-Path $cc0LayerRoot 'middle.png') 'forest' 1 0.42
Draw-BitmapLayer $bg $middleFar 235 -8 $true
$middleFar.Dispose()

$middleNear = Convert-ForestSource (Join-Path $cc0LayerRoot 'middle.png') 'forest' 2 0.08
Draw-BitmapLayer $bg $middleNear -134 -100 $false
Draw-BitmapLayer $bg $middleNear 390 -94 $true
$middleNear.Dispose()

# Sotobosque distante y niebla baja.
$under = @(
  (New-Color 10 37 36), (New-Color 13 47 43), (New-Color 17 58 49),
  (New-Color 22 69 55), (New-Color 29 82 63), (New-Color 38 96 72),
  (New-Color 50 111 82)
)
for ($x = 0; $x -lt $bgW; $x += 13) {
  $h = 20 + [int](42 * (Hash01 $x 0 850))
  for ($y = $bgH - $h; $y -lt $bgH; $y++) {
    $half = [int](($y - ($bgH - $h)) * 0.30)
    for ($dx = -$half; $dx -le $half; $dx++) { Set-Px $bg ($x + $dx) $y $under[2] }
  }
}
for ($y = 292; $y -lt $bgH; $y++) {
  for ($x = 0; $x -lt $bgW; $x++) {
    if (Test-Dither $x $y (($y - 292) / 150.0)) {
      Set-Px $bg $x $y (Blend-Color (Get-Px $bg $x $y) (New-Color 78 154 132) 0.16)
    }
  }
}

$bgPath = Join-Path $root 'assets\backgrounds\level_01_forest.png'
Save-Art $bg $bgPath
$bg.Dispose()

# ---------------------------------------------------------------------------
# Terreno continuo del mapa completo.
# ---------------------------------------------------------------------------

$terrain = New-Canvas $worldW $worldH
$soilBase = New-Color 91 59 39
$stoneBase = New-Color 59 75 74
$caveBase = New-Color 27 43 39 238

# Muros de cueva retrasados. Todos usan las mismas coordenadas globales de textura.
for ($cy = 0; $cy -lt $mapH; $cy++) {
  for ($cx = 0; $cx -lt $mapW; $cx++) {
    if ((Symbol-At $cx $cy) -ne '.') { continue }
    $ceiling = $false; $floor = $false; $left = $false; $right = $false
    foreach ($d in 1..3) {
      if (Is-TerrainSymbol (Symbol-At $cx ($cy - $d))) { $ceiling = $true }
      if (Is-TerrainSymbol (Symbol-At $cx ($cy + $d))) { $floor = $true }
    }
    foreach ($d in 1..4) {
      if (Is-TerrainSymbol (Symbol-At ($cx - $d) $cy)) { $left = $true }
      if (Is-TerrainSymbol (Symbol-At ($cx + $d) $cy)) { $right = $true }
    }
    if ($ceiling -and ($floor -or ($left -and $right))) {
      Fill-RectFast $terrain ($cx * $tile) ($cy * $tile) $tile $tile $caveBase
    }
  }
}

# Masas base por tramos horizontales: una sola tinta, sin bordes entre celdas.
for ($cy = 0; $cy -lt $mapH; $cy++) {
  $cx = 0
  while ($cx -lt $mapW) {
    $symbol = Symbol-At $cx $cy
    if ($symbol -notin @('#', 'S')) { $cx++; continue }
    $start = $cx
    while ($cx -lt $mapW -and (Symbol-At $cx $cy) -eq $symbol) { $cx++ }
    $color = if ($symbol -eq '#') { $soilBase } else { $stoneBase }
    Fill-RectFast $terrain ($start * $tile) ($cy * $tile) (($cx - $start) * $tile) $tile $color
  }
}

# Paleta corta y terrosa. Los tonos contiguos tienen poca distancia entre sí para
# que la superficie tenga materia sin convertirse en confeti de píxeles.
$soil = @(
  (New-Color 50 36 29), (New-Color 65 43 31), (New-Color 78 50 34),
  (New-Color 91 59 39), (New-Color 107 72 46), (New-Color 124 88 57),
  (New-Color 145 108 72)
)
$stone = @(
  (New-Color 32 45 45), (New-Color 43 57 57), (New-Color 52 67 67),
  (New-Color 61 77 76), (New-Color 74 91 89), (New-Color 91 108 104),
  (New-Color 112 130 124)
)
$cave = @(
  (New-Color 18 31 29), (New-Color 23 38 34), (New-Color 28 45 40),
  (New-Color 33 52 45), (New-Color 39 61 51), (New-Color 48 71 59),
  (New-Color 60 84 69)
)

# Moteado mínimo y global: las muestras no conocen la rejilla de 32 px.
for ($y = 0; $y -lt $worldH; $y += 4) {
  for ($x = 0; $x -lt $worldW; $x += 4) {
    $mat = Material-AtPixel $x $y
    $h = Hash01 $x $y 901
    if ($mat -eq '#') {
      if ($h -gt 0.88) {
        $idx = if ($h -gt 0.965) { 5 } else { 2 }
        $markW = if ($h -gt 0.95) { 2 } else { 1 }
        Set-Rect $terrain $x $y $markW 1 $soil[$idx]
      }
    } elseif ($mat -eq 'S') {
      if ($h -gt 0.86) {
        $idx = if ($h -gt 0.95) { 5 } else { 2 }
        Set-Rect $terrain $x $y 2 1 $stone[$idx]
      }
    } elseif ((Get-Px $terrain $x $y).A -gt 0 -and $h -gt 0.92) {
      $caveIndex = 2 + [int](2 * $h)
      Set-Rect $terrain $x $y 2 1 $cave[$caveIndex]
    }
  }
}

# Estratos ondulados muy sutiles que recorren cientos de píxeles.
foreach ($band in @(548, 606)) {
  for ($x = 0; $x -lt $worldW; $x++) {
    $y = $band + [int](12 * [Math]::Sin($x / 117.0) + 4 * [Math]::Sin($x / 41.0))
    if (Is-SoilPixel $x $y) {
      if (($x % 9) -lt 6) { Set-Px $terrain $x $y $soil[2] }
      if (($x % 13) -lt 5 -and (Is-SoilPixel $x ($y + 1))) {
        Set-Px $terrain $x ($y + 1) $soil[4]
      }
    }
  }
}

# Raices largas generadas por composicion global, con ramificaciones.
$rootRamp = @(
  (New-Color 45 31 25), (New-Color 56 37 27), (New-Color 68 43 29),
  (New-Color 80 51 32), (New-Color 95 62 37), (New-Color 111 76 45),
  (New-Color 130 94 57)
)

# La pantalla inicial usa raíces dibujadas como sprites en el atlas original.
# El generador procedural se conserva para el resto del mapa, donde actúa como
# relleno hasta que se apruebe esta dirección artística.

$rand = New-Object System.Random 1001
$rootX = 760
while ($rootX -lt $worldW - 80) {
  $surface = Find-SurfaceY $rootX '#'
  if ($surface -ge 0) {
    $rootBand = [int][Math]::Floor($rootX / 160.0)
    $direction = if ($rootBand % 2 -eq 0) { 1 } else { -1 }
    $depth = $rand.Next(82, 138)
    $drift = $rand.Next(42, 78) * $direction
    $points = @()
    foreach ($step in 0..6) {
      $t = $step / 6.0
      $px = $rootX + [int]($drift * $t + 12 * [Math]::Sin($t * 7.2 + $rootX))
      $py = $surface + 7 + [int]($depth * $t)
      $points += [System.Drawing.Point]::new($px, $py)
    }
    Draw-PathClipped $terrain $points 1 $rootRamp[5] $rootRamp[3] $rootRamp[1]
    $branchStart = $points[2]
    $branch = @(
      $branchStart,
      [System.Drawing.Point]::new($branchStart.X - $direction * 18, $branchStart.Y + 13),
      [System.Drawing.Point]::new($branchStart.X - $direction * 34, $branchStart.Y + 31)
    )
    Draw-PathClipped $terrain $branch 0 $rootRamp[4] $rootRamp[2] $rootRamp[1]
  }
  $rootX += $rand.Next(330, 510)
}

# Guijarros y vetas en bolsas no periódicas, usados como acento y no como trama.
$rockRamp = @(
  (New-Color 37 45 43), (New-Color 48 57 53), (New-Color 59 68 62),
  (New-Color 72 81 72), (New-Color 87 95 83), (New-Color 103 111 94),
  (New-Color 121 128 105)
)
$mossRamp = @(
  (New-Color 20 46 29), (New-Color 27 58 32), (New-Color 34 72 36),
  (New-Color 43 88 41), (New-Color 54 105 47), (New-Color 68 124 55),
  (New-Color 86 145 66)
)
$crystalRamp = New-Ramp -Steps 7 -Base (New-Color 55 155 164)

for ($i = 0; $i -lt 62; $i++) {
  $x = $rand.Next(10, $worldW - 10); $y = $rand.Next(40, $worldH - 8)
  if (-not (Is-SoilPixel $x $y)) { continue }
  $radius = $rand.Next(2, 6)
  Paint-DiscClipped $terrain $x $y $radius $rockRamp[5] $rockRamp[3] $rockRamp[1]
  if ($i % 7 -eq 0) {
    Paint-DiscClipped $terrain ($x - 1) ($y - $radius + 1) ([Math]::Max(1, $radius - 2)) `
      $mossRamp[5] $mossRamp[3] $mossRamp[1]
  }
}
for ($i = 0; $i -lt 12; $i++) {
  $x = $rand.Next(12, $worldW - 12); $y = $rand.Next(80, $worldH - 16)
  if (-not (Is-SoilPixel $x $y)) { continue }
  for ($k = 0; $k -lt $rand.Next(7, 17); $k++) {
    $px = $x + [int](3 * [Math]::Sin($k / 3.0))
    if (Is-SoilPixel $px ($y + $k)) {
      Set-Px $terrain $px ($y + $k) $crystalRamp[5]
      Set-Px $terrain ($px + 1) ($y + $k) $crystalRamp[2]
    }
  }
}

# Manchas minerales amplias y de poco contraste: dan masa a las paredes sin
# introducir un patrón de teselas o un salpicado de alta frecuencia.
$stoneRand = New-Object System.Random 1087
for ($i = 0; $i -lt 84; $i++) {
  $x = $stoneRand.Next(12, $worldW - 12)
  $y = $stoneRand.Next(24, $worldH - 12)
  if (-not (Is-StonePixel $x $y)) { continue }
  $radius = $stoneRand.Next(7, 18)
  Paint-DiscClipped $terrain $x $y $radius $stone[4] $stone[3] $stone[2] 'S'
}

# Grietas de piedra que cruzan celdas.
for ($cx = 0; $cx -lt $mapW; $cx++) {
  for ($cy = 0; $cy -lt $mapH; $cy++) {
    if ((Symbol-At $cx $cy) -ne 'S' -or (Hash01 $cx $cy 1100) -lt 0.72) { continue }
    $x = $cx * $tile + 7 + [int](18 * (Hash01 $cy $cx 1101))
    $y = $cy * $tile
    for ($k = 0; $k -lt 48; $k++) {
      $px = $x + [int](4 * [Math]::Sin(($k + $cx) / 5.0))
      $py = $y + $k
      if (Is-StonePixel $px $py) { Set-Px $terrain $px $py $stone[0] }
    }
  }
}

# Superficies de césped: una cinta orgánica fina, nunca una banda verde plana.
$grass = @(
  (New-Color 21 55 31), (New-Color 28 70 34), (New-Color 36 88 37),
  (New-Color 46 107 41), (New-Color 61 128 48), (New-Color 82 150 59),
  (New-Color 112 174 75)
)
for ($cy = 0; $cy -lt $mapH; $cy++) {
  $cx = 0
  while ($cx -lt $mapW) {
    if ((Symbol-At $cx $cy) -ne '#' -or
        (Is-TerrainSymbol (Symbol-At $cx ($cy - 1)))) {
      $cx++; continue
    }
    $start = $cx
    while ($cx -lt $mapW -and (Symbol-At $cx $cy) -eq '#' -and
        -not (Is-TerrainSymbol (Symbol-At $cx ($cy - 1)))) { $cx++ }
    $fromX = $start * $tile; $toX = $cx * $tile - 1; $baseY = $cy * $tile
    $isInitialMacroSurface = $fromX -lt 672 -and $toX -ge 0 -and $baseY -ge 416
    for ($x = $fromX; $x -le $toX; $x++) {
      $waveScale = if ($isInitialMacroSurface) { 1.25 } else { 1.0 }
      $wave = [int]($waveScale *
        (2.2 * [Math]::Sin($x / 17.0) + 1.4 * [Math]::Sin($x / 43.0)))
      $rise = if ($isInitialMacroSurface) { 5 } else { 3 }
      $baseDepth = if ($isInitialMacroSurface) { 8 } else { 6 }
      $topY = $baseY - $rise - $wave
      $depth = $baseDepth + [int](3 * (0.5 + 0.5 * [Math]::Sin($x / 23.0)))
      for ($y = $topY; $y -lt $baseY + $depth; $y++) {
        $idx = if ($y -le $topY + 1) {
          6
        } elseif ($y -ge $baseY + $depth - 2) {
          1
        } elseif ($isInitialMacroSurface -and (Hash01 $x $y 1214) -gt 0.72) {
          if ((($x + $y) % 3) -eq 0) { 4 } else { 2 }
        } else {
          3
        }
        Set-Px $terrain $x $y $grass[$idx]
      }
      $bladeThreshold = if ($isInitialMacroSurface) { 0.93 } else { 0.962 }
      if ((Hash01 $x $baseY 1200) -gt $bladeThreshold) {
        $bladeBase = if ($isInitialMacroSurface) { 3 } else { 2 }
        $blade = $bladeBase + [int](4 * (Hash01 $baseY $x 1201))
        for ($k = 1; $k -le $blade; $k++) {
          Set-Px $terrain ($x + [int]($k / 3)) ($topY - $k) $grass[5]
        }
      }
    }
    # El cesped se derrama por los extremos de cada masa.
    foreach ($edge in @($fromX, $toX)) {
      for ($k = 0; $k -lt 11; $k++) {
        $inward = if ($edge -eq $fromX) { 1 } else { -1 }
        $width = [Math]::Max(1, 4 - [int]($k / 3))
        for ($w = 0; $w -lt $width; $w++) {
          $grassIndex = 2 + [int]($w -eq 0)
          Set-Px $terrain ($edge + $inward * $w) ($baseY + 5 + $k) $grass[$grassIndex]
        }
      }
    }
  }
}

# Paños de musgo bajo la cornisa inicial. Sus bordes y largos son distintos para
# que la franja verde no parezca una regla colocada sobre el suelo.
foreach ($patch in @(@(6, 62, 512, 13), @(192, 248, 512, 17),
    @(338, 394, 512, 11), @(532, 606, 512, 18), @(238, 292, 416, 14))) {
  $fromX = $patch[0]; $toX = $patch[1]; $baseY = $patch[2]; $maxDrop = $patch[3]
  for ($x = $fromX; $x -le $toX; $x++) {
    if ((Material-AtPixel $x $baseY) -ne '#') { continue }
    $phase = ($x - $fromX) / [double][Math]::Max(1, $toX - $fromX)
    $drop = 3 + [int]($maxDrop *
      [Math]::Pow([Math]::Sin($phase * [Math]::PI), 1.7) *
      (0.66 + 0.34 * [Math]::Sin($x / 5.0)))
    for ($dy = 0; $dy -lt $drop; $dy++) {
      $idx = if ($dy -lt 2) { 5 } elseif ($dy -gt $drop - 3) { 1 } else { 3 }
      Set-Px $terrain $x ($baseY + $dy) $mossRamp[$idx]
    }
  }
}

# Musgo sobre roca expuesta. Se dibuja por tramos completos para que continúe de una
# celda a otra y deja claros minerales irregulares.
for ($cy = 0; $cy -lt $mapH; $cy++) {
  $cx = 0
  while ($cx -lt $mapW) {
    if ((Symbol-At $cx $cy) -ne 'S' -or
        (Is-TerrainSymbol (Symbol-At $cx ($cy - 1)))) {
      $cx++; continue
    }
    $start = $cx
    while ($cx -lt $mapW -and (Symbol-At $cx $cy) -eq 'S' -and
        -not (Is-TerrainSymbol (Symbol-At $cx ($cy - 1)))) { $cx++ }
    $fromX = $start * $tile; $toX = $cx * $tile - 1; $baseY = $cy * $tile
    for ($x = $fromX; $x -le $toX; $x++) {
      $signal = [Math]::Sin($x / 31.0 + $cy) + 0.35 * [Math]::Sin($x / 9.0)
      if ($signal -gt 1.05) { continue }
      $wave = [int](1.4 * [Math]::Sin($x / 19.0) + [Math]::Sin($x / 47.0))
      $topY = $baseY - 2 - $wave
      for ($y = $topY; $y -lt $baseY + 4; $y++) {
        $idx = if ($y -le $topY + 1) { 5 } elseif ($y -ge $baseY + 2) { 1 } else { 3 }
        Set-Px $terrain $x $y $mossRamp[$idx]
      }
      if ((Hash01 $x $baseY 1230) -gt 0.975) {
        Set-Px $terrain $x ($topY - 1) $mossRamp[5]
        Set-Px $terrain ($x + 1) ($topY - 2) $mossRamp[4]
      }
    }
  }
}

# Microerosión continua en acantilados: apenas uno o dos píxeles, suficiente para que
# la silueta no sea una regla vertical sin contradecir la colisión rectangular.
for ($cy = 0; $cy -lt $mapH; $cy++) {
  for ($cx = 0; $cx -lt $mapW; $cx++) {
    $material = Symbol-At $cx $cy
    if ($material -notin @('#', 'S')) { continue }
    foreach ($side in @(-1, 1)) {
      $neighbor = Symbol-At ($cx + $side) $cy
      if (Is-TerrainSymbol $neighbor) { continue }
      $edgeX = if ($side -lt 0) { $cx * $tile } else { ($cx + 1) * $tile - 1 }
      $inward = -$side
      for ($y = $cy * $tile + 5; $y -lt ($cy + 1) * $tile - 3; $y++) {
        $signal = [Math]::Sin(($y + $cx * 13) / 7.0) +
          0.45 * [Math]::Sin(($y - $cx * 5) / 3.0)
        if ($signal -gt 1.12) {
          Set-Px $terrain $edgeX $y (New-Color 0 0 0 0)
          if ($signal -gt 1.34) {
            Set-Px $terrain ($edgeX + $inward) $y (New-Color 0 0 0 0)
          }
        }
      }
      if ($material -eq 'S' -and (Hash01 $cx $cy (1280 + $side)) -gt 0.62) {
        # Pequeños líquenes que sobresalen del canto y ocultan la vertical perfecta.
        $startY = $cy * $tile + 7 + [int](11 * (Hash01 $cy $cx 1282))
        $length = 6 + [int](10 * (Hash01 $cx $cy 1283))
        for ($k = 0; $k -lt $length; $k++) {
          $px = $edgeX - $inward * (1 + [int](1.5 * [Math]::Sin($k / 3.0)))
          $py = $startY + $k
          Set-Px $terrain $px $py $mossRamp[3]
          if ($k % 4 -eq 2) {
            Set-Px $terrain ($px - $inward) $py $mossRamp[5]
          }
        }
      }
    }
  }
}

# Plataformas de madera por tramos completos.
$wood = @(
  (New-Color 53 34 25), (New-Color 70 43 28), (New-Color 88 53 31),
  (New-Color 108 67 38), (New-Color 130 84 47), (New-Color 153 104 60),
  (New-Color 178 128 76)
)
for ($cy = 0; $cy -lt $mapH; $cy++) {
  $cx = 0
  while ($cx -lt $mapW) {
    if ((Symbol-At $cx $cy) -ne '=') { $cx++; continue }
    $start = $cx
    while ($cx -lt $mapW -and (Symbol-At $cx $cy) -eq '=') { $cx++ }
    $fromX = $start * $tile; $toX = $cx * $tile - 1; $topY = $cy * $tile
    for ($x = $fromX; $x -le $toX; $x++) {
      $thickness = 11 + [int](4 * (0.5 + 0.5 * [Math]::Sin($x / 23.0)))
      for ($y = 0; $y -lt $thickness; $y++) {
        $idx = if ($y -lt 2) { 6 } elseif ($y -ge $thickness - 2) { 1 } else { 3 }
        Set-Px $terrain $x ($topY + $y) $wood[$idx]
      }
      # Veta larga que atraviesa el tramo completo; no coincide con la rejilla.
      $grainY = $topY + 5 + [int](1.5 * [Math]::Sin($x / 17.0))
      if (($x - $fromX) % 9 -lt 7 -and $grainY -lt $topY + $thickness - 2) {
        Set-Px $terrain $x $grainY $wood[2]
      }
      if ((Hash01 $x $topY 1260) -gt 0.982) {
        Set-Px $terrain $x ($topY + 3) $wood[1]
        Set-Px $terrain ($x + 1) ($topY + 4) $wood[2]
      }
    }
    foreach ($edge in @($fromX, $toX)) {
      for ($k = 0; $k -lt 7; $k++) {
        $inward = if ($edge -eq $fromX) { 1 } else { -1 }
        for ($w = 0; $w -lt (6 - $k); $w++) {
          Set-Px $terrain ($edge + $inward * $w) ($topY + $k) (New-Color 0 0 0 0)
        }
      }
    }
  }
}

# Bocados transparentes mínimos, distribuidos globalmente y lejos de superficies.
for ($i = 0; $i -lt 18; $i++) {
  $x = $rand.Next(20, $worldW - 20); $y = $rand.Next(80, $worldH - 12)
  if (-not (Is-SoilPixel $x $y) -or -not (Is-SoilPixel $x ($y - 10))) { continue }
  $rx = $rand.Next(2, 4); $ry = $rand.Next(2, 4)
  for ($dy = -$ry; $dy -le $ry; $dy++) {
    for ($dx = -$rx; $dx -le $rx; $dx++) {
      if (($dx * $dx) / [double]($rx * $rx + 1) +
          ($dy * $dy) / [double]($ry * $ry + 1) -le 1.0) {
        Set-Px $terrain ($x + $dx) ($y + $dy) (New-Color 0 0 0 0)
      }
    }
  }
}

# Texturas originales de alta densidad, creadas como atlas para este proyecto.
# Las celdas se hornean aquí: el juego solo carga el PNG final del nivel.
$atlasPath = Join-Path $root `
  'assets\concepts\level01_texture_atlas\forest_decal_atlas_alpha.png'
if (-not (Test-Path -LiteralPath $atlasPath)) {
  throw "Falta el atlas RGBA. Ejecuta tools\process_level01_texture_atlas.ps1"
}
$textureAtlas = [System.Drawing.Bitmap]::new($atlasPath)
$atlas = @{
  soil_a = @(42, 114, 336, 185)
  soil_b = @(438, 123, 330, 173)
  corner = @(768, 90, 362, 246)
  wall = @(1228, 83, 218, 256)
  root_a = @(28, 398, 356, 202)
  root_b = @(442, 414, 326, 191)
  rocks = @(768, 417, 355, 192)
  moss = @(1169, 474, 349, 129)
  fern = @(52, 695, 329, 208)
  shrub = @(432, 731, 312, 175)
  root_rock = @(802, 711, 325, 198)
  litter = @(1184, 763, 290, 140)
}

# Tres masas de suelo distintas cubren el arranque completo; solapan sus bordes
# para que no aparezcan costuras ni una cadencia de 32 px.
Draw-AtlasAsset $terrain $textureAtlas $atlas.soil_a 250 -10 502 $false
Draw-AtlasAsset $terrain $textureAtlas $atlas.soil_b 270 224 498 $false
Draw-AtlasAsset $terrain $textureAtlas $atlas.soil_a 235 474 500 $true

# La plataforma elevada conserva el hueco jugable, pero recibe una silueta y un
# material completos en vez de un rectángulo marrón con una franja verde.
Draw-AtlasAsset $terrain $textureAtlas $atlas.corner 164 220 397 $false
Draw-AtlasAsset $terrain $textureAtlas $atlas.soil_a 198 444 437 $false

# Redes de raíces y piedras independientes cruzan varias celdas dentro de la masa.
Draw-AtlasAsset $terrain $textureAtlas $atlas.root_a 235 28 515 $false
Draw-AtlasAsset $terrain $textureAtlas $atlas.root_b 214 338 520 $false
Draw-AtlasAsset $terrain $textureAtlas $atlas.rocks 112 486 568 $false

# Vegetación posterior: queda detrás de jugador, llave y fragmentos.
Draw-AtlasAsset $terrain $textureAtlas $atlas.fern 96 0 451 $false
Draw-AtlasAsset $terrain $textureAtlas $atlas.shrub 118 356 446 $false
Draw-AtlasAsset $terrain $textureAtlas $atlas.root_rock 108 520 446 $false
Draw-AtlasAsset $terrain $textureAtlas $atlas.litter 96 390 463 $false

$terrainPath = Join-Path $root 'assets\levels\level_01_terrain.png'
Save-Art $terrain $terrainPath
$terrain.Dispose()

# ---------------------------------------------------------------------------
# Muro secreto del mapa 1. Se hornea aparte para que desaparezca al desbloquearlo,
# pero comparte exactamente la paleta y las coordenadas globales del terreno.
# ---------------------------------------------------------------------------

$secret = New-Canvas $worldW $worldH
for ($cy = 0; $cy -lt $mapH; $cy++) {
  for ($cx = 0; $cx -lt $mapW; $cx++) {
    if ((Symbol-At $cx $cy) -ne 'X') { continue }
    $fromX = $cx * $tile; $fromY = $cy * $tile
    Fill-RectFast $secret $fromX $fromY $tile $tile $soilBase

    # Grano escaso, alineado a las coordenadas del mundo.
    for ($y = $fromY; $y -lt $fromY + $tile; $y += 4) {
      for ($x = $fromX; $x -lt $fromX + $tile; $x += 4) {
        $h = Hash01 $x $y 901
        if ($h -gt 0.88) {
          $idx = if ($h -gt 0.965) { 5 } else { 2 }
          Set-Rect $secret $x $y 1 1 $soil[$idx]
        }
      }
    }

    # Bordes expuestos de tierra, sin contorno cuadrado completo.
    if ((Symbol-At ($cx - 1) $cy) -notin @('#', 'X')) {
      Fill-RectFast $secret $fromX $fromY 2 $tile $soil[1]
    }
    if ((Symbol-At ($cx + 1) $cy) -notin @('#', 'X')) {
      Fill-RectFast $secret ($fromX + $tile - 2) $fromY 2 $tile $soil[2]
    }
    if ((Symbol-At $cx ($cy + 1)) -notin @('#', 'X')) {
      Fill-RectFast $secret $fromX ($fromY + $tile - 2) $tile 2 $soil[1]
    }

    # Donde el falso muro queda al aire, el mismo musgo fino que en el suelo real.
    if ((Symbol-At $cx ($cy - 1)) -notin @('#', 'X')) {
      for ($x = $fromX; $x -lt $fromX + $tile; $x++) {
        $wave = [int](1.5 * [Math]::Sin($x / 17.0) + [Math]::Sin($x / 43.0))
        $topY = $fromY - 3 - $wave
        for ($y = $topY; $y -lt $fromY + 5; $y++) {
          $idx = if ($y -le $topY + 1) { 6 } else { 3 }
          Set-Px $secret $x $y $grass[$idx]
        }
      }
    }
  }
}

# Las dos piezas diagonales se leen como una sola formación, no como dos cubos.
Paint-DiscClipped $secret 272 480 7 $soil[5] $soil[3] $soil[1] 'X'
$secretPath = Join-Path $root 'assets\levels\level_01_secret.png'
Save-Art $secret $secretPath
$secret.Dispose()

# ---------------------------------------------------------------------------
# Primer plano: plantas y lianas que pueden pasar por delante del jugador.
# ---------------------------------------------------------------------------

$front = New-Canvas $worldW $worldH
$fern = New-Ramp -Steps 7 -Base (New-Color 42 111 55)
$vine = New-Ramp -Steps 7 -Base (New-Color 61 116 48)
$rand = New-Object System.Random 1301

# Dos grupos grandes encuadran el arranque sin tapar el corredor de jugador/llave.
Draw-AtlasAsset $front $textureAtlas $atlas.fern 118 -38 437 $false
Draw-AtlasAsset $front $textureAtlas $atlas.shrub 106 588 452 $true

# Fuera de la pantalla de muestra se conserva la distribución procedural anterior.
for ($x = 740; $x -lt $worldW - 30; $x += $rand.Next(95, 180)) {
  $surface = Find-SurfaceY $x '#'
  if ($surface -lt 0) { continue }
  $height = $rand.Next(9, 22)
  for ($k = 0; $k -lt $height; $k++) {
    $stemX = $x + [int](3 * [Math]::Sin($k / 4.0))
    Set-Px $front $stemX ($surface - 5 - $k) $fern[3]
    if ($k % 4 -eq 2) {
      for ($leaf = 1; $leaf -le 4; $leaf++) {
        Set-Px $front ($stemX - $leaf) ($surface - 5 - $k + [int]($leaf / 2)) $fern[5]
        Set-Px $front ($stemX + $leaf) ($surface - 5 - $k + [int]($leaf / 2) + 1) $fern[2]
      }
    }
  }
}

# Lianas solo bajo techos expuestos, con separacion irregular.
for ($cx = 1; $cx -lt $mapW - 1; $cx++) {
  for ($cy = 0; $cy -lt $mapH - 1; $cy++) {
    if (-not (Is-TerrainSymbol (Symbol-At $cx $cy)) -or
        (Is-TerrainSymbol (Symbol-At $cx ($cy + 1))) -or
        (Hash01 $cx $cy 1310) -lt 0.68) { continue }
    $x = $cx * $tile + $rand.Next(5, 27); $y = ($cy + 1) * $tile
    $length = $rand.Next(12, 42)
    for ($k = 0; $k -lt $length; $k++) {
      $sway = [int](4 * [Math]::Sin(($k + $cx) / 7.0))
      Set-Px $front ($x + $sway) ($y + $k) $vine[3]
      Set-Px $front ($x + $sway - 1) ($y + $k) $vine[5]
      if ($k % 7 -eq 4) {
        Set-Px $front ($x + $sway + 1) ($y + $k) $vine[4]
        Set-Px $front ($x + $sway + 2) ($y + $k + 1) $vine[2]
      }
    }
  }
}

$frontPath = Join-Path $root 'assets\levels\level_01_foreground.png'
Save-Art $front $frontPath
$front.Dispose()
$textureAtlas.Dispose()

"Mapa 1 horneado: {0}x{1} px, {2}x{3} celdas" -f $worldW, $worldH, $mapW, $mapH
