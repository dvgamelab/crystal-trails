param(
  [object[]] $Levels = @(1)
)

# Hornea las dos capas visuales de cada mapa volcanico.
#
#   assets/generated/volcano_XX_terrain.png     # y S, opacos en su huella
#   assets/generated/volcano_XX_foreground.png  ceniza, goterones y plataformas
#
# Mismo contrato que el Mundo 2: la rejilla ASCII conserva toda la colision y la
# ilustracion solo sustituye el DIBUJO del TileMap. Las celdas de lava quedan
# transparentes en las dos capas a proposito: las dibuja la capa de tiles animados.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File tools\gen_world3_art.ps1
#   pwsh -File tools/gen_world3_art.ps1 -Levels 1,2

. "$PSScriptRoot\pixelart.ps1"
. "$PSScriptRoot\world2_atlas.ps1"

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tile = 32
$minimumRepeatDistance = 768
$minimumRepeatDistanceSquared = [int64]$minimumRepeatDistance * $minimumRepeatDistance

if (-not ('VolcanoRaster' -as [type])) {
  Add-Type -Path (Join-Path $PSScriptRoot 'world3_raster.cs')
}

# `powershell.exe -File` entrega "1,2" como un unico string y el formato {0:D2} solo
# aplica a enteros: sin normalizar, el nivel 1 se buscaba como `volcano_1.tres`.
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

$script:Rows = @()
$script:MapWidth = 0
$script:MapHeight = 0
$script:WorldWidth = 0
$script:WorldHeight = 0

# Paleta del bioma: la misma que autoro las hojas, para que macroforma y material
# pertenezcan literalmente a la misma tabla de colores.
#
# LA PRIMERA VERSION ERA VIOLETA Y PARECIA HIELO. Elegi un basalto "indigo" a 272
# grados razonando sobre la teoria del color -el basalto real tira a azul frio- y en
# pantalla salio amatista: roca lavanda con un remate gris claro encima de cada
# repisa, que es exactamente como se dibuja la nieve. El mundo del fuego se leia como
# una cueva de cristal. La correccion no es bajar la saturacion, es CAMBIAR DE LADO
# DE LA RUEDA: hue ~20, casi negro abajo y gris calido arriba, sin un solo tono que
# pase de 134 de rojo. Lo que ilumina este bioma es la grieta, no la piedra.
#
# La ceniza va DEBAJO de la roca en valor -es hollin, no nieve-: antes su tono claro
# (148,138,168) era lo mas luminoso de la pantalla y coronaba cada plataforma.
$script:Palette = @(
  (New-Color 9 7 9), (New-Color 19 15 17), (New-Color 31 24 26),
  (New-Color 44 34 35), (New-Color 58 45 45), (New-Color 74 58 56),
  (New-Color 92 73 68), (New-Color 112 90 82), (New-Color 134 110 98),
  (New-Color 96 20 10), (New-Color 176 46 12), (New-Color 240 110 18),
  (New-Color 254 182 60), (New-Color 255 244 198),
  (New-Color 34 27 26), (New-Color 52 42 39), (New-Color 74 61 55)
)

