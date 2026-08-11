param(
  [ValidateRange(1, 9)]
  [int[]] $Levels = (1..9)
)

# Hornea una ilustracion continua y determinista para los nueve mapas del bosque.
#
# La rejilla ASCII conserva toda la autoridad de colision. Este generador solo
# construye las capas visuales completas:
#   - assets/generated/level_XX_terrain.png: tierra, roca y madera.
#   - assets/generated/level_XX_foreground.png: vegetacion y lianas.
#   - assets/generated/level_XX_secret.png: exclusivamente los X (niveles 1..8).
#
# Los atlas se usan como macroformas de 64..288 px colocadas por topologia y por
# tramos. Nunca se estampan una vez por celda: la base y el grano usan coordenadas
# globales, por lo que no reinician su patron cada 32 px.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File tools\gen_world1_art.ps1
#   pwsh -File tools/gen_world1_art.ps1 -Levels 1,5,9

. "$PSScriptRoot\pixelart.ps1"

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tile = 32
$minimumRepeatDistance = 768
$minimumRepeatDistanceSquared = $minimumRepeatDistance * $minimumRepeatDistance

$script:Rows = @()
$script:MapWidth = 0
$script:MapHeight = 0
$script:WorldWidth = 0
$script:WorldHeight = 0

function Get-StableHash01([int]$x, [int]$y, [int]$seed) {
  $mask = 0x7FFFFFFF
  $n = ([int64]$x * 374761393L + [int64]$y * 668265263L +
    [int64]$seed * 1442695040L) -band $mask
  $n = (($n -bxor ($n -shr 13)) * 1274126177L) -band $mask
  $n = ($n -bxor ($n -shr 16)) -band $mask
  return ($n % 10000) / 10000.0
}

function Get-MapFromResource([string]$path) {
  if (-not (Test-Path -LiteralPath $path)) {
    throw "Falta el recurso de nivel: $path"
  }
  $raw = Get-Content -Raw -LiteralPath $path
  $match = [regex]::Match($raw, 'map = "(?<map>(?:[^"\\]|\\.)*)"')
  if (-not $match.Success) {
    throw "No se encontro map_data en $path"
  }
  $tileMatch = [regex]::Match($raw, '(?m)^tile_size = (?<size>\d+)$')
  if (-not $tileMatch.Success -or [int]$tileMatch.Groups['size'].Value -ne $tile) {
    throw "El generador del Mundo 1 requiere tile_size = 32 en $path"
  }
  $text = $match.Groups['map'].Value
  $text = $text -replace '\\n', "`n"
  $text = $text -replace '\\"', '"'
  $rows = @($text -split "`n")
  if ($rows.Count -lt 1) {
    throw "El mapa esta vacio en $path"
  }
  $width = ($rows | ForEach-Object Length | Measure-Object -Maximum).Maximum
  if ($width -lt 1) {
    throw "El mapa no tiene columnas en $path"
  }
  return @{
    Rows = $rows
    Width = [int]$width
    Height = [int]$rows.Count
  }
}

function Get-SymbolAt([int]$cx, [int]$cy) {
  if ($cx -lt 0 -or $cy -lt 0 -or
      $cx -ge $script:MapWidth -or $cy -ge $script:MapHeight) {
    return '.'
  }
  if ($cx -ge $script:Rows[$cy].Length) {
    return '.'
  }
  return [string]$script:Rows[$cy][$cx]
}

function Test-SolidSymbol([string]$symbol) {
  return $symbol -in @('#', 'S', '=', 'X')
}

function Test-PixelInSymbol([int]$pixelX, [int]$pixelY, [string]$symbol) {
  if ($pixelX -lt 0 -or $pixelY -lt 0 -or
      $pixelX -ge $script:WorldWidth -or $pixelY -ge $script:WorldHeight) {
    return $false
  }
  $cellX = [int][Math]::Floor($pixelX / [double]$tile)
  $cellY = [int][Math]::Floor($pixelY / [double]$tile)
  return (Get-SymbolAt $cellX $cellY) -eq $symbol
}

function Test-NearGameplayMarker([int]$pixelX, [int]$pixelY,
    [int]$radiusX = 2, [int]$radiusY = 3) {
  $cellX = [int][Math]::Floor($pixelX / [double]$tile)
  $cellY = [int][Math]::Floor($pixelY / [double]$tile)
  for ($cy = $cellY - $radiusY; $cy -le $cellY + 1; $cy++) {
    for ($cx = $cellX - $radiusX; $cx -le $cellX + $radiusX; $cx++) {
      $symbol = Get-SymbolAt $cx $cy
      if ($symbol -ne '.' -and -not (Test-SolidSymbol $symbol)) {
        return $true
      }
    }
  }
  return $false
}

function Get-AtlasCellBounds($bitmap, [int]$column, [int]$row) {
  $cellLeft = [int][Math]::Floor($column * $bitmap.Width / 4.0)
  $cellRight = [int][Math]::Floor(($column + 1) * $bitmap.Width / 4.0)
  $cellTop = [int][Math]::Floor($row * $bitmap.Height / 3.0)
  $cellBottom = [int][Math]::Floor(($row + 1) * $bitmap.Height / 3.0)

  $left = $cellRight
  $right = $cellLeft - 1
  $top = $cellBottom
  $bottom = $cellTop - 1

  # Paso 2 es suficiente para localizar la masa principal y reduce mucho el tiempo
  # de carga de seis laminas 1536x1024. Se anade margen para conservar pixeles finos.
  for ($y = $cellTop; $y -lt $cellBottom; $y += 2) {
    for ($x = $cellLeft; $x -lt $cellRight; $x += 2) {
      if ($bitmap.GetPixel($x, $y).A -le 8) { continue }
      if ($x -lt $left) { $left = $x }
      if ($x -gt $right) { $right = $x }
      if ($y -lt $top) { $top = $y }
      if ($y -gt $bottom) { $bottom = $y }
    }
  }

  if ($right -lt $left -or $bottom -lt $top) {
    # Respaldo exacto para un detalle excepcionalmente fino.
    for ($y = $cellTop; $y -lt $cellBottom; $y++) {
      for ($x = $cellLeft; $x -lt $cellRight; $x++) {
        if ($bitmap.GetPixel($x, $y).A -le 8) { continue }
        if ($x -lt $left) { $left = $x }
        if ($x -gt $right) { $right = $x }
        if ($y -lt $top) { $top = $y }
        if ($y -gt $bottom) { $bottom = $y }
      }
    }
  }

  if ($right -lt $left -or $bottom -lt $top) {
    throw "La celda ($column,$row) del atlas no contiene pixeles opacos"
  }

  $margin = 4
  $left = [Math]::Max($cellLeft, $left - $margin)
  $right = [Math]::Min($cellRight - 1, $right + $margin)
  $top = [Math]::Max($cellTop, $top - $margin)
  $bottom = [Math]::Min($cellBottom - 1, $bottom + $margin)
  return [System.Drawing.Rectangle]::new(
    $left, $top, $right - $left + 1, $bottom - $top + 1)
}

function Trim-TopAtlasAssetAfterGap($bitmap, $bounds, [int]$minimumGap = 14) {
  # Algunas ilustraciones de la primera fila invaden unos pixeles de la segunda
  # celda del atlas. Al escalar el rectangulo completo, ese fragmento separado se
  # convertia en una losa gris pegada al tronco. Conservamos el primer grupo
  # vertical continuo y descartamos todo lo que aparezca tras un pasillo alpha.
  $seenArtwork = $false
  $gapStart = -1
  for ($y = $bounds.Top; $y -lt $bounds.Bottom; $y++) {
    $rowHasAlpha = $false
    for ($x = $bounds.Left; $x -lt $bounds.Right; $x += 2) {
      if ($bitmap.GetPixel($x, $y).A -gt 8) {
        $rowHasAlpha = $true
        break
      }
    }

    if ($rowHasAlpha) {
      if ($seenArtwork -and $gapStart -ge 0 -and
          $y - $gapStart -ge $minimumGap) {
        return [System.Drawing.Rectangle]::new(
          $bounds.Left, $bounds.Top, $bounds.Width,
          [Math]::Max(1, $gapStart - $bounds.Top))
      }
      $seenArtwork = $true
      $gapStart = -1
    } elseif ($seenArtwork -and $gapStart -lt 0) {
      $gapStart = $y
    }
  }
  return $bounds
}

