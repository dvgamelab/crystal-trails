param(
  # `powershell.exe -File` entrega "1,4,7" como un unico string, mientras que
  # una llamada desde PowerShell entrega tres enteros. Se aceptan ambos formatos.
  [object[]] $Levels = (1..10)
)

# Hornea ilustraciones continuas y deterministas para los diez mapas del hielo.
#
# La geometria ASCII sigue siendo la unica autoridad de gameplay. Este script
# produce exclusivamente dos planos visuales de tamano mapa * 32:
#   - assets/generated/ice_XX_terrain.png: # y S, siempre opacos en su huella.
#   - assets/generated/ice_XX_foreground.png: nieve, carambanos, flora y las
#     plataformas =.
#
# El reparto de trabajo es deliberado:
#   - tools/ice_raster.cs sintetiza el MATERIAL. Cada pixel de hielo o roca tiene
#     bloques, vetas, facetas, grano y gemas calculados en coordenadas globales,
#     asi que no hay relleno plano en ninguna parte y el patron nunca reinicia
#     cada 32 px.
#   - este script coloca las MACROFORMAS de las seis hojas 4x3 y decide la
#     composicion por tramos. Una macroforma nunca se estampa por celda.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File tools\gen_world2_art.ps1
#   pwsh -File tools/gen_world2_art.ps1 -Levels 1,4,7,10

. "$PSScriptRoot\pixelart.ps1"

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tile = 32
$minimumRepeatDistance = 768
$minimumRepeatDistanceSquared = [int64]$minimumRepeatDistance * $minimumRepeatDistance

if (-not ('IceRaster' -as [type])) {
  Add-Type -Path (Join-Path $PSScriptRoot 'ice_raster.cs')
}

$script:Rows = @()
$script:MapWidth = 0
$script:MapHeight = 0
$script:WorldWidth = 0
$script:WorldHeight = 0

$normalizedLevels = New-Object System.Collections.ArrayList
foreach ($value in $Levels) {
  foreach ($part in @(([string]$value) -split ',')) {
    $number = 0
    if (-not [int]::TryParse($part.Trim(), [ref]$number) -or
        $number -lt 1 -or $number -gt 10) {
      throw "Nivel invalido '$part': se esperaba un numero entre 1 y 10"
    }
    [void]$normalizedLevels.Add($number)
  }
}
$Levels = @($normalizedLevels.ToArray())

# Paleta de produccion. El ORDEN IMPORTA: los indices 0..11 forman una rampa
# monotona de oscuro a claro que el nucleo raster recorre sumando y restando
# pasos de tono. Cambiar el orden cambia el material.
$script:PaletteOrder = @(
  'Ink', 'Void', 'Navy', 'Deep', 'Shadow', 'IceDark', 'IceMid', 'IceLight',
  'Cyan', 'Pale', 'SnowShade', 'Snow', 'RockDark', 'Rock', 'RockMid',
  'VioletDark', 'Violet', 'VioletLight'
)

$script:Palette = @{
  Ink         = New-Color 8 20 44
  Void        = New-Color 13 29 59
  Navy        = New-Color 16 42 80
  Deep        = New-Color 23 66 115
  Shadow      = New-Color 32 89 139
  IceDark     = New-Color 52 127 175
  IceMid      = New-Color 75 159 200
  IceLight    = New-Color 117 205 228
  Cyan        = New-Color 147 229 242
  Pale        = New-Color 200 243 248
  SnowShade   = New-Color 216 242 245
  Snow        = New-Color 244 254 255
  RockDark    = New-Color 36 38 62
  Rock        = New-Color 54 58 87
  RockMid     = New-Color 80 89 121
  VioletDark  = New-Color 60 40 103
  Violet      = New-Color 102 71 164
  VioletLight = New-Color 193 167 244
}

function Get-PaletteArgb {
  $values = New-Object 'int[]' $script:PaletteOrder.Count
  for ($index = 0; $index -lt $script:PaletteOrder.Count; $index++) {
    $values[$index] = $script:Palette[$script:PaletteOrder[$index]].ToArgb()
  }
  return ,$values
}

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
  $match = [regex]::Match(
    $raw, 'map\s*=\s*"(?<map>(?:[^"\\]|\\.)*)"',
    [System.Text.RegularExpressions.RegexOptions]::Singleline)
  if (-not $match.Success) {
    throw "No se encontro map en $path"
  }
  $tileMatch = [regex]::Match($raw, '(?m)^tile_size = (?<size>\d+)$')
  if (-not $tileMatch.Success -or [int]$tileMatch.Groups['size'].Value -ne $tile) {
    throw "El generador del Mundo 2 requiere tile_size = 32 en $path"
  }

  $text = $match.Groups['map'].Value
  $text = $text -replace '\\n', "`n"
  $text = $text -replace '\\"', '"'
  $rows = New-Object System.Collections.ArrayList
  foreach ($line in @($text -split "`r?`n")) {
    $trimmed = $line -replace '[ \t\r]+$', ''
    # LevelConfig.map.split("\n", false) descarta las lineas realmente vacias.
    if ($trimmed.Length -eq 0) { continue }
    [void]$rows.Add($trimmed)
  }
  if ($rows.Count -lt 1) { throw "El mapa esta vacio en $path" }
  $width = [int](($rows | ForEach-Object Length | Measure-Object -Maximum).Maximum)
  if ($width -lt 1) { throw "El mapa no tiene columnas en $path" }
  $padded = @($rows | ForEach-Object { $_.PadRight($width, '.') })
  return @{ Rows=$padded; Width=$width; Height=$padded.Count }
}

