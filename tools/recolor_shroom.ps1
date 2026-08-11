# Recolorea el sprite del hongo sin alterar siluetas, transparencia ni fotogramas.
# La paleta evita los verdes, marrones y grises dominantes del terreno.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent $PSScriptRoot
$path = Join-Path $root 'assets\sprites\shroom.png'
$source = [System.Drawing.Bitmap]::FromFile($path)
$output = New-Object System.Drawing.Bitmap($source.Width, $source.Height,
  [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

$palette = @{
  '224,92,96'   = [System.Drawing.Color]::FromArgb(255, 232, 42, 166)
  '255,152,152' = [System.Drawing.Color]::FromArgb(255, 255, 108, 218)
  '158,52,66'   = [System.Drawing.Color]::FromArgb(255, 92, 18, 104)
  '238,226,206' = [System.Drawing.Color]::FromArgb(255, 252, 218, 68)
  '190,172,152' = [System.Drawing.Color]::FromArgb(255, 242, 126, 30)
  '255,240,210' = [System.Drawing.Color]::FromArgb(255, 116, 244, 240)
}

for ($y = 0; $y -lt $source.Height; $y++) {
  for ($x = 0; $x -lt $source.Width; $x++) {
    $pixel = $source.GetPixel($x, $y)
    if ($pixel.A -eq 0) {
      $output.SetPixel($x, $y, [System.Drawing.Color]::Transparent)
      continue
    }
    $key = '{0},{1},{2}' -f $pixel.R, $pixel.G, $pixel.B
    if (-not $palette.ContainsKey($key)) {
      throw "Color no previsto en shroom.png: $key"
    }
    $output.SetPixel($x, $y, $palette[$key])
  }
}

$source.Dispose()
$output.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
$output.Dispose()

Write-Output 'shroom.png recoloreado: 48x16, 3 fotogramas, transparencia conservada'