function Import-AtlasPack([string]$name, [string]$relativePath) {
  $path = Join-Path $root $relativePath
  if (-not (Test-Path -LiteralPath $path)) {
    throw "Falta el atlas RGBA requerido: $relativePath"
  }

  $resolved = (Resolve-Path -LiteralPath $path).Path
  $atlas = [System.Drawing.Bitmap]::new($resolved)
  if ($atlas.Width -lt 512 -or $atlas.Height -lt 384) {
    $atlas.Dispose()
    throw "El atlas $relativePath es demasiado pequeno para una lamina 4x3"
  }

  $transparentSamples = 0
  $opaqueSamples = 0
  $magentaSamples = 0
  for ($y = 0; $y -lt $atlas.Height; $y += 8) {
    for ($x = 0; $x -lt $atlas.Width; $x += 8) {
      $pixel = $atlas.GetPixel($x, $y)
      if ($pixel.A -le 8) {
        $transparentSamples++
      } else {
        $opaqueSamples++
        if ($pixel.R -gt 220 -and $pixel.B -gt 220 -and $pixel.G -lt 70) {
          $magentaSamples++
        }
      }
    }
  }
  if ($transparentSamples -eq 0 -or $opaqueSamples -eq 0) {
    $atlas.Dispose()
    throw "El atlas $relativePath no tiene transparencia RGBA util"
  }
  if ($magentaSamples -gt [Math]::Max(2, [int]($opaqueSamples * 0.001))) {
    $atlas.Dispose()
    throw "El atlas $relativePath conserva fondo magenta; procesa primero el chroma"
  }

  $cells = New-Object System.Collections.ArrayList
  for ($row = 0; $row -lt 3; $row++) {
    for ($column = 0; $column -lt 4; $column++) {
      $bounds = Get-AtlasCellBounds $atlas $column $row
      if ($name -eq 'wood' -and $row -eq 0) {
        $bounds = Trim-TopAtlasAssetAfterGap $atlas $bounds
      }
      $cell = $atlas.Clone(
        $bounds, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
      [void]$cells.Add($cell)
    }
  }
  $atlas.Dispose()

  return @{
    Name = $name
    Path = $relativePath
    Cells = @($cells.ToArray())
  }
}

function Close-AtlasPack($pack) {
  foreach ($cell in $pack.Cells) {
    $cell.Dispose()
  }
}

function New-SymbolRegion([string[]]$symbols) {
  $accepted = @{}
  foreach ($symbol in $symbols) { $accepted[$symbol] = $true }

  $region = [System.Drawing.Region]::new()
  $region.MakeEmpty()
  for ($cy = 0; $cy -lt $script:MapHeight; $cy++) {
    $cx = 0
    while ($cx -lt $script:MapWidth) {
      $symbol = Get-SymbolAt $cx $cy
      if (-not $accepted.ContainsKey($symbol)) {
        $cx++
        continue
      }
      $start = $cx
      while ($cx -lt $script:MapWidth -and
          $accepted.ContainsKey((Get-SymbolAt $cx $cy))) {
        $cx++
      }
      $rect = [System.Drawing.Rectangle]::new(
        $start * $tile, $cy * $tile, ($cx - $start) * $tile, $tile)
      $region.Union($rect)
    }
  }
  return ,$region
}

function Get-TopRuns([string]$symbol) {
  $runs = New-Object System.Collections.ArrayList
  for ($cy = 0; $cy -lt $script:MapHeight; $cy++) {
    $cx = 0
    while ($cx -lt $script:MapWidth) {
      if ((Get-SymbolAt $cx $cy) -ne $symbol -or
          (Test-SolidSymbol (Get-SymbolAt $cx ($cy - 1)))) {
        $cx++
        continue
      }
      $start = $cx
      while ($cx -lt $script:MapWidth -and
          (Get-SymbolAt $cx $cy) -eq $symbol -and
          -not (Test-SolidSymbol (Get-SymbolAt $cx ($cy - 1)))) {
        $cx++
      }
      [void]$runs.Add([pscustomobject]@{
        X0 = $start * $tile
        X1 = $cx * $tile
        Y = $cy * $tile
        CellY = $cy
        Length = ($cx - $start) * $tile
      })
    }
  }
  return @($runs.ToArray())
}

function Get-BottomRuns([string]$symbol) {
  $runs = New-Object System.Collections.ArrayList
  for ($cy = 0; $cy -lt $script:MapHeight; $cy++) {
    $cx = 0
    while ($cx -lt $script:MapWidth) {
      if ((Get-SymbolAt $cx $cy) -ne $symbol -or
          (Test-SolidSymbol (Get-SymbolAt $cx ($cy + 1)))) {
        $cx++
        continue
      }
      $start = $cx
      while ($cx -lt $script:MapWidth -and
          (Get-SymbolAt $cx $cy) -eq $symbol -and
          -not (Test-SolidSymbol (Get-SymbolAt $cx ($cy + 1)))) {
        $cx++
      }
      [void]$runs.Add([pscustomobject]@{
        X0 = $start * $tile
        X1 = $cx * $tile
        Y = ($cy + 1) * $tile
        CellY = $cy
        Length = ($cx - $start) * $tile
      })
    }
  }
  return @($runs.ToArray())
}

function Get-VerticalRuns([string]$symbol, [ValidateSet('left','right')]$side) {
  $runs = New-Object System.Collections.ArrayList
  $offset = if ($side -eq 'left') { -1 } else { 1 }
  for ($cx = 0; $cx -lt $script:MapWidth; $cx++) {
    $cy = 0
    while ($cy -lt $script:MapHeight) {
      if ((Get-SymbolAt $cx $cy) -ne $symbol -or
          (Test-SolidSymbol (Get-SymbolAt ($cx + $offset) $cy))) {
        $cy++
        continue
      }
      $start = $cy
      while ($cy -lt $script:MapHeight -and
          (Get-SymbolAt $cx $cy) -eq $symbol -and
          -not (Test-SolidSymbol (Get-SymbolAt ($cx + $offset) $cy))) {
        $cy++
      }
      $edgeX = if ($side -eq 'left') { $cx * $tile } else { ($cx + 1) * $tile }
      [void]$runs.Add([pscustomobject]@{
        X = $edgeX
        Y0 = $start * $tile
        Y1 = $cy * $tile
        Length = ($cy - $start) * $tile
        Side = $side
      })
    }
  }
  return @($runs.ToArray())
}

function Fill-Region($bitmap, $region, $color) {
  $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
  $graphics.CompositingMode =
    [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  $brush = [System.Drawing.SolidBrush]::new($color)
  $graphics.FillRegion($brush, $region)
  $brush.Dispose()
  $graphics.Dispose()
}

function Draw-FoundationTexture {
  param(
    $bitmap,
    $region,
    [ValidateSet('soil','stone','wood')] [string]$material,
    [int]$seed
  )

  # Seis tonos por material permiten construir volumen aun donde no cae ningun
  # macrotile. La base deliberadamente oscura evita la gran masa naranja/marron
  # que se leia como un rectangulo provisional entre las piezas del atlas.
  $palette = if ($material -eq 'soil') {
    @(
      (New-Color 34 28 26), (New-Color 48 34 28),
      (New-Color 63 42 29), (New-Color 78 50 31),
      (New-Color 99 66 38), (New-Color 131 91 51)
    )
  } elseif ($material -eq 'stone') {
    @(
      (New-Color 25 36 37), (New-Color 34 47 47),
      (New-Color 44 58 56), (New-Color 58 72 68),
      (New-Color 78 91 84), (New-Color 109 119 105)
    )
  } else {
    @(
      (New-Color 37 25 22), (New-Color 51 31 23),
      (New-Color 68 40 25), (New-Color 88 52 28),
      (New-Color 117 72 36), (New-Color 151 100 51)
    )
  }

  Fill-Region $bitmap $region $palette[2]
  $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
  $graphics.CompositingMode =
    [System.Drawing.Drawing2D.CompositingMode]::SourceOver
  $graphics.SmoothingMode =
    [System.Drawing.Drawing2D.SmoothingMode]::None
  $graphics.SetClip($region, [System.Drawing.Drawing2D.CombineMode]::Replace)

  $deepBrush = [System.Drawing.SolidBrush]::new($palette[0])
  $darkBrush = [System.Drawing.SolidBrush]::new($palette[1])
  $midBrush = [System.Drawing.SolidBrush]::new($palette[3])
  $lightBrush = [System.Drawing.SolidBrush]::new($palette[4])
  $shineBrush = [System.Drawing.SolidBrush]::new($palette[5])

  # Estratos anchos, quebrados y superpuestos. No reinician en los limites de
  # celda, de modo que el terreno se percibe como una sola masa geologica.
  $spacing = if ($material -eq 'wood') { 13 } elseif ($material -eq 'stone') { 39 } else { 31 }
  $amplitude = if ($material -eq 'stone') { 5.0 } elseif ($material -eq 'wood') { 2.5 } else { 8.0 }
  for ($baseY = 11 + ($seed % 19); $baseY -lt $script:WorldHeight; $baseY += $spacing) {
    [System.Drawing.Point[]]$points = @()
    for ($x = -24; $x -le $script:WorldWidth + 24; $x += 12) {
      $wave = [int][Math]::Round(
        $amplitude * [Math]::Sin(($x + $seed * 7) / 89.0) +
        2.8 * [Math]::Sin(($x - $seed * 3) / 29.0) +
        1.4 * [Math]::Sin(($x + $baseY) / 13.0))
      $points += [System.Drawing.Point]::new($x, $baseY + $wave)
    }
    if ($points.Count -gt 1) {
      $bandIndex = [int][Math]::Floor($baseY / [double]$spacing)
      $bandColor = if (($bandIndex % 4) -eq 0) {
        $palette[0]
      } elseif (($bandIndex % 4) -eq 2) {
        $palette[3]
      } else {
        $palette[1]
      }
      $bandWidth = if ($material -eq 'wood') {
        3 + ($bandIndex % 3)
      } else {
        5 + ($bandIndex % 5)
      }
      $bandPen = [System.Drawing.Pen]::new($bandColor, $bandWidth)
      $graphics.DrawLines($bandPen, $points)
      $bandPen.Dispose()

      # Luz de un pixel en el labio superior de algunos estratos: forma, no ruido.
      if (($bandIndex % 3) -eq 1) {
        [System.Drawing.Point[]]$highlight = @()
        foreach ($point in $points) {
          $highlight += [System.Drawing.Point]::new($point.X, $point.Y - 2)
        }
        $highlightPen = [System.Drawing.Pen]::new($palette[4], 1)
        $graphics.DrawLines($highlightPen, $highlight)
        $highlightPen.Dispose()
      }
    }
  }

  # Grumos de 1..4 px con agrupacion determinista. Son suficientemente densos
  # para romper cualquier relleno plano, pero siguen subordinados a los estratos.
  $stepX = if ($material -eq 'wood') { 11 } else { 9 }
  $stepY = if ($material -eq 'wood') { 7 } else { 8 }
  for ($y = 3; $y -lt $script:WorldHeight; $y += $stepY) {
    for ($x = 3; $x -lt $script:WorldWidth; $x += $stepX) {
      $hash = Get-StableHash01 $x $y ($seed + 37)
      if ($hash -lt 0.54) { continue }
      $jitterX = [int](4 * (Get-StableHash01 $y $x ($seed + 38)))
      $jitterY = [int](3 * (Get-StableHash01 ($x + 7) $y ($seed + 39)))
      $brush = if ($hash -gt 0.93) {
        $shineBrush
      } elseif ($hash -gt 0.77) {
        $lightBrush
      } else {
        $darkBrush
      }
      $width = 1 + [int](3 * (Get-StableHash01 ($x + 11) $y ($seed + 40)))
      $height = if ($hash -gt 0.88) { 2 } else { 1 }
      $graphics.FillRectangle(
        $brush, $x + $jitterX, $y + $jitterY, $width, $height)
    }
  }

  # Piedras, terrones y nudos pequeños ocupan los huecos entre macroformas. Cada
  # uno nace de coordenadas globales y cambia de proporcion, por lo que no forma
  # un mosaico reconocible de 32 o 64 px.
  $featureStepX = if ($material -eq 'wood') { 137 } elseif ($material -eq 'stone') { 91 } else { 113 }
  $featureStepY = if ($material -eq 'wood') { 53 } elseif ($material -eq 'stone') { 67 } else { 73 }
  for ($baseY = 19; $baseY -lt $script:WorldHeight; $baseY += $featureStepY) {
    for ($baseX = 17; $baseX -lt $script:WorldWidth; $baseX += $featureStepX) {
      $hash = Get-StableHash01 $baseX $baseY ($seed + 51)
      if ($hash -lt 0.31) { continue }
      $x = $baseX + [int](38 * (Get-StableHash01 $baseY $baseX ($seed + 52)))
      $y = $baseY + [int](23 * (Get-StableHash01 ($baseX + 3) $baseY ($seed + 53)))
      $width = 7 + [int](14 * (Get-StableHash01 $x $y ($seed + 54)))
      $height = 5 + [int](9 * (Get-StableHash01 $y $x ($seed + 55)))

      if ($material -eq 'wood') {
        # Nudo de corteza cuadrado y vetas que lo abrazan.
        $graphics.FillRectangle($deepBrush, $x, $y, $width, $height)
        $graphics.FillRectangle(
          $midBrush, $x + 2, $y + 2,
          [Math]::Max(2, $width - 5), [Math]::Max(1, $height - 4))
        $graphics.FillRectangle(
          $shineBrush, $x + 3, $y + 2,
          [Math]::Max(1, [int]($width / 3)), 1)
        $grainPen = [System.Drawing.Pen]::new($palette[1], 2)
        $graphics.DrawLine(
          $grainPen, $x - 12, $y + [int]($height / 2),
          $x, $y + [int]($height / 2))
        $graphics.DrawLine(
          $grainPen, $x + $width, $y + [int]($height / 2),
          $x + $width + 16, $y + [int]($height / 2) - 2)
        $grainPen.Dispose()
      } else {
        # Piedra/terron con sombra abajo-derecha y luz arriba-izquierda.
        $graphics.FillRectangle($deepBrush, $x, $y + 2, $width, $height - 1)
        $graphics.FillRectangle(
          $midBrush, $x + 2, $y + 1,
          [Math]::Max(2, $width - 4), [Math]::Max(2, $height - 4))
        $graphics.FillRectangle(
          $lightBrush, $x + 3, $y + 1,
          [Math]::Max(1, [int]($width / 3)), 2)
        $graphics.FillRectangle($darkBrush, $x, $y + 2, 2, 2)
        $graphics.FillRectangle(
          $deepBrush, $x + $width - 2, $y + $height - 2, 2, 2)
      }
    }
  }

  # Venas organicas profundas. En tierra son raices bifurcadas; en roca son
  # grietas. El clip las corta exactamente por la mascara del material.
  if ($material -in @('soil','stone')) {
    $anchorX = 41 + ($seed % 97)
    while ($anchorX -lt $script:WorldWidth + 80) {
      $anchorY = 21 + [int](($script:WorldHeight - 42) *
        (Get-StableHash01 $anchorX $seed ($seed + 61)))
      $segmentCount = if ($material -eq 'soil') { 6 } else { 4 }
      $segmentHeight = if ($material -eq 'soil') {
        16 + [int](9 * (Get-StableHash01 $anchorX $anchorY ($seed + 62)))
      } else {
        11 + [int](7 * (Get-StableHash01 $anchorY $anchorX ($seed + 63)))
      }
      [System.Drawing.Point[]]$vein = @()
      for ($segment = 0; $segment -le $segmentCount; $segment++) {
        $bend = [int][Math]::Round(
          12.0 * [Math]::Sin(($segment * 1.7) + ($anchorX + $seed) / 37.0) +
          7.0 * ((Get-StableHash01 ($anchorX + $segment) $anchorY ($seed + 64)) - 0.5))
        $vein += [System.Drawing.Point]::new(
          $anchorX + $bend, $anchorY + $segment * $segmentHeight)
      }
      $outerWidth = if ($material -eq 'soil') { 7 } else { 3 }
      $innerWidth = if ($material -eq 'soil') { 3 } else { 1 }
      $outerPen = [System.Drawing.Pen]::new($palette[0], $outerWidth)
      $innerPen = [System.Drawing.Pen]::new(
        $(if ($material -eq 'soil') { $palette[5] } else { $palette[1] }),
        $innerWidth)
      $graphics.DrawLines($outerPen, $vein)
      $graphics.DrawLines($innerPen, $vein)

      if ($vein.Count -ge 4) {
        $branchStart = $vein[2]
        $branchEnd = [System.Drawing.Point]::new(
          $branchStart.X + $(if ((Get-StableHash01 $anchorX $anchorY ($seed + 65)) -gt 0.5) { 34 } else { -34 }),
          $branchStart.Y + 27)
        $graphics.DrawLine($outerPen, $branchStart, $branchEnd)
        $graphics.DrawLine($innerPen, $branchStart, $branchEnd)
      }
      $outerPen.Dispose()
      $innerPen.Dispose()
      $anchorX += 171 + [int](119 *
        (Get-StableHash01 $anchorX $anchorY ($seed + 66)))
    }
  }

  $deepBrush.Dispose()
  $darkBrush.Dispose()
  $midBrush.Dispose()
  $lightBrush.Dispose()
  $shineBrush.Dispose()
  $graphics.ResetClip()
  $graphics.Dispose()
}

function Paint-OrganicTopEdge($bitmap, $runs, [string]$material, [int]$seed) {
  $colors = if ($material -eq 'soil') {
    @(
      (New-Color 40 29 24), (New-Color 67 43 27),
      (New-Color 34 61 30), (New-Color 50 84 35),
      (New-Color 79 116 45), (New-Color 135 151 61)
    )
  } elseif ($material -eq 'stone') {
    @(
      (New-Color 30 41 41), (New-Color 47 58 55),
      (New-Color 37 63 41), (New-Color 53 82 47),
      (New-Color 83 108 57), (New-Color 124 136 72)
    )
  } else {
    @(
      (New-Color 38 25 22), (New-Color 58 34 24),
      (New-Color 78 45 25), (New-Color 101 59 29),
      (New-Color 132 82 38), (New-Color 166 112 57)
    )
  }
  $symbol = if ($material -eq 'soil') { '#' } elseif ($material -eq 'stone') { 'S' } else { '=' }

  foreach ($run in $runs) {
    # Labio fino de musgo sobre tierra/roca visible. Los tonos verdes se concentran
    # en los primeros 5 px; debajo reaparece el material base. Asi no se forma una
    # cinta verde uniforme entre macrotiles de texturas distintas.
    for ($x = $run.X0; $x -lt $run.X1; $x++) {
      $signal = [Math]::Sin(($x + $seed * 11) / 27.0) +
        0.55 * [Math]::Sin(($x - $seed * 5) / 9.0) +
        0.28 * [Math]::Sin(($x + $run.Y) / 4.5)
      $baseDepth = if ($material -eq 'wood') { 7 } elseif ($material -eq 'stone') { 6 } else { 7 }
      $depth = $baseDepth + [int][Math]::Floor(3.0 + 2.2 * $signal)
      $depth = [Math]::Max(
        $(if ($material -eq 'wood') { 6 } elseif ($material -eq 'stone') { 7 } else { 8 }),
        [Math]::Min($(if ($material -eq 'wood') { 13 } elseif ($material -eq 'stone') { 13 } else { 15 }), $depth))
      for ($dy = 0; $dy -lt $depth; $dy++) {
        $pixelY = $run.Y + $dy
        if (-not (Test-PixelInSymbol $x $pixelY $symbol)) { continue }
        $grain = Get-StableHash01 $x $pixelY ($seed + 17)
        $index = if ($dy -eq 0) {
          5
        } elseif ($dy -le 2) {
          $(if ($grain -gt 0.42) { 4 } else { 3 })
        } elseif ($dy -le 5) {
          $(if ($grain -gt 0.72) { 4 } elseif ($grain -gt 0.28) { 3 } else { 2 })
        } elseif ($dy -ge $depth - 2) {
          $(if ($grain -gt 0.74) { 1 } else { 0 })
        } else {
          $(if ($grain -gt 0.86) { 3 } elseif ($grain -gt 0.37) { 1 } else { 0 })
        }
        Set-Px $bitmap $x $pixelY $colors[$index]
      }
    }

    # Hojarasca, guijarros y pequeñas roturas recorren el tramo completo. Son
    # formas procedurales únicas; no consumen ni vulneran la distancia de atlas.
    $detailX = $run.X0 + 5 +
      [int](12 * (Get-StableHash01 $run.X0 $run.Y ($seed + 21)))
    while ($detailX -lt $run.X1 - 4) {
      $hash = Get-StableHash01 $detailX $run.Y ($seed + 22)
      $detailY = $run.Y + 5 + [int](8 * $hash)
      $detailWidth = 2 + [int](5 *
        (Get-StableHash01 $detailX $detailY ($seed + 23)))
      $detailColor = if ($material -eq 'soil' -and $hash -gt 0.62) {
        (New-Color 142 87 39)
      } elseif ($material -eq 'wood') {
        $colors[5]
      } else {
        $colors[1]
      }
      for ($dy = 0; $dy -lt 2; $dy++) {
        for ($dx = 0; $dx -lt $detailWidth; $dx++) {
          if (Test-PixelInSymbol ($detailX + $dx) ($detailY + $dy) $symbol) {
            Set-Px $bitmap ($detailX + $dx) ($detailY + $dy) $detailColor
          }
        }
      }
      $detailX += 15 + [int](22 *
        (Get-StableHash01 $detailY $detailX ($seed + 24)))
    }

    # Raicillas que atan el fleco al interior. En piedra se convierten en grietas
    # cortas; en madera, en vetas oscuras.
    $rootX = $run.X0 + 29 +
      [int](53 * (Get-StableHash01 $run.X0 $run.Y ($seed + 25)))
    while ($rootX -lt $run.X1 - 10) {
      $length = 19 + [int](37 *
        (Get-StableHash01 $rootX $run.Y ($seed + 26)))
      for ($step = 0; $step -lt $length; $step++) {
        $bend = [int][Math]::Round(
          3.0 * [Math]::Sin(($step + $rootX + $seed) / 8.0))
        $pixelX = $rootX + $bend
        $pixelY = $run.Y + 9 + $step
        if (-not (Test-PixelInSymbol $pixelX $pixelY $symbol)) { continue }
        $rootColor = if ($material -eq 'soil') {
          $(if (($step % 5) -eq 0) { (New-Color 143 91 45) } else { (New-Color 82 49 28) })
        } elseif ($material -eq 'stone') {
          (New-Color 26 37 36)
        } else {
          (New-Color 42 27 22)
        }
        Set-Px $bitmap $pixelX $pixelY $rootColor
        if ($material -eq 'soil' -and ($step % 3) -ne 0 -and
            (Test-PixelInSymbol ($pixelX + 1) $pixelY $symbol)) {
          Set-Px $bitmap ($pixelX + 1) $pixelY (New-Color 106 65 33)
        }
      }
      $rootX += 88 + [int](83 *
        (Get-StableHash01 $rootX ($run.Y + 7) ($seed + 27)))
    }
  }
}

function Ensure-OrganicTopCoverage {
  param(
    $terrain,
    $foreground,
    $runs,
    [ValidateSet('soil','stone')] [string]$material,
    [int]$seed
  )

  $symbol = if ($material -eq 'soil') { '#' } else { 'S' }
  $fringeDark = if ($material -eq 'soil') {
    (New-Color 32 75 34)
  } else {
    (New-Color 42 75 45)
  }
  $fringeMid = if ($material -eq 'soil') {
    (New-Color 70 119 42)
  } else {
    (New-Color 74 105 55)
  }
  $fringeLight = if ($material -eq 'soil') {
    (New-Color 132 154 57)
  } else {
    (New-Color 116 132 69)
  }

  foreach ($run in $runs) {
    # Las formaciones de atlas pueden cubrir el fleco mineral inicial. En los
    # salientes S realmente transitables se repone un labio de solo dos pixeles:
    # continuo para comunicar colision, pero demasiado fino para parecer otra
    # cinta modular. Las columnas estrechas no reciben este tratamiento.
    if ($material -eq 'stone' -and $run.Length -ge 96) {
      $lipDark = New-Color 63 87 46
      $lipMid = New-Color 112 132 55
      $lipLight = New-Color 164 161 66
      for ($x = $run.X0; $x -lt $run.X1; $x++) {
        $lipHash = Get-StableHash01 $x $run.Y ($seed + 37)
        if (Test-PixelInSymbol $x $run.Y $symbol) {
          Set-Px $terrain $x $run.Y `
            $(if ($lipHash -gt 0.78) { $lipLight } else { $lipMid })
        }
        if (Test-PixelInSymbol $x ($run.Y + 1) $symbol) {
          Set-Px $terrain $x ($run.Y + 1) `
            $(if ($lipHash -gt 0.48) { $lipMid } else { $lipDark })
        }
      }
    }

    # El borde interior ya se pinto antes de los macrotiles y no se vuelve a
    # repintar: hacerlo aqui tapaba piedras/raices y creaba parches verdes sin
    # transicion. Solo emergen unas pocas briznas fuera de la colision.
    for ($x = $run.X0; $x -lt $run.X1; $x++) {
      $hash = Get-StableHash01 $x $run.Y ($seed + 41)
      if ($hash -lt 0.88) { continue }
      Set-Px $foreground $x ($run.Y - 1) `
        $(if ($hash -gt 0.96) { $fringeLight } else { $fringeMid })
      if ($hash -gt 0.95) {
        Set-Px $foreground $x ($run.Y - 2) $fringeMid
      }
      if ($hash -gt 0.978) {
        $blade = 3 + [int](2 *
          (Get-StableHash01 $run.Y $x ($seed + 42)))
        for ($height = 3; $height -le $blade; $height++) {
          $bladeX = $x + [int][Math]::Round(
            [Math]::Sin(($height + $x + $seed) * 0.8))
          Set-Px $foreground $bladeX ($run.Y - $height) `
            $(if ($height -eq $blade) { $fringeLight } else { $fringeDark })
        }
      }
    }
  }
}