function Get-SymbolAt([int]$cx, [int]$cy) {
  if ($cx -lt 0 -or $cy -lt 0 -or
      $cx -ge $script:MapWidth -or $cy -ge $script:MapHeight) {
    return '.'
  }
  return [string]$script:Rows[$cy][$cx]
}

function Test-TerrainSymbol([string]$symbol) {
  return $symbol -in @('#', 'S')
}

function Test-VisualSolid([string]$symbol) {
  return $symbol -in @('#', 'S', '=')
}

# Traduce el mapa ASCII a los codigos que entiende el nucleo raster.
function Get-SymbolGrid {
  $grid = New-Object 'byte[]' ($script:MapWidth * $script:MapHeight)
  for ($cy = 0; $cy -lt $script:MapHeight; $cy++) {
    for ($cx = 0; $cx -lt $script:MapWidth; $cx++) {
      $symbol = Get-SymbolAt $cx $cy
      $code = switch ($symbol) {
        '#' { 1 }
        'S' { 2 }
        '=' { 3 }
        '.' { 0 }
        default { 4 }
      }
      $grid[$cy * $script:MapWidth + $cx] = [byte]$code
    }
  }
  return ,$grid
}

function Test-NearGameplayMarker([int]$pixelX, [int]$pixelY,
    [int]$radiusX = 2, [int]$radiusY = 2) {
  $cellX = [int][Math]::Floor($pixelX / [double]$tile)
  $cellY = [int][Math]::Floor($pixelY / [double]$tile)
  for ($cy = $cellY - $radiusY; $cy -le $cellY + $radiusY; $cy++) {
    for ($cx = $cellX - $radiusX; $cx -le $cellX + $radiusX; $cx++) {
      $symbol = Get-SymbolAt $cx $cy
      if ($symbol -ne '.' -and -not (Test-VisualSolid $symbol)) {
        return $true
      }
    }
  }
  return $false
}

function Get-DepthBelowSurface([int]$cx, [int]$cy, [string]$symbol) {
  $depth = 0
  for ($probeY = $cy - 1; $probeY -ge 0; $probeY--) {
    if ((Get-SymbolAt $cx $probeY) -ne $symbol) { break }
    $depth++
  }
  return $depth
}

# ---------------------------------------------------------------------------
# Puente entre el nucleo raster y System.Drawing
# ---------------------------------------------------------------------------