function Get-PaletteArgb {
  $values = New-Object 'int[]' $script:Palette.Count
  for ($i = 0; $i -lt $script:Palette.Count; $i++) {
    $values[$i] = $script:Palette[$i].ToArgb()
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
  if (-not (Test-Path -LiteralPath $path)) { throw "Falta el recurso: $path" }
  $raw = Get-Content -Raw -LiteralPath $path
  $match = [regex]::Match($raw, 'map\s*=\s*"(?<map>(?:[^"\\]|\\.)*)"',
    [System.Text.RegularExpressions.RegexOptions]::Singleline)
  if (-not $match.Success) { throw "No se encontro map en $path" }
  # \s* antes del fin de linea: los .tres escritos en Windows llevan CR y el $ de
  # .NET casa antes del LF, asi que sin esto la comprobacion falla por un caracter
  # invisible y el generador dice que el mapa no es de 32 px cuando si lo es.
  $tileMatch = [regex]::Match($raw, '(?m)^tile_size = (?<size>\d+)\s*$')
  if (-not $tileMatch.Success -or [int]$tileMatch.Groups['size'].Value -ne $tile) {
    throw "El generador del Mundo 3 requiere tile_size = 32 en $path"
  }
  $text = $match.Groups['map'].Value -replace '\\n', "`n" -replace '\\"', '"'
  $rows = New-Object System.Collections.ArrayList
  foreach ($line in @($text -split "`r?`n")) {
    $trimmed = $line -replace '[ \t\r]+$', ''
    if ($trimmed.Length -eq 0) { continue }
    [void]$rows.Add($trimmed)
  }
  if ($rows.Count -lt 1) { throw "El mapa esta vacio en $path" }
  $width = [int](($rows | ForEach-Object Length | Measure-Object -Maximum).Maximum)
  $padded = @($rows | ForEach-Object { $_.PadRight($width, '.') })
  return @{ Rows=$padded; Width=$width; Height=$padded.Count }
}

function Get-SymbolAt([int]$cx, [int]$cy) {
  if ($cx -lt 0 -or $cy -lt 0 -or
      $cx -ge $script:MapWidth -or $cy -ge $script:MapHeight) { return '.' }
  return [string]$script:Rows[$cy][$cx]
}

function Test-TerrainSymbol([string]$symbol) { return $symbol -in @('#', 'S') }

function Get-SymbolGrid {
  $grid = New-Object 'byte[]' ($script:MapWidth * $script:MapHeight)
  for ($cy = 0; $cy -lt $script:MapHeight; $cy++) {
    for ($cx = 0; $cx -lt $script:MapWidth; $cx++) {
      $code = switch (Get-SymbolAt $cx $cy) {
        '#' { 1 } 'S' { 2 } '=' { 3 } 'L' { 5 } '.' { 0 } default { 4 }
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
      if ($symbol -ne '.' -and $symbol -notin @('#', 'S', '=')) { return $true }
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

function Copy-BitmapToBuffer($bitmap) {
  $rect = [System.Drawing.Rectangle]::new(0, 0, $bitmap.Width, $bitmap.Height)
  $data = $bitmap.LockBits($rect,
    [System.Drawing.Imaging.ImageLockMode]::ReadOnly,
    [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  try {
    $length = $bitmap.Width * $bitmap.Height
    $buffer = New-Object 'int[]' $length
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $buffer, 0, $length)
    return ,$buffer
  } finally { $bitmap.UnlockBits($data) }
}

function New-SymbolRegion([string[]]$symbols) {
  $accepted = @{}
  foreach ($symbol in $symbols) { $accepted[$symbol] = $true }
  $region = [System.Drawing.Region]::new()
  $region.MakeEmpty()
  for ($cy = 0; $cy -lt $script:MapHeight; $cy++) {
    $cx = 0
    while ($cx -lt $script:MapWidth) {
      if (-not $accepted.ContainsKey((Get-SymbolAt $cx $cy))) { $cx++; continue }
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
          (Test-TerrainSymbol (Get-SymbolAt $cx ($cy - 1)))) { $cx++; continue }
      $start = $cx
      while ($cx -lt $script:MapWidth -and (Get-SymbolAt $cx $cy) -eq $symbol -and
          -not (Test-TerrainSymbol (Get-SymbolAt $cx ($cy - 1)))) { $cx++ }
      [void]$runs.Add([pscustomobject]@{
        X0=$start*$tile; X1=$cx*$tile; Y=$cy*$tile; CellY=$cy
        Length=($cx-$start)*$tile; Symbol=$symbol })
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
          (Test-TerrainSymbol (Get-SymbolAt $cx ($cy + 1)))) { $cx++; continue }
      $start = $cx
      while ($cx -lt $script:MapWidth -and (Get-SymbolAt $cx $cy) -eq $symbol -and
          -not (Test-TerrainSymbol (Get-SymbolAt $cx ($cy + 1)))) { $cx++ }
      [void]$runs.Add([pscustomobject]@{
        X0=$start*$tile; X1=$cx*$tile; Y=($cy+1)*$tile; CellY=$cy
        Length=($cx-$start)*$tile; Symbol=$symbol })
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
          (Test-TerrainSymbol (Get-SymbolAt ($cx + $offset) $cy))) { $cy++; continue }
      $start = $cy
      while ($cy -lt $script:MapHeight -and (Get-SymbolAt $cx $cy) -eq $symbol -and
          -not (Test-TerrainSymbol (Get-SymbolAt ($cx + $offset) $cy))) { $cy++ }
      $edgeX = if ($side -eq 'left') { $cx*$tile } else { ($cx+1)*$tile }
      [void]$runs.Add([pscustomobject]@{
        X=$edgeX; Y0=$start*$tile; Y1=$cy*$tile
        Length=($cy-$start)*$tile; Side=$side; Symbol=$symbol })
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
        Length=($cx-$start)*$tile; CellY=$cy })
    }
  }
  return @($runs.ToArray())
}

# La reserva del Bosque: repetir la pieza mas lejana antes que dejar un tramo pelado.
function Select-DistantAsset($candidates, [int]$x, [int]$y, [int]$seed,
    $usedPositions, [bool]$allowRepeat = $true) {
  $eligible = New-Object System.Collections.ArrayList
  foreach ($candidate in $candidates) {
    $key = "{0}:{1}" -f $candidate.Pack, $candidate.Cell
    $farEnough = $true
    if ($usedPositions.ContainsKey($key)) {
      foreach ($point in $usedPositions[$key]) {
        $dx = [int64]$x - $point.X; $dy = [int64]$y - $point.Y
        if ($dx*$dx + $dy*$dy -lt $minimumRepeatDistanceSquared) { $farEnough = $false; break }
      }
    }
    if ($farEnough) { [void]$eligible.Add($candidate) }
  }
  if ($eligible.Count -eq 0 -and $allowRepeat) {
    $best = $null; $bestDistance = [double]-1
    foreach ($candidate in $candidates) {
      $key = "{0}:{1}" -f $candidate.Pack, $candidate.Cell
      $nearest = [double]::PositiveInfinity
      if ($usedPositions.ContainsKey($key)) {
        foreach ($point in $usedPositions[$key]) {
          $dx = [int64]$x - $point.X; $dy = [int64]$y - $point.Y
          $d = [double]($dx*$dx + $dy*$dy)
          if ($d -lt $nearest) { $nearest = $d }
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
  $key = "{0}:{1}" -f $choice.Pack, $choice.Cell
  if (-not $usedPositions.ContainsKey($key)) {
    $usedPositions[$key] = New-Object System.Collections.ArrayList
  }
  [void]$usedPositions[$key].Add([System.Drawing.Point]::new($x,$y))
  return $choice
}

function Draw-SelectedAsset($target, $asset, $packs, [int]$x, [int]$y,
    [int]$width, $clipRegion=$null, [bool]$flipX=$false) {
  if ($null -eq $asset) { return }
  Draw-AtlasCell $target $packs[$asset.Pack] ([int]$asset.Cell) $x $y $width `
    $clipRegion $flipX
}

function Paint-TopMacroforms($terrain, $runs, $region, $forms, $packs,
    $usedPositions, [int]$seed) {
  foreach ($run in $runs) {
    if ($run.Length -lt 64) { continue }
    $cursor = $run.X0 + 40 + [int](64 * (Get-StableHash01 $run.X0 $run.Y ($seed+1)))
    while ($cursor -lt $run.X1 - 24) {
      $asset = Select-DistantAsset $forms $cursor $run.Y ($seed+3) $usedPositions
      if ($null -ne $asset) {
        $width = 140 + [int](110 * (Get-StableHash01 $cursor $run.Y ($seed+4)))
        Draw-SelectedAsset $terrain $asset $packs ($cursor - [int]($width/2)) `
          ($run.Y + 2) $width $region `
          ((Get-StableHash01 $run.Y $cursor ($seed+5)) -gt 0.5)
      }
      $cursor += 176 + [int](128 * (Get-StableHash01 $cursor $run.Y ($seed+6)))
    }
  }
}

function Paint-InteriorMacroforms($terrain, [string]$symbol, $region, $forms,
    $packs, $usedPositions, [int]$seed) {
  for ($cy = 1; $cy -lt $script:MapHeight; $cy += 2) {
    for ($cx = 1 + ($seed % 3); $cx -lt $script:MapWidth; $cx += 5) {
      if ((Get-SymbolAt $cx $cy) -ne $symbol) { continue }
      if ((Get-DepthBelowSurface $cx $cy $symbol) -lt 1) { continue }
      $x = $cx*$tile + 16; $y = $cy*$tile + 16
      $asset = Select-DistantAsset $forms $x $y ($seed+17) $usedPositions
      if ($null -eq $asset) { continue }
      $width = 104 + [int](82 * (Get-StableHash01 $x $y ($seed+18)))
      $height = Get-ScaledCellHeight $packs[$asset.Pack] ([int]$asset.Cell) $width
      Draw-SelectedAsset $terrain $asset $packs ($x - [int]($width/2)) `
        ($y - [int]($height/2)) $width $region `
        ((Get-StableHash01 $y $x ($seed+19)) -gt 0.5)
    }
  }
}

function Paint-VerticalMacroforms($terrain, $walls, $region, $forms, $packs,
    $usedPositions, [int]$seed) {
  foreach ($wall in $walls) {
    if ($wall.Length -lt 128) { continue }
    for ($y = $wall.Y0 + 40; $y -lt $wall.Y1 - 16; $y += 148) {
      $asset = Select-DistantAsset $forms $wall.X $y ($seed+23) $usedPositions
      if ($null -eq $asset) { continue }
      $width = 88 + [int](46 * (Get-StableHash01 $wall.X $y ($seed+24)))
      $height = Get-ScaledCellHeight $packs[$asset.Pack] ([int]$asset.Cell) $width
      $x = if ($wall.Side -eq 'left') { $wall.X - [int]($width*0.16) }
           else { $wall.X - [int]($width*0.84) }
      Draw-SelectedAsset $terrain $asset $packs $x ($y - [int]($height/2)) `
        $width $region ($wall.Side -eq 'left')
    }
  }
}

function Paint-SurfaceForeground($foreground, $runs, $forms, $packs,
    $usedPositions, [int]$seed) {
  foreach ($run in $runs) {
    if ($run.Length -lt 96) { continue }
    $cursor = $run.X0 + 48 + [int](80 * (Get-StableHash01 $run.X0 $run.Y ($seed+31)))
    while ($cursor -lt $run.X1 - 32) {
      if (-not (Test-NearGameplayMarker $cursor ($run.Y-8) 2 3)) {
        $asset = Select-DistantAsset $forms $cursor $run.Y ($seed+33) $usedPositions
        if ($null -ne $asset) {
          $width = 58 + [int](58 * (Get-StableHash01 $cursor $run.Y ($seed+34)))
          $height = Get-ScaledCellHeight $packs[$asset.Pack] ([int]$asset.Cell) $width
          Draw-SelectedAsset $foreground $asset $packs `
            ($cursor - [int]($width/2)) ($run.Y - $height + 5) $width $null `
            ((Get-StableHash01 $run.Y $cursor ($seed+35)) -gt 0.5)
        }
      }
      $cursor += 196 + [int](150 * (Get-StableHash01 $cursor $run.Y ($seed+36)))
    }
  }
}

function Paint-HangingForeground($foreground, $runs, $forms, $packs,
    $usedPositions, [int]$seed) {
  foreach ($run in $runs) {
    if ($run.Y -ge $script:WorldHeight -or $run.Length -lt 96) { continue }
    $cursor = $run.X0 + 64
    while ($cursor -lt $run.X1 - 40) {
      if (-not (Test-NearGameplayMarker $cursor ($run.Y+24) 2 2)) {
        $asset = Select-DistantAsset $forms $cursor $run.Y ($seed+41) $usedPositions
        if ($null -ne $asset) {
          $width = 72 + [int](48 * (Get-StableHash01 $cursor $run.Y ($seed+42)))
          Draw-SelectedAsset $foreground $asset $packs `
            ($cursor - [int]($width/2)) ($run.Y - 6) $width $null `
            ((Get-StableHash01 $run.Y $cursor ($seed+43)) -gt 0.5)
        }
      }
      $cursor += 188 + [int](130 * (Get-StableHash01 $cursor $run.Y ($seed+44)))
    }
  }
}

function Paint-Platforms($foreground, $runs, $forms, $packs,
    $usedPositions, [int]$seed) {
  foreach ($run in $runs) {
    $clip = [System.Drawing.Region]::new([System.Drawing.Rectangle]::new(
      $run.X0, [Math]::Max(0, $run.Y-6), $run.Length,
      [Math]::Min(56, $script:WorldHeight - [Math]::Max(0, $run.Y-6))))
    try {
      $cursor = $run.X0
      while ($cursor -lt $run.X1) {
        $remaining = $run.X1 - $cursor
        $anchorBack = ($remaining -lt 96 -and $cursor -gt $run.X0)
        $width = if ($anchorBack) { [Math]::Min(96, $run.Length) }
                 else { [Math]::Min(192, $remaining) }
        $x = if ($anchorBack) { $run.X1 - $width } else { $cursor }
        $asset = Select-DistantAsset $forms ($x + [int]($width/2)) $run.Y `
          ($seed+51) $usedPositions
        if ($null -ne $asset) {
          Draw-SelectedAsset $foreground $asset $packs $x ($run.Y-5) `
            $width $clip ((Get-StableHash01 $x $run.Y ($seed+52)) -gt 0.5)
        }
        if ($anchorBack) { break }
        $cursor += $width
      }
    } finally { $clip.Dispose() }
  }
}

# ---------------------------------------------------------------------------

$atlasDefinitions = [ordered]@{
  base='assets\concepts\world3_atlases\world3_base_alpha.png'
  terrain='assets\concepts\world3_atlases\world3_terrain_alpha.png'
  strata='assets\concepts\world3_atlases\world3_strata_alpha.png'
  vents='assets\concepts\world3_atlases\world3_vents_alpha.png'
  platforms='assets\concepts\world3_atlases\world3_platforms_alpha.png'
  caves='assets\concepts\world3_atlases\world3_caves_alpha.png'
}

$packs = @{}
try {
  foreach ($definition in $atlasDefinitions.GetEnumerator()) {
    $packs[$definition.Key] = Import-AtlasPack $root $definition.Key $definition.Value
  }

  # Reparto de papeles, equivalente al del hielo.
  $surfaceForms = @(
    @{Pack='terrain';Cell=0}, @{Pack='terrain';Cell=1}, @{Pack='terrain';Cell=4},
    @{Pack='terrain';Cell=7}, @{Pack='terrain';Cell=2}, @{Pack='terrain';Cell=3},
    @{Pack='terrain';Cell=8}, @{Pack='terrain';Cell=9},
    @{Pack='base';Cell=0}, @{Pack='base';Cell=1}
  )
  $deepForms = @(
    @{Pack='strata';Cell=0}, @{Pack='strata';Cell=1}, @{Pack='strata';Cell=2},
    @{Pack='strata';Cell=3}, @{Pack='strata';Cell=8}, @{Pack='strata';Cell=10},
    @{Pack='base';Cell=3}, @{Pack='base';Cell=4},
    @{Pack='caves';Cell=0}, @{Pack='caves';Cell=8}
  )
  $stoneForms = @(
    @{Pack='strata';Cell=4}, @{Pack='strata';Cell=5}, @{Pack='strata';Cell=6},
    @{Pack='strata';Cell=9}, @{Pack='strata';Cell=11}, @{Pack='base';Cell=5}
  )
  $wallForms = @(
    @{Pack='terrain';Cell=6}, @{Pack='terrain';Cell=10},
    @{Pack='platforms';Cell=4}, @{Pack='platforms';Cell=6},
    @{Pack='strata';Cell=1}, @{Pack='strata';Cell=3}
  )
  $ventForms = @(
    @{Pack='vents';Cell=4}, @{Pack='vents';Cell=7}, @{Pack='vents';Cell=9},
    @{Pack='vents';Cell=10}, @{Pack='caves';Cell=4}, @{Pack='caves';Cell=6},
    @{Pack='caves';Cell=10}, @{Pack='base';Cell=6}
  )
  $hangingForms = @(
    @{Pack='base';Cell=2}, @{Pack='base';Cell=7}, @{Pack='terrain';Cell=11},
    @{Pack='caves';Cell=2}, @{Pack='platforms';Cell=8}
  )
  $platformForms = @(
    @{Pack='platforms';Cell=0}, @{Pack='platforms';Cell=1},
    @{Pack='platforms';Cell=3}, @{Pack='platforms';Cell=9},
    @{Pack='platforms';Cell=2}, @{Pack='platforms';Cell=10}
  )

  $paletteArgb = Get-PaletteArgb

  foreach ($levelNumber in @($Levels | Sort-Object -Unique)) {
    $levelName = 'volcano_{0:D2}' -f $levelNumber
    $resourcePath = Join-Path $root "resources\levels\$levelName.tres"
    $map = Get-MapFromResource $resourcePath
    $script:Rows = @($map.Rows)
    $script:MapWidth = [int]$map.Width; $script:MapHeight = [int]$map.Height
    $script:WorldWidth = $script:MapWidth * $tile
    $script:WorldHeight = $script:MapHeight * $tile
    $seed = 5100 + $levelNumber * 137

    $rockRegion = New-SymbolRegion @('#')
    $stoneRegion = New-SymbolRegion @('S')
    $terrain = $null; $foreground = $null
    try {
      [VolcanoRaster]::Configure($script:WorldWidth, $script:WorldHeight,
        $script:MapWidth, $script:MapHeight, (Get-SymbolGrid), $paletteArgb, $seed)
      [VolcanoRaster]::BuildDepth()
      [VolcanoRaster]::PaintMass()
      [VolcanoRaster]::PaintAshBed()

      $terrain = New-Canvas $script:WorldWidth $script:WorldHeight
      Copy-BufferToBitmap ([VolcanoRaster]::Terrain) $terrain

      $usedPositions = @{}
      $rockTop = @(Get-TopRuns '#'); $stoneTop = @(Get-TopRuns 'S')
      $rockBottom = @(Get-BottomRuns '#'); $stoneBottom = @(Get-BottomRuns 'S')

      Paint-TopMacroforms $terrain $rockTop $rockRegion $surfaceForms $packs `
        $usedPositions ($seed+11)
      Paint-TopMacroforms $terrain $stoneTop $stoneRegion $stoneForms $packs `
        $usedPositions ($seed+12)
      Paint-InteriorMacroforms $terrain '#' $rockRegion $deepForms $packs `
        $usedPositions ($seed+13)
      Paint-InteriorMacroforms $terrain 'S' $stoneRegion $stoneForms $packs `
        $usedPositions ($seed+14)
      foreach ($side in @('left','right')) {
        Paint-VerticalMacroforms $terrain (Get-VerticalRuns '#' $side) `
          $rockRegion $wallForms $packs $usedPositions ($seed+15)
        Paint-VerticalMacroforms $terrain (Get-VerticalRuns 'S' $side) `
          $stoneRegion $wallForms $packs $usedPositions ($seed+16)
      }

      [VolcanoRaster]::Terrain = (Copy-BitmapToBuffer $terrain)
      [VolcanoRaster]::PaintSurfaceFinish()
      [VolcanoRaster]::PaintLavaContact()
      [VolcanoRaster]::ApplyDepthGrade()
      Copy-BufferToBitmap ([VolcanoRaster]::Terrain) $terrain

      [VolcanoRaster]::PaintPlatformBody()
      [VolcanoRaster]::PaintFrontSilhouette()
      $foreground = New-Canvas $script:WorldWidth $script:WorldHeight
      Copy-BufferToBitmap ([VolcanoRaster]::Front) $foreground

      Paint-Platforms $foreground (Get-PlatformRuns) $platformForms $packs `
        $usedPositions ($seed+20)
      Paint-HangingForeground $foreground (@($rockBottom)+@($stoneBottom)) `
        $hangingForms $packs $usedPositions ($seed+21)
      Paint-SurfaceForeground $foreground (@($rockTop)+@($stoneTop)) `
        $ventForms $packs $usedPositions ($seed+22)

      [VolcanoRaster]::Front = (Copy-BitmapToBuffer $foreground)
      [VolcanoRaster]::PaintFrontCrown()
      [VolcanoRaster]::ClearMarkers()
      Copy-BufferToBitmap ([VolcanoRaster]::Front) $foreground

      $problem = [VolcanoRaster]::Validate()
      if (-not [string]::IsNullOrEmpty($problem)) { throw "$levelName : $problem" }

      Save-Art $terrain (Join-Path $root "assets\generated\${levelName}_terrain.png") | Out-Null
      Save-Art $foreground (Join-Path $root "assets\generated\${levelName}_foreground.png") | Out-Null

      "{0}: {1}x{2}px; terrain={3:N0}px; foreground={4:N0}px; colores={5}; variantes={6}; vetas={7:N0}" -f `
        $levelName, $script:WorldWidth, $script:WorldHeight,
        [VolcanoRaster]::TerrainPixels, [VolcanoRaster]::FrontPixels,
        [VolcanoRaster]::SampledColors, $usedPositions.Keys.Count,
        [VolcanoRaster]::ProtectedPixels
    } finally {
      if ($null -ne $terrain) { $terrain.Dispose() }
      if ($null -ne $foreground) { $foreground.Dispose() }
      $rockRegion.Dispose(); $stoneRegion.Dispose()
    }
  }
} finally {
  Close-World2Atlases $packs
}

"Mundo 3 horneado con material de basalto y las hojas autoradas"