# Guarda y restaura la PIEL SUPERIOR del terreno: los primeros pixeles bajo la linea de
# suelo de cada columna.
#
# Existe porque el teselado del subsuelo se comia el remate. Los calcos son altos y, al
# solaparlos para que no quedara relleno base a la vista, sus bordes superiores subian
# hasta la superficie: el musgo del canto desaparecia y asomaba piedra por encima de la
# linea que se pisa. Eso rompe justo lo que mas importa, que es leer de un vistazo que
# una superficie es transitable.
#
# Se resuelve fotografiando la franja antes de teselar y devolviendola despues, en vez de
# intentar acertar con la altura de arranque de cada calco. La diferencia es que asi la
# garantia es exacta y no depende del tamano del asset que toque.
#
# SE PROTEGEN TODAS LAS MASAS DE CADA COLUMNA, no solo la primera. La primera version
# guardaba unicamente el tramo mas alto, y bajo un saliente hay dos: la cornisa y el
# suelo de abajo. El de abajo se quedaba sin proteger y le asomaban peniascos por encima
# de su linea de suelo — exactamente el defecto que esta funcion viene a evitar, pero una
# terraza mas abajo.
function Save-TopSkin($bitmap, [int]$skin) {
  $saved = @{}
  for ($x = 0; $x -lt $bitmap.Width; $x++) {
    $runs = New-Object System.Collections.ArrayList
    $inside = $false
    for ($y = 0; $y -lt $bitmap.Height; $y++) {
      $opaque = (Get-Px $bitmap $x $y).A -gt 200
      if ($opaque -and -not $inside) {
        # Arranca una masa: se fotografia su piel.
        $column = New-Object 'object[]' $skin
        for ($i = 0; $i -lt $skin; $i++) {
          $yy = $y + $i
          if ($yy -lt $bitmap.Height) { $column[$i] = Get-Px $bitmap $x $yy }
        }
        [void]$runs.Add(@{ Top = $y; Pixels = $column })
        $inside = $true
      } elseif (-not $opaque) {
        $inside = $false
      }
    }
    if ($runs.Count -gt 0) { $saved[$x] = $runs }
  }
  return $saved
}

function Restore-TopSkin($bitmap, $saved, [int]$skin) {
  foreach ($x in $saved.Keys) {
    foreach ($entry in $saved[$x]) {
      for ($i = 0; $i -lt $skin; $i++) {
        $pixel = $entry.Pixels[$i]
        if ($null -ne $pixel) { Set-Px $bitmap $x ($entry.Top + $i) $pixel }
      }
    }
  }
}