function Copy-BufferToBitmap($buffer, $bitmap) {
  $rect = [System.Drawing.Rectangle]::new(0, 0, $bitmap.Width, $bitmap.Height)
  $data = $bitmap.LockBits($rect,
    [System.Drawing.Imaging.ImageLockMode]::WriteOnly,
    [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  try {
    if ($data.Stride -ne $bitmap.Width * 4) {
      throw "Stride inesperado: $($data.Stride)"
    }
    [System.Runtime.InteropServices.Marshal]::Copy(
      $buffer, 0, $data.Scan0, $buffer.Length)
  } finally {
    $bitmap.UnlockBits($data)
  }
}

function Copy-BitmapToBuffer($bitmap) {
  $rect = [System.Drawing.Rectangle]::new(0, 0, $bitmap.Width, $bitmap.Height)
  $data = $bitmap.LockBits($rect,
    [System.Drawing.Imaging.ImageLockMode]::ReadOnly,
    [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  try {
    if ($data.Stride -ne $bitmap.Width * 4) {
      throw "Stride inesperado: $($data.Stride)"
    }
    $length = $bitmap.Width * $bitmap.Height
    $buffer = New-Object 'int[]' $length
    [System.Runtime.InteropServices.Marshal]::Copy(
      $data.Scan0, $buffer, 0, $length)
    return ,$buffer
  } finally {
    $bitmap.UnlockBits($data)
  }
}

# ---------------------------------------------------------------------------
# Topologia del mapa
# ---------------------------------------------------------------------------

function New-SymbolRegion([string[]]$symbols) {
  $accepted = @{}
  foreach ($symbol in $symbols) { $accepted[$symbol] = $true }
  $region = [System.Drawing.Region]::new()
  $region.MakeEmpty()
  for ($cy = 0; $cy -lt $script:MapHeight; $cy++) {
    $cx = 0
    while ($cx -lt $script:MapWidth) {
      if (-not $accepted.ContainsKey((Get-SymbolAt $cx $cy))) {
        $cx++
        continue
      }
      $start = $cx
      while ($cx -lt $script:MapWidth -and
          $accepted.ContainsKey((Get-SymbolAt $cx $cy))) { $cx++ }
      $region.Union([System.Drawing.Rectangle]::new(
        $start * $tile, $cy * $tile, ($cx - $start) * $tile, $tile))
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
          (Test-TerrainSymbol (Get-SymbolAt $cx ($cy - 1)))) {
        $cx++
        continue
      }
      $start = $cx
      while ($cx -lt $script:MapWidth -and
          (Get-SymbolAt $cx $cy) -eq $symbol -and
          -not (Test-TerrainSymbol (Get-SymbolAt $cx ($cy - 1)))) { $cx++ }
      [void]$runs.Add([pscustomobject]@{
        X0=$start*$tile; X1=$cx*$tile; Y=$cy*$tile; CellY=$cy
        Length=($cx-$start)*$tile; Symbol=$symbol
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
          (Test-TerrainSymbol (Get-SymbolAt $cx ($cy + 1)))) {
        $cx++
        continue
      }
      $start = $cx
      while ($cx -lt $script:MapWidth -and
          (Get-SymbolAt $cx $cy) -eq $symbol -and
          -not (Test-TerrainSymbol (Get-SymbolAt $cx ($cy + 1)))) { $cx++ }
      [void]$runs.Add([pscustomobject]@{
        X0=$start*$tile; X1=$cx*$tile; Y=($cy+1)*$tile; CellY=$cy
        Length=($cx-$start)*$tile; Symbol=$symbol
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
          (Test-TerrainSymbol (Get-SymbolAt ($cx + $offset) $cy))) {
        $cy++
        continue
      }
      $start = $cy
      while ($cy -lt $script:MapHeight -and
          (Get-SymbolAt $cx $cy) -eq $symbol -and
          -not (Test-TerrainSymbol (Get-SymbolAt ($cx + $offset) $cy))) { $cy++ }
      $edgeX = if ($side -eq 'left') { $cx*$tile } else { ($cx+1)*$tile }
      [void]$runs.Add([pscustomobject]@{
        X=$edgeX; Y0=$start*$tile; Y1=$cy*$tile
        Length=($cy-$start)*$tile; Side=$side; Symbol=$symbol
      })
    }
  }
  return @($runs.ToArray())
}

function Get-PlatformRuns {
  $runs = New-Object System.Collections.ArrayList
  for ($cy = 0; $cy -lt $script:MapHeight; $cy++) {
    $cx = 0
    while ($cx -lt $script:MapWidth) {
      if ((Get-SymbolAt $cx $cy) -ne '=') { $cx++; continue }
      $start = $cx
      while ($cx -lt $script:MapWidth -and (Get-SymbolAt $cx $cy) -eq '=') { $cx++ }
      [void]$runs.Add([pscustomobject]@{
        X0=$start*$tile; X1=$cx*$tile; Y=$cy*$tile
        Length=($cx-$start)*$tile; CellY=$cy
      })
    }
  }
  return @($runs.ToArray())
}

# ---------------------------------------------------------------------------
# Atlas de macroformas
# ---------------------------------------------------------------------------

function Get-AtlasCellBounds($bitmap, [int]$column, [int]$row) {
  $cellLeft = [int][Math]::Floor($column * $bitmap.Width / 4.0)
  $cellRight = [int][Math]::Floor(($column + 1) * $bitmap.Width / 4.0)
  $cellTop = [int][Math]::Floor($row * $bitmap.Height / 3.0)
  $cellBottom = [int][Math]::Floor(($row + 1) * $bitmap.Height / 3.0)
  $left = $cellRight; $right = $cellLeft - 1
  $top = $cellBottom; $bottom = $cellTop - 1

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

function Import-AtlasPack([string]$name, [string]$relativePath) {
  $path = Join-Path $root $relativePath
  if (-not (Test-Path -LiteralPath $path)) {
    throw "Falta el atlas RGBA requerido: $relativePath"
  }
  $atlas = [System.Drawing.Bitmap]::new((Resolve-Path -LiteralPath $path).Path)
  if ($atlas.Width -ne 1536 -or $atlas.Height -ne 1024) {
    $atlas.Dispose()
    throw "El atlas $relativePath debe medir 1536x1024"
  }

  $transparentSamples = 0; $opaqueSamples = 0; $magentaSamples = 0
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
    throw "El atlas $relativePath conserva fondo magenta"
  }

  $cells = New-Object System.Collections.ArrayList
  for ($row = 0; $row -lt 3; $row++) {
    for ($column = 0; $column -lt 4; $column++) {
      $bounds = Get-AtlasCellBounds $atlas $column $row
      $cell = $atlas.Clone(
        $bounds, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
      [void]$cells.Add($cell)
    }
  }
  $atlas.Dispose()
  return @{ Name=$name; Path=$relativePath; Cells=@($cells.ToArray()) }
}

function Close-AtlasPack($pack) {
  foreach ($cell in $pack.Cells) { $cell.Dispose() }
}

function Get-ScaledCellHeight($pack, [int]$cellIndex, [int]$targetWidth) {
  $source = $pack.Cells[$cellIndex]
  return [Math]::Max(1, [int][Math]::Round(
    $source.Height * $targetWidth / [double]$source.Width))
}

function Draw-AtlasCell {
  param($target, $pack, [int]$cellIndex, [int]$x, [int]$y,
    [int]$targetWidth, $clipRegion=$null, [bool]$flipX=$false)
  if ($cellIndex -lt 0 -or $cellIndex -ge $pack.Cells.Count) {
    throw "Indice $cellIndex fuera de rango en $($pack.Name)"
  }
  $source = $pack.Cells[$cellIndex]
  $drawSource = $source
  if ($flipX) {
    $drawSource = $source.Clone()
    $drawSource.RotateFlip([System.Drawing.RotateFlipType]::RotateNoneFlipX)
  }
  $height = Get-ScaledCellHeight $pack $cellIndex $targetWidth
  $graphics = [System.Drawing.Graphics]::FromImage($target)
  $graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceOver
  $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::None
  if ($null -ne $clipRegion) {
    $graphics.SetClip($clipRegion, [System.Drawing.Drawing2D.CombineMode]::Replace)
  }
  $graphics.DrawImage($drawSource,
    [System.Drawing.Rectangle]::new($x,$y,$targetWidth,$height),
    [System.Drawing.Rectangle]::new(0,0,$drawSource.Width,$drawSource.Height),
    [System.Drawing.GraphicsUnit]::Pixel)
  $graphics.Dispose()
  if ($flipX) { $drawSource.Dispose() }
}

# Elige la macroforma mas alejada de sus copias anteriores.
#
# RESERVA PARA QUIEN NO PUEDE QUEDARSE SIN DIBUJO. La primera version devolvia
# `null` cuando ninguna variante respetaba los 768 px, y el llamante se limitaba a
# no pintar. En el mapa vertical ice_07 eso dejo TODAS las plataformas reducidas a
# la barra procedural de 7 px: el jugador saltaba sobre listones planos. Repetir
# una pieza a la maxima distancia disponible es peor que la regla de los 768 px y
# muchisimo mejor que dejar un tramo sin arte.
function Select-DistantAsset($candidates, [int]$x, [int]$y, [int]$seed,
    $usedPositions, [bool]$allowRepeat = $true) {
  $eligible = New-Object System.Collections.ArrayList
  foreach ($candidate in $candidates) {
    $orientation = if ($candidate.ContainsKey('Flip') -and $candidate.Flip) {
      'flip'
    } else { 'normal' }
    $key = "{0}:{1}:{2}" -f $candidate.Pack,$candidate.Cell,$orientation
    $farEnough = $true
    if ($usedPositions.ContainsKey($key)) {
      foreach ($point in $usedPositions[$key]) {
        $dx = [int64]$x - $point.X; $dy = [int64]$y - $point.Y
        if ($dx*$dx + $dy*$dy -lt $minimumRepeatDistanceSquared) {
          $farEnough = $false; break
        }
      }
    }
    if ($farEnough) { [void]$eligible.Add($candidate) }
  }

  if ($eligible.Count -eq 0 -and $allowRepeat) {
    $best = $null
    $bestDistance = [double]-1
    foreach ($candidate in $candidates) {
      $orientation = if ($candidate.ContainsKey('Flip') -and $candidate.Flip) {
        'flip'
      } else { 'normal' }
      $key = "{0}:{1}:{2}" -f $candidate.Pack,$candidate.Cell,$orientation
      $nearest = [double]::PositiveInfinity
      if ($usedPositions.ContainsKey($key)) {
        foreach ($point in $usedPositions[$key]) {
          $dx = [int64]$x - $point.X; $dy = [int64]$y - $point.Y
          $distance = [double]($dx*$dx + $dy*$dy)
          if ($distance -lt $nearest) { $nearest = $distance }
        }
      }
      if ($nearest -gt $bestDistance) { $bestDistance = $nearest; $best = $candidate }
    }
    if ($null -ne $best) { [void]$eligible.Add($best) }
  }

  if ($eligible.Count -eq 0) { return $null }
  $index = [Math]::Min($eligible.Count-1,
    [int][Math]::Floor((Get-StableHash01 $x $y $seed) * $eligible.Count))
  $choice = $eligible[$index]
  $orientation = if ($choice.ContainsKey('Flip') -and $choice.Flip) {
    'flip'
  } else { 'normal' }
  $key = "{0}:{1}:{2}" -f $choice.Pack,$choice.Cell,$orientation
  if (-not $usedPositions.ContainsKey($key)) {
    $usedPositions[$key] = New-Object System.Collections.ArrayList
  }
  [void]$usedPositions[$key].Add([System.Drawing.Point]::new($x,$y))
  return $choice
}

function Draw-SelectedAsset($target, $asset, $packs, [int]$x, [int]$y,
    [int]$width, $clipRegion=$null, [bool]$flipX=$false) {
  if ($null -eq $asset) { return }
  $assetFlip = $asset.ContainsKey('Flip') -and [bool]$asset.Flip
  Draw-AtlasCell $target $packs[$asset.Pack] ([int]$asset.Cell) $x $y $width `
    $clipRegion ($flipX -xor $assetFlip)
}

# ---------------------------------------------------------------------------
# Composicion por tramos
# ---------------------------------------------------------------------------

function Paint-TopMacroforms($terrain, $runs, $region, $forms, $packs,
    $usedPositions, [int]$seed) {
  foreach ($run in $runs) {
    if ($run.Length -lt 64) { continue }
    $cursor=$run.X0+40+[int](64*(Get-StableHash01 $run.X0 $run.Y ($seed+1)))
    while ($cursor -lt $run.X1-24) {
      $asset=Select-DistantAsset $forms $cursor $run.Y ($seed+3) $usedPositions
      if ($null -ne $asset) {
        $width=140+[int](110*(Get-StableHash01 $cursor $run.Y ($seed+4)))
        Draw-SelectedAsset $terrain $asset $packs ($cursor-[int]($width/2)) `
          ($run.Y+2) $width $region `
          ((Get-StableHash01 $run.Y $cursor ($seed+5)) -gt 0.5)
      }
      $cursor+=176+[int](128*(Get-StableHash01 $cursor $run.Y ($seed+6)))
    }
  }
}

function Paint-InteriorMacroforms($terrain, [string]$symbol, $region, $forms,
    $packs, $usedPositions, [int]$seed) {
  for ($cy=1; $cy -lt $script:MapHeight; $cy+=2) {
    for ($cx=1+($seed%3); $cx -lt $script:MapWidth; $cx+=5) {
      if ((Get-SymbolAt $cx $cy) -ne $symbol) { continue }
      if ((Get-DepthBelowSurface $cx $cy $symbol) -lt 1) { continue }
      $x=$cx*$tile+16; $y=$cy*$tile+16
      $asset=Select-DistantAsset $forms $x $y ($seed+17) $usedPositions
      if ($null -eq $asset) { continue }
      $width=104+[int](82*(Get-StableHash01 $x $y ($seed+18)))
      $height=Get-ScaledCellHeight $packs[$asset.Pack] ([int]$asset.Cell) $width
      Draw-SelectedAsset $terrain $asset $packs ($x-[int]($width/2)) `
        ($y-[int]($height/2)) $width $region `
        ((Get-StableHash01 $y $x ($seed+19)) -gt 0.5)
    }
  }
}

function Paint-VerticalMacroforms($terrain, $walls, $region, $forms, $packs,
    $usedPositions, [int]$seed) {
  foreach ($wall in $walls) {
    # Un canto de dos celdas no da sitio a un pilar rúnico completo: recortado por
    # la region se lee como un disco flotante, no como arte incrustado en el hielo.
    if ($wall.Length -lt 128) { continue }
    for ($y=$wall.Y0+40; $y -lt $wall.Y1-16; $y+=148) {
      $asset=Select-DistantAsset $forms $wall.X $y ($seed+23) $usedPositions
      if ($null -eq $asset) { continue }
      $width=88+[int](46*(Get-StableHash01 $wall.X $y ($seed+24)))
      $height=Get-ScaledCellHeight $packs[$asset.Pack] ([int]$asset.Cell) $width
      $x=if($wall.Side -eq 'left'){$wall.X-[int]($width*0.16)}else{$wall.X-[int]($width*0.84)}
      Draw-SelectedAsset $terrain $asset $packs $x ($y-[int]($height/2)) `
        $width $region ($wall.Side -eq 'left')
    }
  }
}

function Paint-SurfaceForeground($foreground, $runs, $plantForms, $ruinForms,
    $packs, $usedPositions, [int]$seed) {
  foreach ($run in $runs) {
    if ($run.Length -lt 96) { continue }
    $cursor=$run.X0+48+[int](80*(Get-StableHash01 $run.X0 $run.Y ($seed+31)))
    while ($cursor -lt $run.X1-32) {
      if (-not (Test-NearGameplayMarker $cursor ($run.Y-8) 2 3)) {
        $forms=if((Get-StableHash01 $cursor $run.Y ($seed+32)) -lt 0.80){
          $plantForms
        }else{$ruinForms}
        $asset=Select-DistantAsset $forms $cursor $run.Y ($seed+33) $usedPositions
        if ($null -ne $asset) {
          $width=58+[int](58*(Get-StableHash01 $cursor $run.Y ($seed+34)))
          $height=Get-ScaledCellHeight $packs[$asset.Pack] ([int]$asset.Cell) $width
          Draw-SelectedAsset $foreground $asset $packs `
            ($cursor-[int]($width/2)) ($run.Y-$height+5) $width $null `
            ((Get-StableHash01 $run.Y $cursor ($seed+35)) -gt 0.5)
        }
      }
      $cursor+=196+[int](150*(Get-StableHash01 $cursor $run.Y ($seed+36)))
    }
  }
}

function Paint-HangingForeground($foreground, $runs, $forms, $packs,
    $usedPositions, [int]$seed) {
  foreach ($run in $runs) {
    if ($run.Y -ge $script:WorldHeight -or $run.Length -lt 96) { continue }
    $cursor=$run.X0+64
    while ($cursor -lt $run.X1-40) {
      if (-not (Test-NearGameplayMarker $cursor ($run.Y+24) 2 2)) {
        $asset=Select-DistantAsset $forms $cursor $run.Y ($seed+41) $usedPositions
        if ($null -ne $asset) {
          $width=72+[int](48*(Get-StableHash01 $cursor $run.Y ($seed+42)))
          Draw-SelectedAsset $foreground $asset $packs `
            ($cursor-[int]($width/2)) ($run.Y-6) $width $null `
            ((Get-StableHash01 $run.Y $cursor ($seed+43)) -gt 0.5)
        }
      }
      $cursor+=188+[int](130*(Get-StableHash01 $cursor $run.Y ($seed+44)))
    }
  }
}

# Cada tramo de '=' recibe siempre una repisa authored completa. El cuerpo
# procedural ya esta debajo, asi que el atlas anade material y silueta sin poder
# dejar la plataforma en blanco.
function Paint-Platforms($foreground, $runs, $forms, $packs,
    $usedPositions, [int]$seed) {
  foreach ($run in $runs) {
    $clip=[System.Drawing.Region]::new([System.Drawing.Rectangle]::new(
      $run.X0,[Math]::Max(0,$run.Y-6),$run.Length,
      [Math]::Min(56,$script:WorldHeight-[Math]::Max(0,$run.Y-6))))
    try {
      $cursor=$run.X0
      while ($cursor -lt $run.X1) {
        $remaining=$run.X1-$cursor
        # Un ultimo trozo corto comprimiria la repisa entera en 32 px y la pieza
        # dejaria de parecer del mismo mundo. Se ancla al final del tramo y se
        # solapa hacia atras: el recorte por region la corta justo donde acaba la
        # colision, que es donde el jugador espera que acabe.
        $anchorBack=($remaining -lt 96 -and $cursor -gt $run.X0)
        $width=if($anchorBack){[Math]::Min(96,$run.Length)}
          else{[Math]::Min(192,$remaining)}
        $x=if($anchorBack){$run.X1-$width}else{$cursor}
        $asset=Select-DistantAsset $forms ($x+[int]($width/2)) $run.Y `
          ($seed+51) $usedPositions
        if ($null -ne $asset) {
          Draw-SelectedAsset $foreground $asset $packs $x ($run.Y-5) `
            $width $clip ((Get-StableHash01 $x $run.Y ($seed+52)) -gt 0.5)
        }
        if ($anchorBack) { break }
        $cursor+=$width
      }
    } finally { $clip.Dispose() }
  }
}

# ---------------------------------------------------------------------------
# Horneado
# ---------------------------------------------------------------------------

$atlasDefinitions=[ordered]@{
  base='assets\concepts\world2_atlases\world2_base_alpha.png'
  terrain='assets\concepts\world2_atlases\world2_terrain_alpha.png'
  roots_rocks='assets\concepts\world2_atlases\world2_roots_rocks_alpha.png'
  vegetation='assets\concepts\world2_atlases\world2_vegetation_alpha.png'
  climb_wood='assets\concepts\world2_atlases\world2_climb_wood_alpha.png'
  caves_crystals='assets\concepts\world2_atlases\world2_caves_crystals_alpha.png'
}

$packs=@{}
try {
  foreach ($definition in $atlasDefinitions.GetEnumerator()) {
    $packs[$definition.Key]=Import-AtlasPack $definition.Key $definition.Value
  }

  # Cornisas y bloques con remate de nieve: van en la LINEA DE SUELO.
  $surfaceForms=@(
    @{Pack='base';Cell=0},@{Pack='base';Cell=1},@{Pack='base';Cell=3},
    @{Pack='terrain';Cell=0},@{Pack='terrain';Cell=1},@{Pack='terrain';Cell=3},
    @{Pack='terrain';Cell=4},@{Pack='terrain';Cell=5},@{Pack='terrain';Cell=6},
    @{Pack='terrain';Cell=7},@{Pack='caves_crystals';Cell=0},
    @{Pack='caves_crystals';Cell=1}
  )
  # Masas y redes de fisuras para el INTERIOR del hielo.
  $deepForms=@(
    @{Pack='caves_crystals';Cell=0},@{Pack='caves_crystals';Cell=1},
    @{Pack='caves_crystals';Cell=4},@{Pack='base';Cell=4},@{Pack='base';Cell=5},
    @{Pack='roots_rocks';Cell=0},@{Pack='roots_rocks';Cell=1},
    @{Pack='roots_rocks';Cell=2},@{Pack='roots_rocks';Cell=3},
    @{Pack='roots_rocks';Cell=8},@{Pack='roots_rocks';Cell=9},
    @{Pack='caves_crystals';Cell=8},@{Pack='caves_crystals';Cell=9},
    @{Pack='caves_crystals';Cell=10}
  )
  # Pizarra congelada para las celdas 'S'.
  $stoneForms=@(
    @{Pack='roots_rocks';Cell=4},@{Pack='roots_rocks';Cell=5},
    @{Pack='roots_rocks';Cell=6},@{Pack='roots_rocks';Cell=7},
    @{Pack='roots_rocks';Cell=10},@{Pack='caves_crystals';Cell=5},
    @{Pack='caves_crystals';Cell=6}
  )
  # Paredes verticales. NO entran aqui los pilares de `climb_wood`: su nucleo es
  # madera marron y, incrustados en una masa de glaciar, se leen como un tronco
  # dentro del hielo. Sirven de plataforma one-way y de ruina de fondo, que es
  # donde su material tiene sentido.
  $wallForms=@(
    @{Pack='roots_rocks';Cell=1},@{Pack='roots_rocks';Cell=2},
    @{Pack='roots_rocks';Cell=8},@{Pack='roots_rocks';Cell=9},
    @{Pack='caves_crystals';Cell=0},@{Pack='caves_crystals';Cell=1},
    @{Pack='caves_crystals';Cell=4},@{Pack='base';Cell=3}
  )
  $plantForms=@(
    @{Pack='vegetation';Cell=0},@{Pack='vegetation';Cell=1},
    @{Pack='vegetation';Cell=2},@{Pack='vegetation';Cell=3},
    @{Pack='vegetation';Cell=10},@{Pack='vegetation';Cell=11},
    @{Pack='base';Cell=8},@{Pack='base';Cell=9},
    @{Pack='base';Cell=10},@{Pack='base';Cell=11},@{Pack='base';Cell=6}
  )
  $ruinForms=@(
    @{Pack='caves_crystals';Cell=6},@{Pack='caves_crystals';Cell=7},
    @{Pack='caves_crystals';Cell=11},@{Pack='climb_wood';Cell=11}
  )
  # Flecos y colgantes: nacen en el bajo de un saliente y caen al aire.
  $hangingForms=@(
    @{Pack='base';Cell=7},@{Pack='terrain';Cell=11},
    @{Pack='vegetation';Cell=8},@{Pack='vegetation';Cell=9},
    @{Pack='caves_crystals';Cell=3}
  )
  # Repisas one-way: madera rúnica helada y losas de nieve con carámbanos.
  $platformForms=@(
    @{Pack='climb_wood';Cell=0},@{Pack='climb_wood';Cell=1},
    @{Pack='climb_wood';Cell=2},@{Pack='climb_wood';Cell=3},
    @{Pack='vegetation';Cell=4},@{Pack='vegetation';Cell=5},
    @{Pack='vegetation';Cell=6},@{Pack='vegetation';Cell=7}
  )

  $paletteArgb = Get-PaletteArgb

  foreach ($levelNumber in @($Levels | Sort-Object -Unique)) {
    $levelName='ice_{0:D2}' -f $levelNumber
    $resourcePath=Join-Path $root "resources\levels\$levelName.tres"
    $map=Get-MapFromResource $resourcePath
    $script:Rows=@($map.Rows)
    $script:MapWidth=[int]$map.Width; $script:MapHeight=[int]$map.Height
    $script:WorldWidth=$script:MapWidth*$tile
    $script:WorldHeight=$script:MapHeight*$tile
    $seed=2600+$levelNumber*131

    $iceRegion=New-SymbolRegion @('#')
    $stoneRegion=New-SymbolRegion @('S')
    $terrain=$null; $foreground=$null
    try {
      [IceRaster]::Configure($script:WorldWidth, $script:WorldHeight,
        $script:MapWidth, $script:MapHeight, (Get-SymbolGrid), $paletteArgb, $seed)
      [IceRaster]::BuildDepth()
      [IceRaster]::PaintMass()
      [IceRaster]::PaintSnowBed()

      $terrain=New-Canvas $script:WorldWidth $script:WorldHeight
      Copy-BufferToBitmap ([IceRaster]::Terrain) $terrain

      $usedPositions=@{}
      $iceTop=@(Get-TopRuns '#'); $stoneTop=@(Get-TopRuns 'S')
      $iceBottom=@(Get-BottomRuns '#'); $stoneBottom=@(Get-BottomRuns 'S')

      Paint-TopMacroforms $terrain $iceTop $iceRegion $surfaceForms $packs `
        $usedPositions ($seed+11)
      Paint-TopMacroforms $terrain $stoneTop $stoneRegion $stoneForms $packs `
        $usedPositions ($seed+12)
      Paint-InteriorMacroforms $terrain '#' $iceRegion $deepForms $packs `
        $usedPositions ($seed+13)
      Paint-InteriorMacroforms $terrain 'S' $stoneRegion $stoneForms $packs `
        $usedPositions ($seed+14)
      foreach ($side in @('left','right')) {
        Paint-VerticalMacroforms $terrain (Get-VerticalRuns '#' $side) `
          $iceRegion $wallForms $packs $usedPositions ($seed+15)
        Paint-VerticalMacroforms $terrain (Get-VerticalRuns 'S' $side) `
          $stoneRegion $wallForms $packs $usedPositions ($seed+16)
      }

      # El remate y la graduacion se aplican DESPUES del atlas: la superficie
      # transitable y la luz de profundidad mandan sobre cualquier calco.
      [IceRaster]::Terrain = (Copy-BitmapToBuffer $terrain)
      [IceRaster]::PaintSurfaceFinish()
      [IceRaster]::ApplyDepthGrade()
      Copy-BufferToBitmap ([IceRaster]::Terrain) $terrain

      [IceRaster]::PaintPlatformBody()
      [IceRaster]::PaintFrontSilhouette()
      $foreground=New-Canvas $script:WorldWidth $script:WorldHeight
      Copy-BufferToBitmap ([IceRaster]::Front) $foreground

      Paint-Platforms $foreground (Get-PlatformRuns) $platformForms $packs `
        $usedPositions ($seed+20)
      Paint-HangingForeground $foreground (@($iceBottom)+@($stoneBottom)) `
        $hangingForms $packs $usedPositions ($seed+21)
      Paint-SurfaceForeground $foreground (@($iceTop)+@($stoneTop)) `
        $plantForms $ruinForms $packs $usedPositions ($seed+22)

      [IceRaster]::Front = (Copy-BitmapToBuffer $foreground)
      [IceRaster]::PaintFrontCrown()
      [IceRaster]::ClearMarkers()
      Copy-BufferToBitmap ([IceRaster]::Front) $foreground

      $problem = [IceRaster]::Validate()
      if (-not [string]::IsNullOrEmpty($problem)) {
        throw "$levelName : $problem"
      }

      $terrainPath=Join-Path $root "assets\generated\${levelName}_terrain.png"
      $foregroundPath=Join-Path $root "assets\generated\${levelName}_foreground.png"
      Save-Art $terrain $terrainPath | Out-Null
      Save-Art $foreground $foregroundPath | Out-Null

      $ratio64=[IceRaster]::Ratio64; $ratio128=[IceRaster]::Ratio128
      $ratio64Text=if([double]::IsNaN($ratio64)){'n/a'}else{'{0:P1}' -f $ratio64}
      $ratio128Text=if([double]::IsNaN($ratio128)){'n/a'}else{'{0:P1}' -f $ratio128}
      "{0}: {1}x{2}px; terrain={3:N0}px; foreground={4:N0}px; colores={5}; variantes={6}; luz64={7}; luz128={8}; gemas={9:N0}" -f `
        $levelName,$script:WorldWidth,$script:WorldHeight,
        [IceRaster]::TerrainPixels,[IceRaster]::FrontPixels,
        [IceRaster]::SampledColors,$usedPositions.Keys.Count,
        $ratio64Text,$ratio128Text,[IceRaster]::ProtectedPixels
    } finally {
      if ($null -ne $terrain) { $terrain.Dispose() }
      if ($null -ne $foreground) { $foreground.Dispose() }
      $iceRegion.Dispose(); $stoneRegion.Dispose()
    }
  }
} finally {
  foreach ($pack in $packs.Values) { Close-AtlasPack $pack }
}

"Mundo 2 horneado con material continuo y separacion preferente de macroformas: {0}px" -f `
  $minimumRepeatDistance
