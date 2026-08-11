# Lectura y estampado de las seis hojas macro del Mundo 2.
#
# Vive aparte porque lo usan dos generadores con destinos distintos: el terreno de
# los diez mapas (`gen_world2_art.ps1`) y los planos de parallax del bioma
# (`gen_world2_backgrounds.ps1`). Tener una sola copia evita que un atlas se lea
# con reglas distintas segun quien lo pida.
#
# Uso:
#   . "$PSScriptRoot\world2_atlas.ps1"

$ErrorActionPreference = 'Stop'

$script:World2AtlasDefinitions = [ordered]@{
  base='assets\concepts\world2_atlases\world2_base_alpha.png'
  terrain='assets\concepts\world2_atlases\world2_terrain_alpha.png'
  roots_rocks='assets\concepts\world2_atlases\world2_roots_rocks_alpha.png'
  vegetation='assets\concepts\world2_atlases\world2_vegetation_alpha.png'
  climb_wood='assets\concepts\world2_atlases\world2_climb_wood_alpha.png'
  caves_crystals='assets\concepts\world2_atlases\world2_caves_crystals_alpha.png'
}

# Recorta la celda (columna,fila) al rectangulo real de sus pixeles opacos. Las hojas
# dejan calles anchas entre piezas; sin este ajuste cada macroforma llegaria rodeada
# de un margen transparente que falsea su escala al reescalarla.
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

function Import-AtlasPack([string]$root, [string]$name, [string]$relativePath) {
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

function Import-World2Atlases([string]$root) {
  $packs = @{}
  foreach ($definition in $script:World2AtlasDefinitions.GetEnumerator()) {
    $packs[$definition.Key] = Import-AtlasPack $root $definition.Key $definition.Value
  }
  return $packs
}

function Close-AtlasPack($pack) {
  foreach ($cell in $pack.Cells) { $cell.Dispose() }
}

function Close-World2Atlases($packs) {
  foreach ($pack in $packs.Values) { Close-AtlasPack $pack }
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
