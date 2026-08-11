# Rehornea los dos planos de parallax CERCANOS del bioma helado.
#
# POR QUE SE REHACEN. Los planos originales eran formas vectoriales planas: una
# sierra de triangulos y seis palos con un arco. Mientras el terreno era un tileset
# de bloques azules pasaban desapercibidos; con el terreno actual -macroformas
# dibujadas y material continuo- se convirtieron en lo peor de la pantalla.
#
# Se reconstruyen con las MISMAS seis hojas del Mundo 2 y se gradan como siluetas de
# distancia, de modo que el fondo pertenece al mismo mundo que el suelo que se pisa.
#
# Los dos planos LEJANOS (aurora y montanas) no se tocan: con panorama pintado no se
# encienden nunca, y sin el siguen siendo validos.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File tools\gen_world2_backgrounds.ps1

. "$PSScriptRoot\pixelart.ps1"
. "$PSScriptRoot\world2_atlas.ps1"

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

if (-not ('IceBackdrop' -as [type])) {
  Add-Type -Path (Join-Path $PSScriptRoot 'world2_backdrop.cs')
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
    [System.Runtime.InteropServices.Marshal]::Copy(
      $data.Scan0, $buffer, 0, $length)
    return ,$buffer
  } finally { $bitmap.UnlockBits($data) }
}

function Get-StableHash01([int]$x, [int]$y, [int]$seed) {
  $mask = 0x7FFFFFFF
  $n = ([int64]$x * 374761393L + [int64]$y * 668265263L +
    [int64]$seed * 1442695040L) -band $mask
  $n = (($n -bxor ($n -shr 13)) * 1274126177L) -band $mask
  $n = ($n -bxor ($n -shr 16)) -band $mask
  return ($n % 10000) / 10000.0
}

function ConvertTo-Argb($color) { return $color.ToArgb() }

# Perfil del horizonte. Solo armonicos ENTEROS del ancho: cualquier otra frecuencia
# deja un escalon en la costura cuando la capa se repite.
function New-Ridge([int]$width, [int]$height, [double]$base, [int]$seed) {
  $ridge = New-Object 'int[]' $width
  $phase1 = (Get-StableHash01 $seed 1 7) * 6.2831853
  $phase2 = (Get-StableHash01 $seed 2 7) * 6.2831853
  $phase3 = (Get-StableHash01 $seed 3 7) * 6.2831853
  for ($x = 0; $x -lt $width; $x++) {
    $t = 6.2831853 * $x / $width
    $wave = 0.52 * [Math]::Sin($t + $phase1) +
      0.30 * [Math]::Sin(3.0 * $t + $phase2) +
      0.18 * [Math]::Sin(5.0 * $t + $phase3)
    $y = [int][Math]::Round($base + $wave * $height * 0.16)
    $ridge[$x] = [Math]::Max(0, [Math]::Min($height - 1, $y))
  }
  return ,$ridge
}

