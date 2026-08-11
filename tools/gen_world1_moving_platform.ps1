param(
    [ValidateRange(0, 3)]
    [int]$CellIndex = 0
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$projectRoot = Split-Path -Parent $PSScriptRoot
$sourcePath = Join-Path $projectRoot 'assets/concepts/world1_atlases/world1_climb_wood_alpha.png'
$outputPath = Join-Path $projectRoot 'assets/generated/world1_moving_platform.png'

$source = [System.Drawing.Bitmap]::new($sourcePath)
try {
    $columns = 4
    $rows = 3
    $cellWidth = [int][Math]::Floor($source.Width / $columns)
    $cellHeight = [int][Math]::Floor($source.Height / $rows)
    $cellX = $CellIndex * $cellWidth
    $alphaThreshold = 8

    # The generated atlas has generous gutters, but tall assets in row two extend
    # slightly into the nominal row-one cells. Split occupied scanlines into bands
    # and retain the band with the greatest alpha mass: the complete top-row log.
    $bands = [System.Collections.Generic.List[object]]::new()
    $bandStart = -1
    $bandEnd = -1
    $bandMass = 0

    for ($y = 0; $y -lt $cellHeight; $y++) {
        $rowMass = 0
        for ($x = $cellX; $x -lt ($cellX + $cellWidth); $x++) {
            if ($source.GetPixel($x, $y).A -gt $alphaThreshold) {
                $rowMass++
            }
        }

        if ($rowMass -gt 1) {
            if ($bandStart -lt 0) {
                $bandStart = $y
            }
            $bandEnd = $y
            $bandMass += $rowMass
        }
        elseif ($bandStart -ge 0) {
            $bands.Add([pscustomobject]@{
                Start = $bandStart
                End = $bandEnd
                Mass = $bandMass
            })
            $bandStart = -1
            $bandEnd = -1
            $bandMass = 0
        }
    }
    if ($bandStart -ge 0) {
        $bands.Add([pscustomobject]@{
            Start = $bandStart
            End = $bandEnd
            Mass = $bandMass
        })
    }
    if ($bands.Count -eq 0) {
        throw "No opaque artwork found in atlas cell $CellIndex."
    }

    $artBand = $bands | Sort-Object Mass -Descending | Select-Object -First 1
    $minX = $cellX + $cellWidth
    $maxX = -1
    $minY = $artBand.End + 1
    $maxY = -1

    for ($y = $artBand.Start; $y -le $artBand.End; $y++) {
        for ($x = $cellX; $x -lt ($cellX + $cellWidth); $x++) {
            if ($source.GetPixel($x, $y).A -gt $alphaThreshold) {
                if ($x -lt $minX) { $minX = $x }
                if ($x -gt $maxX) { $maxX = $x }
                if ($y -lt $minY) { $minY = $y }
                if ($y -gt $maxY) { $maxY = $y }
            }
        }
    }
    if ($maxX -lt $minX -or $maxY -lt $minY) {
        throw "Could not determine the alpha bounding box for atlas cell $CellIndex."
    }

    $sourceRect = [System.Drawing.Rectangle]::new(
        $minX,
        $minY,
        ($maxX - $minX + 1),
        ($maxY - $minY + 1)
    )

    $canvasWidth = 80
    $canvasHeight = 32
    $scale = [Math]::Min(
        $canvasWidth / [double]$sourceRect.Width,
        $canvasHeight / [double]$sourceRect.Height
    )
    $drawWidth = [Math]::Max(1, [int][Math]::Round($sourceRect.Width * $scale))
    $drawHeight = [Math]::Max(1, [int][Math]::Round($sourceRect.Height * $scale))
    $drawX = [int][Math]::Floor(($canvasWidth - $drawWidth) / 2.0)
    $drawY = [int][Math]::Floor(($canvasHeight - $drawHeight) / 2.0)

    $output = [System.Drawing.Bitmap]::new(
        $canvasWidth,
        $canvasHeight,
        [System.Drawing.Imaging.PixelFormat]::Format32bppArgb
    )
    try {
        $graphics = [System.Drawing.Graphics]::FromImage($output)
        try {
            $graphics.Clear([System.Drawing.Color]::Transparent)
            $graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
            $graphics.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighSpeed
            $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
            $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
            $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::None
            $graphics.DrawImage(
                $source,
                [System.Drawing.Rectangle]::new($drawX, $drawY, $drawWidth, $drawHeight),
                $sourceRect,
                [System.Drawing.GraphicsUnit]::Pixel
            )
        }
        finally {
            $graphics.Dispose()
        }

        $outputDirectory = Split-Path -Parent $outputPath
        if (-not (Test-Path -LiteralPath $outputDirectory)) {
            New-Item -ItemType Directory -Path $outputDirectory | Out-Null
        }
        $output.Save($outputPath, [System.Drawing.Imaging.ImageFormat]::Png)
    }
    finally {
        $output.Dispose()
    }

    Write-Host (
        "Generated {0} from atlas cell {1}; source bbox {2}x{3}, artwork {4}x{5} on {6}x{7}." -f
        $outputPath,
        $CellIndex,
        $sourceRect.Width,
        $sourceRect.Height,
        $drawWidth,
        $drawHeight,
        $canvasWidth,
        $canvasHeight
    )
}
finally {
    $source.Dispose()
}