# Garantiza que TODO el subsuelo con masa suficiente lleve panel de roca y raices.
#
# El resto de pasadas coloca sus piezas recorriendo TRAMOS DE SUPERFICIE EXPUESTA, y ahi
# esta el fallo que se veia jugando: un tramo corto —los que quedan entre dos cornisas—
# no llegaba al minimo de longitud y se quedaba entero sin panel. La pantalla alternaba
# zonas con piedras, cavidades y raices con zonas de tierra completamente lisa, y esa
# diferencia canta muchisimo mas que cualquier repeticion.
#
# Este barrido no mira tramos: recorre el ANCHO DEL MAPA de punta a punta y coloca donde
# haya al menos tres celdas de tierra bajo la superficie. Con la reserva de repeticion
# activada, ninguna columna se queda sin nada.
function Ensure-DeepSoilCoverage {
  param($bitmap, $packs, $forms, $region, $usedPositions, [int]$seed)

  $x = 24
  while ($x -lt $script:WorldWidth + 80) {
    $width = 132 + [int](56 * (Get-StableHash01 $x 3 ($seed + 2)))
    $cellX = [int][Math]::Floor($x / [double]$tile)
    # Superficie de esta columna: la primera celda de tierra bajando desde arriba.
    $cellY = -1
    for ($cy = 0; $cy -lt $script:MapHeight; $cy++) {
      if ((Get-SymbolAt $cellX $cy) -eq '#') { $cellY = $cy; break }
    }
    if ($cellY -ge 0 -and (Test-DeepMaterial $x $cellY '#' 2)) {
      # SE TESELA HACIA ABAJO HASTA EL FONDO DE LA MASA, con solape entre filas. Con
      # los calcos espolvoreados quedaba relleno base a la vista entre uno y otro, que
      # es la "tierra lisa" que no queremos ver en ninguna parte.
      $floorY = $script:MapHeight * $tile
      $panelY = $cellY * $tile + 26
      $row = 0
      while ($panelY -lt $floorY -and $row -lt 8) {
        $asset = Select-DistantAsset $forms $x ($panelY + $row * 7) `
          ($seed + 3 + $row) $usedPositions $false $true
        if ($null -ne $asset) {
          Draw-SelectedAsset $bitmap $asset $packs ($x - [int]($width / 2)) `
            $panelY $width $region `
            ((Get-StableHash01 $x ($panelY + $row) ($seed + 4)) -gt 0.5)
        }
        $panelY += 72 + [int](24 * (Get-StableHash01 $x $panelY ($seed + 6)))
        $row++
      }
    }
    # Paso por debajo del ancho: los calcos se solapan y no dejan junta a la vista.
    $x += [int]($width * 0.62)
  }
}

# Estratos de sedimento en el SUBSUELO. Bandas horizontales onduladas, como el corte de
# un talud.
#
# El subsuelo era lo ultimo liso que quedaba: los bordes tienen musgo, raices y piedras,
# y por debajo habia media pantalla de marron plano. Un borde trabajado sobre un relleno
# vacio no da profundidad, da la sensacion de una calcomania sobre un bloque.
#
# LA FASE SE CALCULA CON LA COORDENADA DEL MUNDO, NO CON LA PROFUNDIDAD. Es lo que hace
# que la capa CONTINUE de una masa de terreno a la siguiente: dos cornisas a distinta
# altura comparten exactamente las mismas lineas y se leen como el mismo terreno cortado
# a dos niveles. Con la fase atada a la profundidad —el primer intento— cada bloque
# reiniciaba su patron y volvia a verse la costura entre masas, que es justo lo que
# estamos quitando.
#
# Se aplica MULTIPLICANDO sobre lo que ya hay, asi que piedras, raices y vetas siguen
# viendose: los estratos las tinen, no las tapan.
function Paint-SedimentStrata {
  param($bitmap, [int]$SurfaceSkin = 22, [double]$Strength = 1.0)

  $width = $bitmap.Width
  $height = $bitmap.Height
  for ($x = 0; $x -lt $width; $x++) {
    # La onda depende SOLO de x: la misma para toda la columna del mundo.
    $wave = [Math]::Sin($x * 0.021) * 7.0 + [Math]::Sin($x * 0.0067) * 11.0
    $top = -1
    for ($y = 0; $y -lt $height; $y++) {
      $px = Get-Px $bitmap $x $y
      if ($px.A -lt 200) { $top = -1; continue }
      if ($top -lt 0) { $top = $y }
      # El remate superior no se toca: ya esta resuelto y es lo que mas se mira.
      if (($y - $top) -lt $SurfaceSkin) { continue }

      $level = $y + $wave
      $band = [Math]::Floor($level / 13.0)
      $tone = if ($band % 3 -eq 0) { 1.16 } elseif ($band % 3 -eq 1) { 0.90 } else { 1.0 }
      # Linea de contacto entre estratos: un pixel mas oscuro que separa las capas.
      if ([Math]::Abs($level % 13.0) -lt 1.0) { $tone = 0.72 }
      $tone = 1.0 + ($tone - 1.0) * $Strength

      Set-Px $bitmap $x $y (New-Color `
        ([Math]::Min(255, [int]($px.R * $tone))) `
        ([Math]::Min(255, [int]($px.G * $tone))) `
        ([Math]::Min(255, [int]($px.B * $tone))) `
        $px.A)
    }
  }
}

function Paint-ForestStonePlatforms {
  param(
    $terrain,
    $foreground,
    $runs,
    [int]$seed
  )

  $mossDark = New-Color 34 70 34
  $mossMid = New-Color 72 111 42
  $mossLight = New-Color 137 148 58
  $barkDeep = New-Color 35 27 24
  $barkDark = New-Color 52 38 29
  $barkMid = New-Color 75 52 32
  $barkLight = New-Color 108 75 40
  $stoneDark = New-Color 45 54 52
  $stoneMid = New-Color 66 76 69
  $stoneLight = New-Color 94 101 84

  foreach ($run in $runs) {
    if ($run.Length -lt 64) { continue }

    # Solo se reinterpretan como cornisas las tiras S horizontales suspendidas.
    # Las torres/columnas verticales conservan su material mineral y su anchura.
    $isShallowPlatform = $true
    $cellX0 = [int]($run.X0 / $tile)
    $cellX1 = [int]($run.X1 / $tile)
    for ($cellX = $cellX0; $cellX -lt $cellX1; $cellX++) {
      if ((Get-SymbolAt $cellX ($run.CellY + 1)) -eq 'S') {
        $isShallowPlatform = $false
        break
      }
    }
    if (-not $isShallowPlatform) { continue }

    # Se repinta toda la celda de colision: una sola pieza de corteza, musgo y
    # piedra incrustada. Esto elimina las losas grises yuxtapuestas y hace que la
    # cornisa se lea con el mismo lenguaje forestal que el resto del mundo.
    for ($x = $run.X0; $x -lt $run.X1; $x++) {
      $wave = [Math]::Sin(($x + $seed * 3) / 17.0) +
        0.48 * [Math]::Sin(($x - $seed) / 6.0)
      $mossDepth = [Math]::Max(
        5, [Math]::Min(10, 7 + [int][Math]::Round(1.5 * $wave)))
      for ($dy = 0; $dy -lt $tile; $dy++) {
        $hash = Get-StableHash01 $x ($run.Y + $dy) ($seed + 11)
        $color = if ($dy -eq 0) {
          $(if ($hash -gt 0.72) { $mossLight } else { $mossMid })
        } elseif ($dy -lt $mossDepth) {
          $(if ($hash -gt 0.78) {
              $mossLight
            } elseif ($hash -gt 0.28) {
              $mossMid
            } else {
              $mossDark
            })
        } elseif ($dy -ge $tile - 3) {
          $barkDeep
        } elseif ((($dy + [int]($x / 11)) % 9) -eq 0) {
          $barkLight
        } elseif ($hash -gt 0.78) {
          $barkMid
        } else {
          $barkDark
        }
        Set-Px $terrain $x ($run.Y + $dy) $color
      }
    }

    # Guijarros pequenos quedan engastados en la corteza, con raiz por delante:
    # nunca forman una placa independiente ni compiten con la silueta jugable.
    $stoneX = $run.X0 + 24 +
      [int](28 * (Get-StableHash01 $run.X0 $run.Y ($seed + 12)))
    while ($stoneX -lt $run.X1 - 14) {
      $stoneWidth = 8 + [int](7 *
        (Get-StableHash01 $stoneX $run.Y ($seed + 13)))
      $stoneHeight = 5 + [int](4 *
        (Get-StableHash01 $run.Y $stoneX ($seed + 14)))
      $stoneY = $run.Y + 15 + [int](7 *
        (Get-StableHash01 ($stoneX + 3) $run.Y ($seed + 15)))
      for ($dy = 0; $dy -lt $stoneHeight; $dy++) {
        $halfWidth = [Math]::Max(
          1, [int][Math]::Round(
            ($stoneWidth / 2.0) *
            [Math]::Sin([Math]::PI * ($dy + 1) / ($stoneHeight + 1))))
        for ($dx = -$halfWidth; $dx -le $halfWidth; $dx++) {
          $px = $stoneX + $dx
          $py = $stoneY + $dy
          if (-not (Test-PixelInSymbol $px $py 'S')) { continue }
          $stoneColor = if ($dy -le 1 -and $dx -lt 1) {
            $stoneLight
          } elseif ($dy -ge $stoneHeight - 2) {
            $stoneDark
          } else {
            $stoneMid
          }
          Set-Px $terrain $px $py $stoneColor
        }
      }

      # Una raiz curva abraza el guijarro y lo integra con la masa de corteza.
      for ($step = -6; $step -le $stoneWidth + 5; $step++) {
        $rootX = $stoneX - [int]($stoneWidth / 2) + $step
        $rootY = $stoneY + [int]($stoneHeight / 2) +
          [int][Math]::Round(2.4 * [Math]::Sin(($step + $seed) / 4.0))
        if (Test-PixelInSymbol $rootX $rootY 'S') {
          Set-Px $terrain $rootX $rootY $barkLight
          if (Test-PixelInSymbol $rootX ($rootY + 1) 'S') {
            Set-Px $terrain $rootX ($rootY + 1) $barkDeep
          }
        }
      }
      $stoneX += 67 + [int](44 *
        (Get-StableHash01 $stoneX ($run.Y + 5) ($seed + 16)))
    }

    # Raicillas colgantes atan el cuerpo a la profundidad y separan claramente la
    # plataforma del fondo. Su primer tramo nace dentro de la colision.
    $rootX = $run.X0 + 18
    while ($rootX -lt $run.X1 - 8) {
      $length = 23 + [int](17 *
        (Get-StableHash01 $rootX $run.Y ($seed + 17)))
      for ($step = 0; $step -lt $length; $step++) {
        $px = $rootX + [int][Math]::Round(
          2.5 * [Math]::Sin(($step + $rootX + $seed) / 7.0))
        $py = $run.Y + 9 + $step
        $color = if (($step % 4) -eq 0) { $barkLight } else { $barkDeep }
        if ($py -lt $run.Y + $tile) {
          if (Test-PixelInSymbol $px $py 'S') {
            Set-Px $terrain $px $py $color
          }
        } elseif ($py -lt $script:WorldHeight) {
          Set-Px $foreground $px $py $color
          if (($step % 3) -ne 0) {
            Set-Px $foreground ($px + 1) $py $barkDark
          }
        }
      }
      $rootX += 39 + [int](31 *
        (Get-StableHash01 $rootX ($run.Y + 2) ($seed + 18)))
    }
  }
}

function Paint-OrganicVerticalEdge {
  param(
    $bitmap,
    $walls,
    [ValidateSet('#','S')] [string]$symbol,
    [ValidateSet('left','right')] [string]$side,
    [int]$seed
  )

  $colors = if ($symbol -eq '#') {
    @(
      (New-Color 26 31 25), (New-Color 42 39 27),
      (New-Color 65 48 29), (New-Color 91 62 33),
      (New-Color 117 82 43), (New-Color 38 73 34)
    )
  } else {
    @(
      (New-Color 24 34 35), (New-Color 34 46 45),
      (New-Color 47 60 57), (New-Color 63 75 69),
      (New-Color 87 98 88), (New-Color 40 69 45)
    )
  }

  foreach ($wall in $walls) {
    for ($y = $wall.Y0; $y -lt $wall.Y1; $y++) {
      $signal = [Math]::Sin(($y + $seed * 7) / 23.0) +
        0.52 * [Math]::Sin(($y - $seed * 3) / 7.0)
      $depth = [Math]::Max(9, [Math]::Min(
        25, 15 + [int][Math]::Round(5.0 * $signal)))
      for ($offset = 0; $offset -lt $depth; $offset++) {
        $x = if ($side -eq 'left') {
          $wall.X + $offset
        } else {
          $wall.X - 1 - $offset
        }
        if (-not (Test-PixelInSymbol $x $y $symbol)) { continue }
        $hash = Get-StableHash01 $x $y ($seed + 31)
        $index = if ($offset -le 1) {
          5
        } elseif ($offset -ge $depth - 3) {
          0
        } elseif ($hash -gt 0.84) {
          4
        } elseif ($hash -gt 0.38) {
          3
        } else {
          2
        }
        Set-Px $bitmap $x $y $colors[$index]
      }
    }

    # Una vena continua evita que una pared larga dependa de una unica pieza.
    $veinY = $wall.Y0 + 12
    while ($veinY -lt $wall.Y1 - 8) {
      $length = [Math]::Min(
        58 + [int](44 * (Get-StableHash01 $wall.X $veinY ($seed + 32))),
        $wall.Y1 - $veinY)
      for ($step = 0; $step -lt $length; $step++) {
        $inside = 7 + [int][Math]::Round(
          4.0 * [Math]::Sin(($step + $veinY + $seed) / 11.0))
        $x = if ($side -eq 'left') {
          $wall.X + $inside
        } else {
          $wall.X - 1 - $inside
        }
        $y = $veinY + $step
        if (-not (Test-PixelInSymbol $x $y $symbol)) { continue }
        Set-Px $bitmap $x $y $colors[0]
        $highlightX = if ($side -eq 'left') { $x + 1 } else { $x - 1 }
        if (Test-PixelInSymbol $highlightX $y $symbol) {
          Set-Px $bitmap $highlightX $y $colors[4]
        }
      }
      $veinY += 79 + [int](53 *
        (Get-StableHash01 $veinY $wall.X ($seed + 33)))
    }
  }
}

function Carve-OrganicTerrainSilhouette {
  param(
    $bitmap,
    $leftWalls,
    $rightWalls,
    $bottomRuns,
    [ValidateSet('#','S')] [string]$symbol,
    [int]$seed
  )

  # La colision sigue siendo la cuadricula ASCII, pero su ilustracion no debe
  # revelar esa cuadricula. Se elimina alpha EN EL INTERIOR de cada borde
  # expuesto para convertir paredes y bajos perfectamente rectos en perfiles
  # erosionados. El aire no se pinta nunca: raices y lianas que sobresalen viven
  # en foreground y no alteran la lectura del foso.
  #
  # SE PUEDE TALLAR PORQUE LA COLISION SIGUE AL DIBUJO.
  #
  # Durante un tiempo esto no fue cierto y hubo que dejar la roca sin tallar: la
  # colision era un cuadrado de 32x32 por celda, asi que cada pixel vaciado aqui era
  # aire contra el que se chocaba. Se vio en las columnas S del nivel 1, que son de UNA
  # celda con aire a los dos lados: el recorte entraba por izquierda y por derecha a la
  # vez y dejaba la torre en un 53 % de su huella fisica.
  #
  # Ahora `AuthoredTerrainLayer` recorta el poligono de cada celda expuesta al alfa
  # real, asi que el perfil erosionado y la fisica vuelven a decir lo mismo. La
  # condicion que hay que respetar desde aqui es la de mas abajo: no pintar NUNCA fuera
  # de la mascara de colision, porque eso si sigue siendo dibujo sin fisica.
  $transparent = New-Color 0 0 0 0
  foreach ($sideInfo in @(
      @{Side='left';Walls=$leftWalls},
      @{Side='right';Walls=$rightWalls})) {
    $side = [string]$sideInfo.Side
    foreach ($wall in $sideInfo.Walls) {
      for ($y = $wall.Y0; $y -lt $wall.Y1; $y++) {
        $distanceToEnd = [Math]::Min(
          $y - $wall.Y0, ($wall.Y1 - 1) - $y)
        $cornerBoost = [int][Math]::Round(
          [Math]::Max(0, 15 - $distanceToEnd) * 0.56)
        $signal = [Math]::Sin(($y + $seed * 5) / 8.0) +
          0.62 * [Math]::Sin(($y - $seed * 3) / 3.7)
        $depth = 5 + [int][Math]::Round(2.5 * $signal) + $cornerBoost

        # Una columna de una sola celda puede tener ambos lados al aire. En ese
        # caso se limita el recorte para conservar una masa visual reconocible.
        $cellX = if ($side -eq 'left') {
          [int][Math]::Floor($wall.X / [double]$tile)
        } else {
          [int][Math]::Floor(($wall.X - 1) / [double]$tile)
        }
        $cellY = [int][Math]::Floor($y / [double]$tile)
        $oppositeX = if ($side -eq 'left') { $cellX + 1 } else { $cellX - 1 }
        $thinAtThisRow = -not (
          Test-SolidSymbol (Get-SymbolAt $oppositeX $cellY))
        $maximumDepth = if ($thinAtThisRow) { 7 } else { 18 }
        $depth = [Math]::Max(2, [Math]::Min($maximumDepth, $depth))

        for ($offset = 0; $offset -lt $depth; $offset++) {
          $x = if ($side -eq 'left') {
            $wall.X + $offset
          } else {
            $wall.X - 1 - $offset
          }
          if (Test-PixelInSymbol $x $y $symbol) {
            Set-Px $bitmap $x $y $transparent
          }
        }
      }
    }
  }

  # El bajo de una plataforma flotante tambien delata el rectangulo aunque sus
  # lados esten trabajados. Un perfil independiente rompe esa arista y redondea
  # las esquinas inferiores sin acercarse a la superficie jugable.
  foreach ($run in $bottomRuns) {
    for ($x = $run.X0; $x -lt $run.X1; $x++) {
      $distanceToEnd = [Math]::Min(
        $x - $run.X0, ($run.X1 - 1) - $x)
      $endBoost = [int][Math]::Round(
        [Math]::Max(0, 13 - $distanceToEnd) * 0.31)
      $signal = [Math]::Sin(($x + $seed * 7) / 10.0) +
        0.55 * [Math]::Sin(($x - $seed * 2) / 4.3)
      $depth = 4 + [int][Math]::Round(2.2 * $signal) + $endBoost
      $depth = [Math]::Max(2, [Math]::Min(14, $depth))
      for ($offset = 0; $offset -lt $depth; $offset++) {
        $y = $run.Y - 1 - $offset
        if (Test-PixelInSymbol $x $y $symbol) {
          Set-Px $bitmap $x $y $transparent
        }
      }
    }
  }
}

function Draw-ProceduralEndCap {
  param(
    $bitmap,
    [int]$edgeX,
    [int]$surfaceY,
    [ValidateSet('left','right')] [string]$side,
    [ValidateSet('soil','stone','wood')] [string]$material,
    [int]$seed
  )

  # Esta capa puede sobresalir de la mascara de colision: solo son raices, piedras
  # y fibras finas. Nunca se pinta una placa de relleno en el aire del foso.
  $direction = if ($side -eq 'left') { -1 } else { 1 }
  $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
  $graphics.CompositingMode =
    [System.Drawing.Drawing2D.CompositingMode]::SourceOver
  $graphics.SmoothingMode =
    [System.Drawing.Drawing2D.SmoothingMode]::None

  if ($material -ne 'stone') {
    $outerColor = if ($material -eq 'wood') {
      (New-Color 41 27 22)
    } else {
      (New-Color 40 29 24)
    }
    $innerColor = if ($material -eq 'wood') {
      (New-Color 128 78 37)
    } else {
      (New-Color 112 70 35)
    }
    $outerPen = [System.Drawing.Pen]::new($outerColor, 3)
    $innerPen = [System.Drawing.Pen]::new($innerColor, 1)
    for ($index = 0; $index -lt 3; $index++) {
      $anchorY = $surfaceY + 5 + $index * 4
      $reach = 8 + [int](11 *
        (Get-StableHash01 $edgeX $anchorY ($seed + 11)))
      $drop = 11 + [int](18 *
        (Get-StableHash01 $anchorY $edgeX ($seed + 12)))
      $bendA = [int](3 *
        (Get-StableHash01 ($edgeX + $index) $surfaceY ($seed + 13)))
      $bendB = [int](3 *
        (Get-StableHash01 $surfaceY ($edgeX + $index) ($seed + 14)))
      [System.Drawing.Point[]]$points = @(
        [System.Drawing.Point]::new($edgeX - $direction * 3, $anchorY),
        [System.Drawing.Point]::new(
          $edgeX + $direction * (2 + $bendA), $anchorY + 4),
        [System.Drawing.Point]::new(
          $edgeX + $direction * ([int]($reach * 0.48) + $bendB),
          $anchorY + [int]($drop * 0.42)),
        [System.Drawing.Point]::new(
          $edgeX + $direction * [int]($reach * 0.74),
          $anchorY + [int]($drop * 0.72)),
        [System.Drawing.Point]::new(
          $edgeX + $direction * $reach, $anchorY + $drop)
      )
      $graphics.DrawLines($outerPen, $points)
      $graphics.DrawLines($innerPen, $points)

      # Bifurcacion corta hacia fuera: nunca vuelve al borde y, por tanto, no
      # forma V, hexagono ni corchete alrededor de la plataforma.
      $branchStart = $points[2]
      $branchEnd = [System.Drawing.Point]::new(
        $branchStart.X + $direction * (3 + $index),
        $branchStart.Y + 5 + $index)
      $graphics.DrawLine($outerPen, $branchStart, $branchEnd)
      $graphics.DrawLine($innerPen, $branchStart, $branchEnd)
    }
    $outerPen.Dispose()
    $innerPen.Dispose()
  }
  $graphics.Dispose()
}

function Get-ScaledCellHeight($pack, [int]$cellIndex, [int]$targetWidth) {
  $source = $pack.Cells[$cellIndex]
  return [Math]::Max(1, [int][Math]::Round(
    $source.Height * $targetWidth / [double]$source.Width))
}

function Get-ScaledSupportOffset($pack, [int]$cellIndex, [int]$targetWidth) {
  $source = $pack.Cells[$cellIndex]
  $sampleColumns = [int][Math]::Ceiling($source.Width / 2.0)
  $required = [Math]::Max(8, [int][Math]::Ceiling($sampleColumns * 0.52))
  $bestY = 0
  $bestCount = -1
  for ($y = 0; $y -lt $source.Height; $y++) {
    $opaque = 0
    for ($x = 0; $x -lt $source.Width; $x += 2) {
      if ($source.GetPixel($x, $y).A -gt 24) { $opaque++ }
    }
    if ($opaque -gt $bestCount) {
      $bestCount = $opaque
      $bestY = $y
    }
    if ($opaque -ge $required) {
      return [Math]::Max(0, [int][Math]::Round(
        $y * $targetWidth / [double]$source.Width))
    }
  }
  return [Math]::Max(0, [int][Math]::Round(
    $bestY * $targetWidth / [double]$source.Width))
}

function Draw-AtlasCell {
  param(
    $target,
    $pack,
    [int]$cellIndex,
    [int]$x,
    [int]$y,
    [int]$targetWidth,
    $clipRegion = $null,
    [bool]$flipX = $false
  )

  if ($cellIndex -lt 0 -or $cellIndex -ge $pack.Cells.Count) {
    throw "Indice $cellIndex fuera de rango en el atlas $($pack.Name)"
  }
  $source = $pack.Cells[$cellIndex]
  $drawSource = $source
  if ($flipX) {
    $drawSource = $source.Clone()
    $drawSource.RotateFlip([System.Drawing.RotateFlipType]::RotateNoneFlipX)
  }
  $targetHeight = Get-ScaledCellHeight $pack $cellIndex $targetWidth
  $destination = [System.Drawing.Rectangle]::new(
    $x, $y, $targetWidth, $targetHeight)
  $sourceRect = [System.Drawing.Rectangle]::new(
    0, 0, $drawSource.Width, $drawSource.Height)

  $graphics = [System.Drawing.Graphics]::FromImage($target)
  $graphics.CompositingMode =
    [System.Drawing.Drawing2D.CompositingMode]::SourceOver
  $graphics.InterpolationMode =
    [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $graphics.PixelOffsetMode =
    [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $graphics.SmoothingMode =
    [System.Drawing.Drawing2D.SmoothingMode]::None
  if ($null -ne $clipRegion) {
    $graphics.SetClip(
      $clipRegion, [System.Drawing.Drawing2D.CombineMode]::Replace)
  }
  $graphics.DrawImage(
    $drawSource, $destination, $sourceRect,
    [System.Drawing.GraphicsUnit]::Pixel)
  $graphics.Dispose()
  if ($flipX) { $drawSource.Dispose() }
}

function Select-DistantAsset {
  param(
    $candidates,
    [int]$x,
    [int]$y,
    [int]$seed,
    $usedPositions,
    [bool]$uniquePerLevel = $false,
    # Para quien NO puede quedarse sin dibujo. Ver la reserva de mas abajo.
    [bool]$allowRepeat = $false
  )

  $eligible = New-Object System.Collections.ArrayList
  foreach ($candidate in $candidates) {
    # La orientacion espejada es una variante visual real: cambia silueta,
    # apoyos y vegetacion. Se registra por separado para disponer de suficientes
    # plataformas organicas sin recurrir a bloques de tierra rectangulares.
    $orientation = if (
        $candidate.ContainsKey('Flip') -and [bool]$candidate.Flip) {
      'flip'
    } else {
      'normal'
    }
    $key = "{0}:{1}:{2}" -f $candidate.Pack, $candidate.Cell, $orientation
    $farEnough = $true
    if ($usedPositions.ContainsKey($key)) {
      if ($uniquePerLevel) {
        $farEnough = $false
      }
      foreach ($point in $usedPositions[$key]) {
        if (-not $farEnough) { break }
        $dx = [int64]$x - $point.X
        $dy = [int64]$y - $point.Y
        if ($dx * $dx + $dy * $dy -lt $minimumRepeatDistanceSquared) {
          $farEnough = $false
          break
        }
      }
    }
    if ($farEnough) { [void]$eligible.Add($candidate) }
  }

  # RESERVA PARA QUIEN NO PUEDE QUEDARSE SIN DIBUJO.
  #
  # `$uniquePerLevel` gasta cada pieza una sola vez por nivel, y solo hay 6 troncos.
  # El nivel 5 tiene 11 tramos de plataforma: a partir del septimo esto devolvia null,
  # el llamante hacia `if ($null -ne $asset)` y el tramo se quedaba SIN PINTAR. La
  # colision seguia ahi, asi que el jugador caminaba sobre el aire — es el "personaje
  # flotando en una plataforma invisible" del reporte, y el motivo de que el propio
  # validador abortase el horneado del nivel 5.
  #
  # `$allowRepeat` extiende la reserva a las piedras, raices y musgo del SUBSUELO, por
  # un motivo reportado mirando el juego: cuando la regla de los 768 px no encontraba
  # variante legal, el tramo se quedaba en tierra lisa. El resultado eran zonas con
  # piedras y raices junto a zonas peladas, y la diferencia entre unas y otras se nota
  # muchisimo mas que ver una piedra repetida a media pantalla de distancia.
  #
  # Repetir una pieza a la maxima distancia posible es peor que la regla de los 768 px
  # y mucho mejor que no dibujar nada.
  if ($eligible.Count -eq 0 -and ($uniquePerLevel -or $allowRepeat)) {
    $best = $null
    $bestDistance = [double]-1
    foreach ($candidate in $candidates) {
      $orientation = if (
          $candidate.ContainsKey('Flip') -and [bool]$candidate.Flip) {
        'flip'
      } else {
        'normal'
      }
      $key = "{0}:{1}:{2}" -f $candidate.Pack, $candidate.Cell, $orientation
      $nearest = [double]::PositiveInfinity
      if ($usedPositions.ContainsKey($key)) {
        foreach ($point in $usedPositions[$key]) {
          $dx = [int64]$x - $point.X
          $dy = [int64]$y - $point.Y
          $distance = [double]($dx * $dx + $dy * $dy)
          if ($distance -lt $nearest) { $nearest = $distance }
        }
      }
      if ($nearest -gt $bestDistance) {
        $bestDistance = $nearest
        $best = $candidate
      }
    }
    if ($null -ne $best) { [void]$eligible.Add($best) }
  }

  if ($eligible.Count -eq 0) { return $null }

  $start = [int][Math]::Floor(
    (Get-StableHash01 $x $y $seed) * $eligible.Count)
  if ($start -ge $eligible.Count) { $start = $eligible.Count - 1 }
  $choice = $eligible[$start]
  $choiceOrientation = if (
      $choice.ContainsKey('Flip') -and [bool]$choice.Flip) {
    'flip'
  } else {
    'normal'
  }
  $choiceKey = "{0}:{1}:{2}" -f `
    $choice.Pack, $choice.Cell, $choiceOrientation
  if (-not $usedPositions.ContainsKey($choiceKey)) {
    $usedPositions[$choiceKey] = New-Object System.Collections.ArrayList
  }
  [void]$usedPositions[$choiceKey].Add(
    [System.Drawing.Point]::new($x, $y))
  return $choice
}

function Draw-SelectedAsset {
  param(
    $target,
    $asset,
    $packs,
    [int]$x,
    [int]$y,
    [int]$width,
    $clipRegion = $null,
    [bool]$flipX = $false
  )
  if ($null -eq $asset) { return }
  $assetFlip = $asset.ContainsKey('Flip') -and [bool]$asset.Flip
  $finalFlip = $flipX -xor $assetFlip
  Draw-AtlasCell $target $packs[$asset.Pack] ([int]$asset.Cell) `
    $x $y $width $clipRegion $finalFlip
}

function Test-DeepMaterial([int]$pixelX, [int]$cellY, [string]$symbol,
    [int]$depth = 2) {
  $cellX = [int][Math]::Floor($pixelX / [double]$tile)
  for ($step = 0; $step -lt $depth; $step++) {
    if ((Get-SymbolAt $cellX ($cellY + $step)) -ne $symbol) {
      return $false
    }
  }
  return $true
}

function Assert-ForegroundAnchoring($foreground, [int]$levelNumber) {
  # Componentes a 4 px: bastante finos para detectar una roca/tronco flotante y
  # mucho mas baratos que otro flood fill a resolucion completa.
  $stride = 4
  $gridWidth = [int][Math]::Ceiling($foreground.Width / [double]$stride)
  $gridHeight = [int][Math]::Ceiling($foreground.Height / [double]$stride)
  $gridSize = $gridWidth * $gridHeight
  $occupied = New-Object 'System.Boolean[]' $gridSize
  $supported = New-Object 'System.Boolean[]' $gridSize
  $visited = New-Object 'System.Boolean[]' $gridSize

  for ($gridY = 0; $gridY -lt $gridHeight; $gridY++) {
    for ($gridX = 0; $gridX -lt $gridWidth; $gridX++) {
      $index = $gridY * $gridWidth + $gridX
      $x0 = $gridX * $stride
      $y0 = $gridY * $stride
      for ($dy = 0; $dy -lt $stride -and $y0 + $dy -lt $foreground.Height; $dy++) {
        for ($dx = 0; $dx -lt $stride -and $x0 + $dx -lt $foreground.Width; $dx++) {
          $px = $x0 + $dx
          $py = $y0 + $dy
          if ($foreground.GetPixel($px, $py).A -le 16) { continue }
          $occupied[$index] = $true
          foreach ($probeY in @($py, ($py + 4), ($py + 8))) {
            if ($probeY -ge $script:WorldHeight) { continue }
            $cellX = [int][Math]::Floor($px / [double]$tile)
            $cellY = [int][Math]::Floor($probeY / [double]$tile)
            if (Test-SolidSymbol (Get-SymbolAt $cellX $cellY)) {
              $supported[$index] = $true
              break
            }
          }
        }
      }
    }
  }

  $neighbors = @(
    @(-1,-1), @(0,-1), @(1,-1),
    @(-1, 0),          @(1, 0),
    @(-1, 1), @(0, 1), @(1, 1)
  )
  for ($start = 0; $start -lt $gridSize; $start++) {
    if (-not $occupied[$start] -or $visited[$start]) { continue }
    $queue = [System.Collections.Generic.Queue[int]]::new()
    $queue.Enqueue($start)
    $visited[$start] = $true
    $componentIndices = New-Object System.Collections.ArrayList
    $componentCells = 0
    $isSupported = $false
    $minGridX = $gridWidth
    $maxGridX = 0
    $minGridY = $gridHeight
    $maxGridY = 0
    while ($queue.Count -gt 0) {
      $current = $queue.Dequeue()
      [void]$componentIndices.Add($current)
      $componentCells++
      if ($supported[$current]) { $isSupported = $true }
      $currentX = $current % $gridWidth
      $currentY = [int][Math]::Floor($current / [double]$gridWidth)
      if ($currentX -lt $minGridX) { $minGridX = $currentX }
      if ($currentX -gt $maxGridX) { $maxGridX = $currentX }
      if ($currentY -lt $minGridY) { $minGridY = $currentY }
      if ($currentY -gt $maxGridY) { $maxGridY = $currentY }
      foreach ($delta in $neighbors) {
        $nextX = $currentX + [int]$delta[0]
        $nextY = $currentY + [int]$delta[1]
        if ($nextX -lt 0 -or $nextY -lt 0 -or
            $nextX -ge $gridWidth -or $nextY -ge $gridHeight) {
          continue
        }
        $next = $nextY * $gridWidth + $nextX
        if (-not $occupied[$next] -or $visited[$next]) { continue }
        $visited[$next] = $true
        $queue.Enqueue($next)
      }
    }
    # Una macroforma grande sin apoyo sigue siendo un error de composicion.
    if ($componentCells -ge 80 -and -not $isSupported) {
      $bounds = "{0},{1}..{2},{3}" -f `
        ($minGridX * $stride), ($minGridY * $stride),
        (($maxGridX + 1) * $stride), (($maxGridY + 1) * $stride)
      throw "Foreground flotante en nivel ${levelNumber}: $componentCells bloques, bounds $bounds"
    }

    # Los atlas pueden contener accesorios separados de su masa principal. Si
    # una isla mediana no toca ni tiene terreno/plataforma a 8 px debajo, se
    # elimina: evita discos y recortes decorativos suspendidos. Se conservan los
    # microdetalles (<5 bloques) y todo follaje realmente apoyado.
    if ($componentCells -ge 5 -and -not $isSupported) {
      foreach ($componentIndex in $componentIndices) {
        $componentGridX = $componentIndex % $gridWidth
        $componentGridY = [int][Math]::Floor(
          $componentIndex / [double]$gridWidth)
        $eraseX = $componentGridX * $stride
        $eraseY = $componentGridY * $stride
        for ($dy = 0; $dy -lt $stride -and
            $eraseY + $dy -lt $foreground.Height; $dy++) {
          for ($dx = 0; $dx -lt $stride -and
              $eraseX + $dx -lt $foreground.Width; $dx++) {
            $foreground.SetPixel(
              $eraseX + $dx, $eraseY + $dy,
              [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
          }
        }
      }
    }
  }
}

function Assert-VisualLayers {
  param(
    $terrain,
    $foreground,
    $secret,
    [int]$levelNumber
  )
  if ($terrain.Width -ne $script:WorldWidth -or
      $terrain.Height -ne $script:WorldHeight) {
    throw "Dimensiones incorrectas en terrain del nivel $levelNumber"
  }
  if ($foreground.Width -ne $script:WorldWidth -or
      $foreground.Height -ne $script:WorldHeight) {
    throw "Dimensiones incorrectas en foreground del nivel $levelNumber"
  }
  if ($levelNumber -le 8 -and
      ($null -eq $secret -or $secret.Width -ne $script:WorldWidth -or
       $secret.Height -ne $script:WorldHeight)) {
    throw "Dimensiones incorrectas en secret del nivel $levelNumber"
  }

  $terrainAlpha = 0
  $foregroundAlpha = 0
  $secretAlpha = 0
  for ($cy = 0; $cy -lt $script:MapHeight; $cy++) {
    for ($cx = 0; $cx -lt $script:MapWidth; $cx++) {
      $symbol = Get-SymbolAt $cx $cy
      $platformArtPixels = 0
      $platformLinePixels = 0
      $platformSupportColumns = 0
      $solidArtPixels = 0
      # Revision pixel a pixel: ademas de confirmar el centro, detecta un unico
      # agujero de alpha o un sangrado de interpolacion en cualquier borde.
      for ($localY = 0; $localY -lt $tile; $localY++) {
        for ($localX = 0; $localX -lt $tile; $localX++) {
          $px = $cx * $tile + $localX
          $py = $cy * $tile + $localY
          $terrainPixel = $terrain.GetPixel($px, $py)
          if ($terrainPixel.A -gt 0) { $terrainAlpha++ }
          if ($symbol -in @('#','S')) {
            if ($terrainPixel.A -gt 0) { $solidArtPixels++ }
            if ($terrainPixel.A -ne 255) {
              $leftCarve = -not (
                Test-SolidSymbol (Get-SymbolAt ($cx - 1) $cy)) -and
                $localX -lt 20
              $rightCarve = -not (
                Test-SolidSymbol (Get-SymbolAt ($cx + 1) $cy)) -and
                $localX -ge ($tile - 20)
              $bottomCarve = -not (
                Test-SolidSymbol (Get-SymbolAt $cx ($cy + 1))) -and
                $localY -ge ($tile - 15)
              if (-not ($leftCarve -or $rightCarve -or $bottomCarve)) {
                throw "Recorte de terrain fuera de borde en nivel $levelNumber, celda ($cx,$cy), pixel ($px,$py), simbolo $symbol"
              }
            }
          }
          if ($symbol -eq 'X' -and $terrainPixel.A -ne 0) {
            throw "Terrain pinta el muro secreto X en nivel $levelNumber, pixel ($px,$py)"
          }
          if (-not (Test-SolidSymbol $symbol) -and $terrainPixel.A -ne 0) {
            throw "Terrain pinta aire en nivel $levelNumber, pixel ($px,$py)"
          }
          if ($symbol -eq '=' -and $foreground.GetPixel($px, $py).A -gt 0) {
            $platformArtPixels++
          }
          if ($levelNumber -le 8) {
            $secretPixel = $secret.GetPixel($px, $py)
            if ($secretPixel.A -gt 0) { $secretAlpha++ }
            if ($symbol -eq 'X' -and $secretPixel.A -ne 255) {
              throw "Secret no opaco en nivel $levelNumber, pixel ($px,$py)"
            }
            if ($symbol -ne 'X' -and $secretPixel.A -ne 0) {
              throw "Secret pinta fuera de X en nivel $levelNumber, pixel ($px,$py)"
            }
          }
        }
      }
      # Los extremos erosionados pueden ocupar muy poco dentro de la primera o
      # última celda física; basta con demostrar que la silueta la atraviesa.
      if ($symbol -eq '=' -and $platformArtPixels -lt 24) {
        throw "Plataforma sin silueta authored suficiente en nivel $levelNumber, celda ($cx,$cy): $platformArtPixels pixeles"
      }
      if ($symbol -eq '=') {
        $lineY = $cy * $tile
        for ($localX = 0; $localX -lt $tile; $localX++) {
          $px = $cx * $tile + $localX
          if ($foreground.GetPixel($px, $lineY).A -gt 16) {
            $platformLinePixels++
          }
          $columnCovered = $false
          for ($probeY = [Math]::Max(0, $lineY - 3);
              $probeY -le [Math]::Min($foreground.Height - 1, $lineY + 9);
              $probeY++) {
            if ($foreground.GetPixel($px, $probeY).A -gt 16) {
              $columnCovered = $true
              break
            }
          }
          if ($columnCovered) { $platformSupportColumns++ }
        }
        if ($platformLinePixels -lt 32 -or $platformSupportColumns -lt 32) {
          throw "Plataforma desplazada o estrecha en nivel $levelNumber, celda ($cx,$cy): linea=$platformLinePixels, columnas=$platformSupportColumns"
        }
      }
      if ($symbol -in @('#','S') -and $solidArtPixels -lt 320) {
        throw "Terreno erosionado en exceso en nivel $levelNumber, celda ($cx,$cy): $solidArtPixels pixeles"
      }
    }
  }

  Assert-ForegroundAnchoring $foreground $levelNumber

  for ($y = 0; $y -lt $foreground.Height; $y += 8) {
    for ($x = 0; $x -lt $foreground.Width; $x += 8) {
      if ($foreground.GetPixel($x, $y).A -gt 0) {
        $foregroundAlpha++
      }
    }
  }
  if ($terrainAlpha -eq 0) {
    throw "Terrain vacio en nivel $levelNumber"
  }
  if ($foregroundAlpha -eq 0) {
    throw "Foreground vacio en nivel $levelNumber"
  }
  if ($levelNumber -le 8 -and $secretAlpha -eq 0) {
    throw "Secret vacio en nivel $levelNumber"
  }
}

$atlasDefinitions = [ordered]@{
  original = 'assets\concepts\level01_texture_atlas\forest_decal_atlas_alpha.png'
  terrain = 'assets\concepts\world1_atlases\world1_terrain_alpha.png'
  roots = 'assets\concepts\world1_atlases\world1_roots_rocks_alpha.png'
  vegetation = 'assets\concepts\world1_atlases\world1_vegetation_alpha.png'
  wood = 'assets\concepts\world1_atlases\world1_climb_wood_alpha.png'
  caves = 'assets\concepts\world1_atlases\world1_caves_crystals_alpha.png'
}

$missingAtlases = @()
foreach ($definition in $atlasDefinitions.GetEnumerator()) {
  if (-not (Test-Path -LiteralPath (Join-Path $root $definition.Value))) {
    $missingAtlases += $definition.Value
  }
}
if ($missingAtlases.Count -gt 0) {
  throw "Faltan atlas RGBA del Mundo 1:`n - $($missingAtlases -join "`n - ")"
}

$packs = @{}
try {
  foreach ($definition in $atlasDefinitions.GetEnumerator()) {
    $packs[$definition.Key] = Import-AtlasPack $definition.Key $definition.Value
  }

  # Cada grupo expresa una funcion visual. Las variantes no se eligen por celda,
  # sino para un tramo/topologia completos.
  $soilLedges = @(
    @{Pack='terrain';Cell=0}, @{Pack='terrain';Cell=1},
    @{Pack='terrain';Cell=2}, @{Pack='terrain';Cell=3},
    @{Pack='original';Cell=0}, @{Pack='original';Cell=1},
    @{Pack='original';Cell=2}
  )
  $wallForms = @(
    @{Pack='terrain';Cell=4}, @{Pack='terrain';Cell=5},
    @{Pack='terrain';Cell=6}, @{Pack='terrain';Cell=7},
    @{Pack='terrain';Cell=8}, @{Pack='terrain';Cell=9},
    @{Pack='original';Cell=3}, @{Pack='caves';Cell=0},
    @{Pack='caves';Cell=1}
  )
  $rootForms = @(
    @{Pack='roots';Cell=0}, @{Pack='roots';Cell=1},
    @{Pack='roots';Cell=2}, @{Pack='roots';Cell=3},
    @{Pack='original';Cell=4}, @{Pack='original';Cell=5},
    @{Pack='original';Cell=10}
  )
  $rockForms = @(
    @{Pack='roots';Cell=4}, @{Pack='roots';Cell=5},
    @{Pack='roots';Cell=6}, @{Pack='roots';Cell=7},
    @{Pack='roots';Cell=8}, @{Pack='roots';Cell=9},
    @{Pack='roots';Cell=10}, @{Pack='roots';Cell=11},
    @{Pack='original';Cell=6}
  )
  # SOLO ROCA, GRIETAS Y RAICES. Las dos piezas del atlas de cuevas traen vegetacion, y
  # al densificar la colocacion aparecian matas de musgo verde a tres celdas de
  # profundidad. El musgo crece donde llega la luz: va en la piel de arriba y en los
  # cantos cortados, nunca enterrado. Debajo de la superficie solo hay estratos, piedra
  # y raiz.
  $deepSoilForms = @(
    @{Pack='roots';Cell=8}, @{Pack='roots';Cell=9},
    @{Pack='roots';Cell=10}, @{Pack='roots';Cell=11}
  )
  $mossForms = @(
    @{Pack='vegetation';Cell=4}, @{Pack='vegetation';Cell=5},
    @{Pack='vegetation';Cell=6}, @{Pack='vegetation';Cell=7},
    @{Pack='original';Cell=7}
  )
  $plantForms = @(
    @{Pack='vegetation';Cell=0}, @{Pack='vegetation';Cell=1},
    @{Pack='vegetation';Cell=2}, @{Pack='vegetation';Cell=3},
    @{Pack='vegetation';Cell=10},
    @{Pack='original';Cell=8}, @{Pack='original';Cell=9}
  )
  $vineForms = @(
    # Las lianas reducidas a 54..80 px perdian su tallo y dejaban solo el bucle
    # inferior: en juego se leia como un disco de tronco flotante. La vegetacion
    # colgante se reserva hasta disponer de una silueta continua a esta escala.
  )
  $woodForms = @(
    @{Pack='wood';Cell=0;Flip=$false}, @{Pack='wood';Cell=0;Flip=$true},
    @{Pack='wood';Cell=1;Flip=$false}, @{Pack='wood';Cell=1;Flip=$true},
    @{Pack='wood';Cell=3;Flip=$false}, @{Pack='wood';Cell=3;Flip=$true}
  )
  $stoneForms = @(
    @{Pack='terrain';Cell=8}, @{Pack='terrain';Cell=9},
    @{Pack='terrain';Cell=10}, @{Pack='terrain';Cell=11},
    @{Pack='caves';Cell=0}, @{Pack='caves';Cell=3}
  )
  $secretForms = @(
    @{Pack='caves';Cell=4}, @{Pack='caves';Cell=5},
    @{Pack='caves';Cell=6}, @{Pack='caves';Cell=7}
  )
  $crystalForms = @(
    @{Pack='caves';Cell=8}, @{Pack='caves';Cell=9},
    @{Pack='caves';Cell=10}, @{Pack='caves';Cell=11}
  )

  foreach ($levelNumber in ($Levels | Sort-Object -Unique)) {
    $levelName = 'level_{0:00}' -f $levelNumber
    $configPath = Join-Path $root ("resources\levels\{0}.tres" -f $levelName)
    $map = Get-MapFromResource $configPath
    $script:Rows = $map.Rows
    $script:MapWidth = $map.Width
    $script:MapHeight = $map.Height
    $script:WorldWidth = $script:MapWidth * $tile
    $script:WorldHeight = $script:MapHeight * $tile
    $levelSeed = 1700 + $levelNumber * 101

    $soilRegion = New-SymbolRegion @('#')
    $stoneRegion = New-SymbolRegion @('S')
    $woodRegion = New-SymbolRegion @('=')
    $secretRegion = if ($levelNumber -le 8) {
      New-SymbolRegion @('X')
    } else {
      $null
    }

    try {
      $terrain = New-Canvas $script:WorldWidth $script:WorldHeight
      $foreground = New-Canvas $script:WorldWidth $script:WorldHeight
      $secret = if ($levelNumber -le 8) {
        New-Canvas $script:WorldWidth $script:WorldHeight
      } else {
        $null
      }

      try {
        Draw-FoundationTexture $terrain $soilRegion 'soil' ($levelSeed + 1)
        Draw-FoundationTexture $terrain $stoneRegion 'stone' ($levelSeed + 2)
        $soilRuns = @(Get-TopRuns '#')
        $stoneRuns = @(Get-TopRuns 'S')
        $woodRuns = @(Get-TopRuns '=')
        Paint-OrganicTopEdge $terrain $soilRuns 'soil' ($levelSeed + 11)
        Paint-OrganicTopEdge $terrain $stoneRuns 'stone' ($levelSeed + 13)

        # Las bandas verticales son continuas y procedurales. Los macrotiles que se
        # superponen mas abajo pueden aportar hitos, pero ya no son responsables de
        # tapar por si solos una pared de varias celdas.
        $soilLeftWalls = @(Get-VerticalRuns '#' 'left')
        $soilRightWalls = @(Get-VerticalRuns '#' 'right')
        $stoneLeftWalls = @(Get-VerticalRuns 'S' 'left')
        $stoneRightWalls = @(Get-VerticalRuns 'S' 'right')
        Paint-OrganicVerticalEdge $terrain $soilLeftWalls '#' 'left' ($levelSeed + 16)
        Paint-OrganicVerticalEdge $terrain $soilRightWalls '#' 'right' ($levelSeed + 17)
        Paint-OrganicVerticalEdge $terrain $stoneLeftWalls 'S' 'left' ($levelSeed + 18)
        Paint-OrganicVerticalEdge $terrain $stoneRightWalls 'S' 'right' ($levelSeed + 19)

        $usedPositions = @{}
        # Las plataformas tienen su propio historial: en el mapa vertical 5 hay
        # once en una sola pantalla y no deben quedarse sin arte porque una
        # cornisa de suelo haya usado antes la misma fuente.
        $platformPositions = @{}

        # Cornisas de tierra solapadas. La banda procedural ya garantiza el fleco
        # completo; estas macroformas se pisan un 25..40 % para que sus extremos
        # transparentes nunca produzcan cortes rectangulares visibles.
        foreach ($run in $soilRuns) {
          if ($run.Length -lt 64) { continue }
          $cursor = $run.X0 - 12
          $end = $run.X1 + 18
          while ($cursor -lt $end) {
            $width = 140 + [int](70 *
              (Get-StableHash01 $cursor $run.Y ($levelSeed + 21)))
            if ($run.Length -lt 128) {
              $width = [Math]::Min($width, $run.Length + 56)
            }
            $x = $cursor - 22
            $anchorX = $x + [int]($width / 2)
            $asset = Select-DistantAsset $soilLedges $anchorX $run.Y `
              ($levelSeed + 22) $usedPositions
            if ($null -ne $asset) {
              $height = Get-ScaledCellHeight $packs[$asset.Pack] $asset.Cell $width
              Draw-SelectedAsset $terrain $asset $packs $x `
                ($run.Y - [Math]::Min(10, [int]($height / 8))) `
                $width $soilRegion ((Get-StableHash01 $x $run.Y ($levelSeed + 23)) -gt 0.5)
            }
            $cursor += [Math]::Max(
              116, [int]($width * (0.84 + 0.08 *
                (Get-StableHash01 $cursor ($run.Y + 3) ($levelSeed + 24)))))
          }

          # Paneles profundos casi opacos alternan tierra agrietada, roca con
          # raices y cavidades. Se hornean antes que los detalles sueltos para que
          # estos ultimos rompan sus contornos y el panel nunca parezca una baldosa.
          # 160 y no 384: con el umbral alto, cualquier tramo de menos de doce celdas se
          # quedaba entero sin panel y su subsuelo era tierra lisa.
          if ($run.Length -ge 160) {
            $panelX = $run.X0 + 138 +
              [int](91 * (Get-StableHash01 $run.X0 $run.Y ($levelSeed + 28)))
            while ($panelX -lt $run.X1 - 72) {
              if (Test-DeepMaterial $panelX $run.CellY '#' 3) {
                $panelWidth = 132 + [int](58 *
                  (Get-StableHash01 $panelX $run.Y ($levelSeed + 29)))
                $panelY = $run.Y + 49 + [int](32 *
                  (Get-StableHash01 $run.Y $panelX ($levelSeed + 30)))
                $panelAsset = Select-DistantAsset $deepSoilForms $panelX $panelY `
                  ($levelSeed + 31) $usedPositions $false $true
                if ($null -ne $panelAsset) {
                  Draw-SelectedAsset $terrain $panelAsset $packs `
                    ($panelX - [int]($panelWidth / 2)) $panelY $panelWidth `
                    $soilRegion ((Get-StableHash01 $panelX $panelY ($levelSeed + 32)) -gt 0.5)
                }
              }
              # Un panel cada 6-9 celdas en lugar de cada 14-19. Es LA pieza que da
              # cuerpo al subsuelo, y con el paso largo la pantalla alternaba tramos con
              # roca y raices con tramos de tierra lisa. Reportado mirando el juego.
              $panelX += 200 + [int](96 *
                (Get-StableHash01 $panelX ($run.Y + 4) ($levelSeed + 33)))
            }
          }

          # Redes de raices incrustadas, mas profundas que la silueta jugable.
          if ($run.Length -ge 128) {
            $rootX = $run.X0 + 44 +
              [int](80 * (Get-StableHash01 $run.X0 $run.Y ($levelSeed + 31)))
            while ($rootX -lt $run.X1 - 64) {
              $width = 108 + [int](58 * (Get-StableHash01 $rootX $run.Y ($levelSeed + 32)))
              $asset = Select-DistantAsset $rootForms $rootX ($run.Y + 34) `
                ($levelSeed + 33) $usedPositions $false $true
              if ($null -ne $asset) {
                Draw-SelectedAsset $terrain $asset $packs `
                  ($rootX - [int]($width / 2)) ($run.Y + 13) $width `
                  $soilRegion ((Get-StableHash01 $rootX $run.Y ($levelSeed + 34)) -gt 0.5)
              }
              # Paso corto: una raiz cada 6-9 celdas en lugar de cada 13-19. Debajo del
              # suelo que se pisa no puede haber tramos pelados, y con el paso largo la
              # pantalla alternaba zonas con piedras y raices con zonas de tierra lisa.
              # Esa diferencia se nota muchisimo mas que ver una pieza repetida lejos.
              $rootX += 190 + [int](96 *
                (Get-StableHash01 $rootX $run.Y ($levelSeed + 35)))
            }

            # Rocas medianas en los estratos profundos, desfasadas respecto a las
            # raices para que el interior no tenga grandes vacios monocromos.
            $rockX = $run.X0 + 113 +
              [int](97 * (Get-StableHash01 $run.X0 $run.Y ($levelSeed + 36)))
            while ($rockX -lt $run.X1 - 38) {
              if (Test-DeepMaterial $rockX $run.CellY '#' 3) {
                $rockY = $run.Y + 63 + [int](48 *
                  (Get-StableHash01 $rockX $run.Y ($levelSeed + 37)))
                $rockWidth = 54 + [int](36 *
                  (Get-StableHash01 $rockX $rockY ($levelSeed + 38)))
                $rockAsset = Select-DistantAsset $rockForms $rockX $rockY `
                  ($levelSeed + 39) $usedPositions $false $true
                if ($null -ne $rockAsset) {
                  Draw-SelectedAsset $terrain $rockAsset $packs `
                    ($rockX - [int]($rockWidth / 2)) $rockY $rockWidth `
                    $soilRegion ((Get-StableHash01 $rockY $rockX ($levelSeed + 40)) -gt 0.5)
                }
              }
              $rockX += 170 + [int](104 *
                (Get-StableHash01 $rockX ($run.Y + 9) ($levelSeed + 41)))
            }
          }

          # Flecos de atlas mas pequenos sobre la banda continua. Se solapan cuando
          # hay una variante legal y se omiten si repetirla violaria los 768 px.
          if ($run.Length -ge 96) {
            $mossX = $run.X0 - 16
            while ($mossX -lt $run.X1 + 8) {
              $width = 108 + [int](44 *
                (Get-StableHash01 $mossX $run.Y ($levelSeed + 42)))
              $anchorX = $mossX + [int]($width / 2)
              $asset = Select-DistantAsset $mossForms $anchorX $run.Y `
                ($levelSeed + 43) $usedPositions $false $true
              if ($null -ne $asset) {
                Draw-SelectedAsset $terrain $asset $packs $mossX `
                  ($run.Y - 3) $width $soilRegion `
                  ((Get-StableHash01 $mossX $run.Y ($levelSeed + 44)) -gt 0.55)
              }
              $mossX += [Math]::Max(
                112, [int]($width * (1.02 + 0.12 *
                  (Get-StableHash01 $mossX ($run.Y + 5) ($levelSeed + 45)))))
            }
          }

          # Cristales ambientales solo dentro de masas de dos celdas de profundidad.
          $crystalX = $run.X0 + 150 +
            [int](180 * (Get-StableHash01 $run.X0 $run.Y ($levelSeed + 44)))
          if ($crystalX -lt $run.X1 - 50 -and
              (Test-DeepMaterial $crystalX $run.CellY '#' 2) -and
              -not (Test-NearGameplayMarker $crystalX $run.Y 4 4)) {
            $asset = Select-DistantAsset $crystalForms $crystalX ($run.Y + 54) `
              ($levelSeed + 46) $usedPositions
            if ($null -ne $asset) {
              Draw-SelectedAsset $terrain $asset $packs ($crystalX - 38) `
                ($run.Y + 37) 76 $soilRegion $false
            }
          }
        }

        # Roca: formaciones mayores sobre las superficies y paneles verticales en
        # columnas. Se mantiene la paleta mineral incluso en los mapas sin cuevas.
        foreach ($run in $stoneRuns) {
          # Una columna de una celda ya tiene textura mineral continua. Escalar
          # aqui una formacion de 96 px dejaba un falso islote sobre su extremo.
          if ($run.Length -lt 64) { continue }
          $center = $run.X0 + [int]($run.Length / 2)
          $width = [Math]::Min(224, [Math]::Max(96, $run.Length + 48))
          $asset = Select-DistantAsset $rockForms $center $run.Y `
            ($levelSeed + 51) $usedPositions
          if ($null -ne $asset) {
            Draw-SelectedAsset $terrain $asset $packs `
              ($center - [int]($width / 2)) ($run.Y + 5) $width `
              $stoneRegion ((Get-StableHash01 $center $run.Y ($levelSeed + 52)) -gt 0.5)
          }
          if ((Test-DeepMaterial $center $run.CellY 'S' 2)) {
            $crystal = Select-DistantAsset $crystalForms $center ($run.Y + 45) `
              ($levelSeed + 53) $usedPositions
            if ($null -ne $crystal) {
              Draw-SelectedAsset $terrain $crystal $packs ($center - 35) `
                ($run.Y + 34) 70 $stoneRegion $false
            }
          }
        }

        foreach ($materialInfo in @(
            @{Symbol='#';Region=$soilRegion;Left=$soilLeftWalls;Right=$soilRightWalls},
            @{Symbol='S';Region=$stoneRegion;Left=$stoneLeftWalls;Right=$stoneRightWalls})) {
          foreach ($side in @('left','right')) {
            $walls = if ($side -eq 'left') { $materialInfo.Left } else { $materialInfo.Right }
            foreach ($wall in $walls) {
              if ($wall.Length -lt 96) { continue }
              $midY = $wall.Y0 + [int]($wall.Length / 2)

              # Una columna S de 32 px ya recibe textura continua desde ambos
              # bordes procedurales. Superponer paneles grandes a izquierda y
              # derecha la convertia en una pila de parches inconexos.
              if ($materialInfo.Symbol -eq 'S') {
                $cellY = [int][Math]::Floor($midY / [double]$tile)
                $solidCellX = if ($side -eq 'left') {
                  [int][Math]::Floor($wall.X / [double]$tile)
                } else {
                  [int][Math]::Floor(($wall.X - 1) / [double]$tile)
                }
                $inwardCellX = if ($side -eq 'left') {
                  $solidCellX + 1
                } else {
                  $solidCellX - 1
                }
                if ((Get-SymbolAt $inwardCellX $cellY) -ne 'S') {
                  continue
                }
              }

              $candidates = if ($materialInfo.Symbol -eq 'S') {
                $stoneForms
              } else {
                $wallForms
              }
              $anchors = if ($wall.Length -ge 240) {
                @(
                  ($wall.Y0 + [int]($wall.Length * 0.31)),
                  ($wall.Y0 + [int]($wall.Length * 0.72))
                )
              } else {
                @($midY)
              }
              foreach ($cursorY in $anchors) {
                $asset = Select-DistantAsset $candidates $wall.X $cursorY `
                  ($levelSeed + 61 + [int]($side -eq 'right')) $usedPositions
                if ($null -ne $asset) {
                  $width = if ($materialInfo.Symbol -eq 'S') {
                    104 + [int](18 * (Get-StableHash01 $wall.X $cursorY ($levelSeed + 62)))
                  } else {
                    118 + [int](27 * (Get-StableHash01 $wall.X $cursorY ($levelSeed + 63)))
                  }
                  $height = Get-ScaledCellHeight $packs[$asset.Pack] $asset.Cell $width
                  $x = if ($side -eq 'left') {
                    $wall.X - [int]($width * 0.27)
                  } else {
                    $wall.X - [int]($width * 0.73)
                  }
                  Draw-SelectedAsset $terrain $asset $packs $x `
                    ($cursorY - [int]($height * 0.50)) $width $materialInfo.Region `
                    ($side -eq 'right')
                }
              }
            }
          }
        }

        # Techos rocosos: una pieza por tramo, siempre recortada dentro del solido.
        foreach ($symbol in @('#','S')) {
          $region = if ($symbol -eq '#') { $soilRegion } else { $stoneRegion }
          foreach ($run in @(Get-BottomRuns $symbol)) {
            if ($run.Length -lt 96) { continue }
            $center = $run.X0 + [int]($run.Length / 2)
            $asset = Select-DistantAsset $stoneForms $center $run.Y `
              ($levelSeed + 71) $usedPositions
            if ($null -eq $asset) { continue }
            $width = [Math]::Min(220, $run.Length)
            $height = Get-ScaledCellHeight $packs[$asset.Pack] $asset.Cell $width
            Draw-SelectedAsset $terrain $asset $packs `
              ($center - [int]($width / 2)) ($run.Y - $height + 4) `
              $width $region ((Get-StableHash01 $center $run.Y ($levelSeed + 72)) -gt 0.5)
          }
        }

        # Algunos macrotiles pueden tapar localmente el fleco inicial. Se detecta
        # por color y se repara solo el tramo afectado; ademas se dibuja una
        # silueta fina fuera de la colision para romper la horizontal perfecta.
        # Antes de rematar: que no quede subsuelo pelado en ninguna columna del mapa.
        # La piel de arriba se fotografia y se devuelve, para que el teselado no pueda
        # comerse el musgo del canto ni asomar piedra sobre la linea que se pisa.
        $topSkin = Save-TopSkin $terrain 28
        Ensure-DeepSoilCoverage $terrain $packs $deepSoilForms $soilRegion `
          $usedPositions ($levelSeed + 67)
        Restore-TopSkin $terrain $topSkin 28

        Ensure-OrganicTopCoverage $terrain $foreground $soilRuns 'soil' `
          ($levelSeed + 73)
        Ensure-OrganicTopCoverage $terrain $foreground $stoneRuns 'stone' `
          ($levelSeed + 75)

        # NO se anade aqui un fleco de vegetacion procedural. Se intento dos veces y las
        # dos empeoraron el borde: con perfil de campana por mata salio un peine de
        # triangulos identicos —cambiar una recta por una sierra regular no integra
        # nada—, y con briznas sueltas salieron postes verdes despegados del terreno. A
        # 32 px por celda una brizna de 1 px no se lee como hierba, se lee como un palo.
        #
        # El borde que ya hay —musgo, raices y enredaderas colgando de los macrotiles—
        # rompe la horizontal y deja ver el fondo por los huecos. Lo que falta para
        # cerrar del todo la integracion con el fondo es arte AUTORADO (frondas y hojas
        # grandes con silueta propia), no mas procedimiento sobre lo mismo.

        # Ultimo paso sobre terrain: se talla el propio alpha despues de colocar
        # todas las macroformas. Asi ningun atlas posterior puede volver a cerrar
        # el borde con una esquina de 90 grados.
        Carve-OrganicTerrainSilhouette $terrain `
          $soilLeftWalls $soilRightWalls @(Get-BottomRuns '#') '#' `
          ($levelSeed + 77)
        Carve-OrganicTerrainSilhouette $terrain `
          $stoneLeftWalls $stoneRightWalls @(Get-BottomRuns 'S') 'S' `
          ($levelSeed + 79)

        # Y los estratos, al final: tinen todo lo que ya hay debajo del remate.
        Paint-SedimentStrata $terrain 22 1.0

        # Cada tramo de = recibe una de once plataformas completas de tronco,
        # raiz o cornisa vegetal. No se pinta una losa rectangular en terrain: la
        # colision sigue en el TileMap oculto y la silueta RGBA vive en foreground.
        # Las entidades (z=5) siguen por delante.
        foreach ($run in $woodRuns) {
          $center = $run.X0 + [int]($run.Length / 2)
          $asset = Select-DistantAsset $woodForms $center $run.Y `
            ($levelSeed + 81) $platformPositions $true
          if ($null -ne $asset) {
            $width = [Math]::Min(288, [Math]::Max(112, $run.Length + 64))
            $height = Get-ScaledCellHeight $packs[$asset.Pack] $asset.Cell $width
            $drawX = $center - [int]($width / 2)
            # El tronco debe tapar los 32 px de la losa física. Si se sube un
            # porcentaje de su altura queda visible una banda rectangular debajo.
            $supportOffset = Get-ScaledSupportOffset `
              $packs[$asset.Pack] $asset.Cell $width
            $drawY = $run.Y - $supportOffset

            # Veta de apoyo de 1..2 px: une visualmente las irregularidades del
            # tronco justo sobre la linea fisica sin reconstruir una losa.
            $supportDark = New-Color 47 29 22
            $supportMid = New-Color 91 51 27
            for ($supportX = $run.X0; $supportX -lt $run.X1; $supportX++) {
              $supportHash = Get-StableHash01 $supportX $run.Y ($levelSeed + 82)
              Set-Px $foreground $supportX $run.Y `
                $(if ($supportHash -gt 0.74) { $supportMid } else { $supportDark })
              if ($supportHash -gt 0.38) {
                Set-Px $foreground $supportX ($run.Y + 1) $supportDark
              }
            }
            Draw-SelectedAsset $foreground $asset $packs `
              $drawX $drawY $width $null $false

            # LABIO DE MUSGO SOBRE EL TRONCO.
            #
            # Es lo que faltaba para que la plataforma pertenezca al mismo mundo. Las
            # cornisas de terreno rematan en musgo y estas no: acababan en el canto
            # liso del tronco, con la silueta recta, y se leian como una pieza traida
            # de otro juego aunque el dibujo del tronco fuese correcto.
            #
            # Se usan LOS MISMOS TRES TONOS que `Paint-OrganicTopEdge` da a la tierra,
            # no unos parecidos: dos verdes distintos a dos metros de distancia es
            # exactamente el tipo de discontinuidad que estamos quitando.
            #
            # Va DESPUES del tronco para quedar por encima, y por encima de la linea
            # de colision para no invadir la banda que la sonda comprueba.
            $mossDark = New-Color 32 75 34
            $mossMid = New-Color 70 119 42
            $mossLight = New-Color 132 154 57
            for ($mossX = $run.X0; $mossX -lt $run.X1; $mossX++) {
              # Grosor irregular: un labio de altura constante seria otra recta.
              $lip = 2 + [int](2 * (Get-StableHash01 $mossX $run.Y ($levelSeed + 84)))
              for ($k = 0; $k -lt $lip; $k++) {
                $mossY = $run.Y - 1 - $k
                if ($mossY -lt 0) { break }
                $tone = if ($k -eq $lip - 1) {
                  $mossLight
                } elseif ($k -eq 0) {
                  $mossDark
                } else {
                  $mossMid
                }
                Set-Px $foreground $mossX $mossY $tone
              }
            }
          }
        }

        # Remates de todos los caminos y plataformas expuestos al aire. El terreno
        # permanece transparente en el foso; unicamente sobresalen formas delgadas
        # y reconocibles como raices/piedras, nunca una masa marron.
        # Desactivado: la talla topology-driven ya resuelve esos extremos; estas
        # piezas extra se leian como apoyos flotantes y falsas plataformas.
        if ($false) {
        foreach ($surfaceInfo in @(
            @{Runs=$soilRuns;Symbol='#';Material='soil';Forms=$rootForms},
            @{Runs=$stoneRuns;Symbol='S';Material='stone';Forms=$rockForms},
            @{Runs=$woodRuns;Symbol='=';Material='wood';Forms=$woodForms})) {
          foreach ($run in $surfaceInfo.Runs) {
            foreach ($side in @('left','right')) {
              $neighborCellX = if ($side -eq 'left') {
                [int]($run.X0 / $tile) - 1
              } else {
                [int]($run.X1 / $tile)
              }
              if (Test-SolidSymbol (Get-SymbolAt $neighborCellX $run.CellY)) {
                continue
              }
              $edgeX = if ($side -eq 'left') { $run.X0 } else { $run.X1 }
              # El tronco completo ya contiene su propio extremo erosionado.
              if ($surfaceInfo.Material -eq 'wood') { continue }
              if ($surfaceInfo.Material -eq 'soil') {
                Draw-ProceduralEndCap $foreground $edgeX $run.Y $side `
                  $surfaceInfo.Material ($levelSeed + 84 + $neighborCellX)
              }

              # Una macroforma pequeña añade hojas o piedras. Se apoya en un 78 %
              # dentro del solido para no flotar; solo su borde irregular sobresale.
              $capAsset = Select-DistantAsset $surfaceInfo.Forms $edgeX `
                ($run.Y + 24) ($levelSeed + 85 + [int]($side -eq 'right')) `
                $usedPositions
              if ($null -eq $capAsset) { continue }
              $capWidth = if ($surfaceInfo.Material -eq 'stone') {
                58 + [int](25 * (Get-StableHash01 $edgeX $run.Y ($levelSeed + 86)))
              } else {
                58 + [int](28 * (Get-StableHash01 $edgeX $run.Y ($levelSeed + 88)))
              }
              $capX = if ($side -eq 'left') {
                $edgeX - [int]($capWidth * 0.22)
              } else {
                $edgeX - [int]($capWidth * 0.78)
              }
              Draw-SelectedAsset $foreground $capAsset $packs $capX `
                ($run.Y + 3) $capWidth $null ($side -eq 'left')
            }
          }
        }

        # En paredes largas un remate solo en la esquina superior no basta: el
        # perfil vuelve a leerse como una linea vertical. Estas raices finas
        # emergen a distintas alturas en foreground, sin colision y sin rellenar
        # el aire del foso.
        foreach ($sideInfo in @(
            @{Side='left';Walls=$soilLeftWalls},
            @{Side='right';Walls=$soilRightWalls})) {
          foreach ($wall in $sideInfo.Walls) {
            if ($wall.Length -lt 64) { continue }
            $anchorY = $wall.Y0 + [int]($wall.Length * 0.43)
            Draw-ProceduralEndCap $foreground $wall.X $anchorY `
              $sideInfo.Side 'soil' ($levelSeed + 89 + $anchorY)
            if ($wall.Length -ge 192) {
              $secondY = $wall.Y0 + [int]($wall.Length * 0.72)
              Draw-ProceduralEndCap $foreground $wall.X $secondY `
                $sideInfo.Side 'soil' ($levelSeed + 90 + $secondY)
            }
          }
        }
        }

        # Los X viven solo en la capa descartable de secreto.
        if ($levelNumber -le 8) {
          Draw-FoundationTexture $secret $secretRegion 'soil' ($levelSeed + 91)
          $secretCells = New-Object System.Collections.ArrayList
          for ($cy = 0; $cy -lt $script:MapHeight; $cy++) {
            for ($cx = 0; $cx -lt $script:MapWidth; $cx++) {
              if ((Get-SymbolAt $cx $cy) -eq 'X') {
                [void]$secretCells.Add([System.Drawing.Point]::new(
                  $cx * $tile, $cy * $tile))
              }
            }
          }
          if ($secretCells.Count -eq 0) {
            throw "El nivel $levelNumber debe producir secret, pero no contiene X"
          }
          $minX = ($secretCells | ForEach-Object X | Measure-Object -Minimum).Minimum
          $maxX = ($secretCells | ForEach-Object X | Measure-Object -Maximum).Maximum + $tile
          $minY = ($secretCells | ForEach-Object Y | Measure-Object -Minimum).Minimum
          $maxY = ($secretCells | ForEach-Object Y | Measure-Object -Maximum).Maximum + $tile
          $centerX = [int](($minX + $maxX) / 2)
          $centerY = [int](($minY + $maxY) / 2)
          $secretAsset = Select-DistantAsset $secretForms $centerX $centerY `
            ($levelSeed + 92) $usedPositions
          $secretWidth = [Math]::Max(112, $maxX - $minX + 64)
          $secretHeight = Get-ScaledCellHeight `
            $packs[$secretAsset.Pack] $secretAsset.Cell $secretWidth
          Draw-SelectedAsset $secret $secretAsset $packs `
            ($centerX - [int]($secretWidth / 2)) `
            ($centerY - [int]($secretHeight / 2)) `
            $secretWidth $secretRegion $false
          $rootAsset = Select-DistantAsset $rootForms ($centerX + 23) ($centerY + 17) `
            ($levelSeed + 93) $usedPositions
          if ($null -ne $rootAsset) {
            Draw-SelectedAsset $secret $rootAsset $packs `
              ($centerX - 58) ($centerY - 40) 116 $secretRegion $true
          }
        }

        # Vegetacion frontal discreta, lejos de marcadores jugables. Al ir en una
        # capa separada puede emerger en el aire sin contaminar terrain.
        foreach ($surfaceGroup in @(
            @{Runs=$soilRuns;Symbol='#'},
            @{Runs=$stoneRuns;Symbol='S'})) {
          foreach ($run in $surfaceGroup.Runs) {
            if ($run.Length -lt 96) { continue }
            $cursor = $run.X0 + 52 +
              [int](80 * (Get-StableHash01 $run.X0 $run.Y ($levelSeed + 101)))
            $placedOnRun = 0
            while ($cursor -lt $run.X1 - 36) {
              if (-not (Test-NearGameplayMarker $cursor $run.Y 2 3)) {
                $asset = Select-DistantAsset $plantForms $cursor $run.Y `
                  ($levelSeed + 102) $usedPositions
                if ($null -ne $asset) {
                  $width = 68 + [int](42 * (Get-StableHash01 $cursor $run.Y ($levelSeed + 103)))
                  $height = Get-ScaledCellHeight $packs[$asset.Pack] $asset.Cell $width
                  Draw-SelectedAsset $foreground $asset $packs `
                    ($cursor - [int]($width / 2)) ($run.Y - $height + 5) `
                    $width $null ((Get-StableHash01 $cursor $run.Y ($levelSeed + 104)) -gt 0.5)
                  $placedOnRun++
                }
              }
              $cursor += 250 + [int](150 * (Get-StableHash01 $cursor $run.Y ($levelSeed + 105)))
            }

            # Garantiza una pequena mata incluso en mapas con muchos marcadores,
            # sin colocarla encima de P/G: se escoge el extremo mas despejado.
            if ($placedOnRun -eq 0 -and $run.Length -ge 160) {
              foreach ($fallbackX in @(
                  ($run.X0 + 40), ($run.X1 - 40))) {
                if (Test-NearGameplayMarker $fallbackX $run.Y 1 2) { continue }
                $asset = Select-DistantAsset $plantForms $fallbackX $run.Y `
                  ($levelSeed + 106) $usedPositions
                if ($null -eq $asset) { continue }
                $width = 62
                $height = Get-ScaledCellHeight $packs[$asset.Pack] $asset.Cell $width
                Draw-SelectedAsset $foreground $asset $packs `
                  ($fallbackX - [int]($width / 2)) ($run.Y - $height + 4) `
                  $width $null $false
                break
              }
            }
          }
        }

        # Lianas solo bajo techos con una celda de aire real y sin entidades cerca.
        foreach ($symbol in @('#','S')) {
          foreach ($run in @(Get-BottomRuns $symbol)) {
            if ($run.Length -lt 96) { continue }
            $x = $run.X0 + [int]($run.Length * 0.37)
            if (Test-NearGameplayMarker $x ($run.Y + 32) 2 3) { continue }
            $asset = Select-DistantAsset $vineForms $x $run.Y `
              ($levelSeed + 111) $usedPositions
            if ($null -eq $asset) { continue }
            $width = 54 + [int](26 * (Get-StableHash01 $x $run.Y ($levelSeed + 112)))
            Draw-SelectedAsset $foreground $asset $packs `
              ($x - [int]($width / 2)) ($run.Y - 5) $width $null `
              ((Get-StableHash01 $x $run.Y ($levelSeed + 113)) -gt 0.5)
          }
        }

        Assert-VisualLayers $terrain $foreground $secret $levelNumber

        $terrainPath = Join-Path $root (
          "assets\generated\{0}_terrain.png" -f $levelName)
        $foregroundPath = Join-Path $root (
          "assets\generated\{0}_foreground.png" -f $levelName)
        Save-Art $terrain $terrainPath
        Save-Art $foreground $foregroundPath
        if ($levelNumber -le 8) {
          $secretPath = Join-Path $root (
            "assets\generated\{0}_secret.png" -f $levelName)
          Save-Art $secret $secretPath
        }
        "{0}: {1}x{2}px ({3}x{4} celdas), validacion RGBA correcta" -f `
          $levelName, $script:WorldWidth, $script:WorldHeight,
          $script:MapWidth, $script:MapHeight
      } finally {
        if ($null -ne $terrain) { $terrain.Dispose() }
        if ($null -ne $foreground) { $foreground.Dispose() }
        if ($null -ne $secret) { $secret.Dispose() }
      }
    } finally {
      $soilRegion.Dispose()
      $stoneRegion.Dispose()
      $woodRegion.Dispose()
      if ($null -ne $secretRegion) { $secretRegion.Dispose() }
    }
  }
} finally {
  foreach ($pack in $packs.Values) {
    Close-AtlasPack $pack
  }
}

"Mundo 1 horneado con semillas estables y separacion minima de macrotiles: {0}px" -f `
  $minimumRepeatDistance