# Coloca una macroforma y sus dos copias envolventes. Dibujar tambien en x-W y x+W es
# lo que permite que una pieza cruce la costura y siga entera al repetirse.
function Add-Silhouette($canvas, $packs, [string]$pack, [int]$cell,
    [int]$x, [int]$baseY, [int]$width, [bool]$flip) {
  $height = Get-ScaledCellHeight $packs[$pack] $cell $width
  # Una pieza que rebasa el borde superior sale con el remate cortado a escuadra, y
  # varias a la vez dibujan una linea horizontal que delata el limite de la textura.
  # Se estrecha hasta que cabe entera en vez de ajustar cada ancho a mano.
  $headroom = $baseY - 2
  while ($height -gt $headroom -and $width -gt 8) {
    $width = [int][Math]::Floor($width * 0.9)
    $height = Get-ScaledCellHeight $packs[$pack] $cell $width
  }
  foreach ($offset in @(-$canvas.Width, 0, $canvas.Width)) {
    Draw-AtlasCell $canvas $packs[$pack] $cell ($x + $offset - [int]($width / 2)) `
      ($baseY - $height) $width $null $flip
  }
}

$planes = @(
  @{
    Name = 'ice_ruins_mid'
    Width = 640; Height = 132; Base = 74.0; Seed = 4103
    # Ruinas heladas a media distancia: columnas runicas, arcos y pedestales.
    Ramp = @((New-Color 20 40 78), (New-Color 28 55 100),
             (New-Color 39 73 124), (New-Color 55 96 152))
    Crest = New-Color 96 140 186
    Second = New-Color 62 104 152
    Forms = @(
      @{Pack='climb_wood'; Cell=5;  X=54;  Width=24; Flip=$false; Sink=4}
      @{Pack='caves_crystals'; Cell=2; X=138; Width=76; Flip=$false; Sink=6}
      @{Pack='climb_wood'; Cell=7;  X=214; Width=21; Flip=$true;  Sink=3}
      @{Pack='roots_rocks'; Cell=5; X=286; Width=92; Flip=$false; Sink=8}
      @{Pack='caves_crystals'; Cell=6; X=372; Width=64; Flip=$false; Sink=5}
      @{Pack='climb_wood'; Cell=4;  X=442; Width=23; Flip=$false; Sink=4}
      @{Pack='caves_crystals'; Cell=7; X=506; Width=70; Flip=$true;  Sink=6}
      @{Pack='climb_wood'; Cell=6;  X=596; Width=25; Flip=$false; Sink=4}
    )
  },
  @{
    Name = 'ice_spires_near'
    Width = 640; Height = 112; Base = 58.0; Seed = 5171
    # Agujas y morrenas de primer termino: mas oscuras y mas contrastadas de forma.
    Ramp = @((New-Color 11 26 55), (New-Color 16 36 71),
             (New-Color 23 50 92), (New-Color 33 68 116))
    Crest = New-Color 74 116 162
    Second = New-Color 44 80 124
    Forms = @(
      @{Pack='roots_rocks'; Cell=5; X=40;  Width=118; Flip=$false; Sink=10}
      @{Pack='terrain'; Cell=8;     X=150; Width=104; Flip=$false; Sink=8}
      @{Pack='roots_rocks'; Cell=4; X=246; Width=96;  Flip=$true;  Sink=9}
      @{Pack='roots_rocks'; Cell=5; X=352; Width=86;  Flip=$true;  Sink=8}
      @{Pack='terrain'; Cell=9;     X=450; Width=110; Flip=$false; Sink=8}
      @{Pack='roots_rocks'; Cell=7; X=556; Width=92;  Flip=$false; Sink=9}
    )
  }
)

$packs = Import-World2Atlases $root
try {
  foreach ($plane in $planes) {
    $canvas = New-Canvas $plane.Width $plane.Height
    try {
      $ridge = New-Ridge $plane.Width $plane.Height $plane.Base $plane.Seed
      foreach ($form in $plane.Forms) {
        # La pieza se hunde bajo la linea del horizonte de ese punto: asi apoya en la
        # cresta en vez de flotar sobre ella.
        $baseY = $ridge[[Math]::Min($plane.Width - 1,
          [Math]::Max(0, [int]$form.X))] + [int]$form.Sink
        Add-Silhouette $canvas $packs $form.Pack ([int]$form.Cell) `
          ([int]$form.X) $baseY ([int]$form.Width) ([bool]$form.Flip)
      }

      $buffer = Copy-BitmapToBuffer $canvas
      [IceBackdrop]::Configure($buffer, $plane.Width, $plane.Height)
      $ramp = New-Object 'int[]' 4
      for ($i = 0; $i -lt 4; $i++) { $ramp[$i] = ConvertTo-Argb $plane.Ramp[$i] }
      [IceBackdrop]::Silhouette($ramp)
      [IceBackdrop]::Despeckle()
      [IceBackdrop]::RemoveSmallIslands(48, 6)
      [IceBackdrop]::FillRidge($ridge, $ramp)
      [IceBackdrop]::SnowRim((ConvertTo-Argb $plane.Crest),
        (ConvertTo-Argb $plane.Second))

      $seam = [IceBackdrop]::SeamMismatch()
      if ($seam -gt 0) {
        throw "$($plane.Name) no cierra en la costura: $seam filas"
      }
      $opaque = [IceBackdrop]::OpaquePixels()
      if ($opaque -lt ($plane.Width * $plane.Height / 6)) {
        throw "$($plane.Name) tiene demasiado poco cuerpo: $opaque px"
      }

      Copy-BufferToBitmap ([IceBackdrop]::Buf) $canvas
      $path = Join-Path $root `
        "assets\environments\ice_world\backgrounds\$($plane.Name).png"
      Save-Art $canvas $path | Out-Null
      "{0}: {1}x{2}px; opacos={3:N0}; costura=0" -f `
        $plane.Name, $plane.Width, $plane.Height, $opaque
    } finally { $canvas.Dispose() }
  }
} finally {
  Close-World2Atlases $packs
}

"Planos cercanos del hielo rehorneados desde los atlas del Mundo 2"
