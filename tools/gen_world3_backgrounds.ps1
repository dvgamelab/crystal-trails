# Panorama y planos de parallax de las Tierras Volcanicas.
#
# Produce tres piezas, con el mismo reparto que acabo funcionando en el hielo:
#
#   volcano_sky.png          840x360  panorama de caldera, fijo a la pantalla
#   volcano_ridge_mid.png    640x132  conos secundarios y ruinas, scroll 0,18
#   volcano_flows_near.png   640x112  coladas solidificadas, scroll 0,38
#
# El panorama resuelve cielo, resplandor y cordillera; los dos planos cercanos cruzan
# por delante y aportan el movimiento. Los planos LEJANOS no existen a proposito: con
# panorama pintado dibujarian un segundo horizonte a distinta altura, que es
# exactamente el fallo que hubo que corregir en el hielo.
#
# El cielo mide 840 px de ancho para cubrir 21:9 a escala 1:1, igual que el del hielo.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File tools\gen_world3_backgrounds.ps1

. "$PSScriptRoot\pixelart.ps1"
. "$PSScriptRoot\world2_atlas.ps1"

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$outputDirectory = Join-Path $root 'assets\environments\volcano\backgrounds'

if (-not ('VolcanoBackdrop' -as [type])) {
  Add-Type -Path (Join-Path $PSScriptRoot 'world3_backdrop.cs')
}

function ConvertTo-IntArray($colors) {
  $values = New-Object 'int[]' $colors.Count
  for ($i = 0; $i -lt $colors.Count; $i++) { $values[$i] = $colors[$i].ToArgb() }
  return ,$values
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

function Get-Hash01([int]$x, [int]$y, [int]$seed) {
  $mask = 0x7FFFFFFF
  $n = ([int64]$x * 374761393L + [int64]$y * 668265263L +
    [int64]$seed * 1442695040L) -band $mask
  $n = (($n -bxor ($n -shr 13)) * 1274126177L) -band $mask
  $n = ($n -bxor ($n -shr 16)) -band $mask
  return ($n % 10000) / 10000.0
}

# Solo armonicos ENTEROS del ancho: cualquier otra frecuencia deja un escalon en la
# costura cuando la capa se repite.
function New-Ridge([int]$width, [int]$height, [double]$base, [int]$seed) {
  $ridge = New-Object 'int[]' $width
  $p1 = (Get-Hash01 $seed 1 7) * 6.2831853
  $p2 = (Get-Hash01 $seed 2 7) * 6.2831853
  $p3 = (Get-Hash01 $seed 3 7) * 6.2831853
  for ($x = 0; $x -lt $width; $x++) {
    $t = 6.2831853 * $x / $width
    $wave = 0.52 * [Math]::Sin($t + $p1) + 0.30 * [Math]::Sin(3.0 * $t + $p2) +
      0.18 * [Math]::Sin(5.0 * $t + $p3)
    $y = [int][Math]::Round($base + $wave * $height * 0.16)
    $ridge[$x] = [Math]::Max(0, [Math]::Min($height - 1, $y))
  }
  return ,$ridge
}

function Add-Silhouette($canvas, $packs, [string]$pack, [int]$cell,
    [int]$x, [int]$baseY, [int]$width, [bool]$flip) {
  $height = Get-ScaledCellHeight $packs[$pack] $cell $width
  # Se estrecha hasta caber entera: varias piezas cortadas a escuadra por el borde
  # superior dibujan una linea horizontal que delata el limite de la textura.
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

if (-not (Test-Path $outputDirectory)) {
  New-Item -ItemType Directory -Force -Path $outputDirectory | Out-Null
}

# ---------------------------------------------------------------------------
# Panorama
# ---------------------------------------------------------------------------

# EL CIELO ERA UNA NOCHE ESTRELLADA. La rampa iba de indigo a ciruela y las pavesas
# se sembraban uniformes por todo el plano, un pixel cada mil: eso no son pavesas,
# es un campo de estrellas, y sobre una roca lavanda remataba la lectura de mundo
# helado. Ahora la rampa entra por marron de ceniza y sale por rojo de fragua, sin un
# solo tono azul, y las pavesas suben en trazos cortos desde el horizonte.
$skyRamp = @(
  (New-Color 20 12 14), (New-Color 34 18 18), (New-Color 52 24 22),
  (New-Color 74 32 26), (New-Color 100 42 30), (New-Color 132 58 34)
)
$emberRamp = @(
  (New-Color 150 44 20), (New-Color 214 84 20), (New-Color 248 140 36),
  (New-Color 255 206 110)
)
$coneRamp = @(
  (New-Color 14 10 12), (New-Color 24 17 18), (New-Color 36 26 25)
)

$skyWidth = 840; $skyHeight = 360
$skyBuffer = New-Object 'int[]' ($skyWidth * $skyHeight)
[VolcanoBackdrop]::Configure($skyBuffer, $skyWidth, $skyHeight, 6203)
[VolcanoBackdrop]::PaintSky((ConvertTo-IntArray $skyRamp),
  (ConvertTo-IntArray $emberRamp), 0.74)
# Tres conos a distinta distancia. El grande no va centrado: un volcan en el eje de
# la pantalla se lee como un icono, no como un paisaje.
[VolcanoBackdrop]::PaintCone(232, 292, 104, 96,
  (ConvertTo-IntArray $coneRamp), (ConvertTo-IntArray $emberRamp))
[VolcanoBackdrop]::PaintCone(604, 286, 74, 62,
  (ConvertTo-IntArray $coneRamp), (ConvertTo-IntArray $emberRamp))
[VolcanoBackdrop]::PaintCone(742, 290, 52, 40,
  (ConvertTo-IntArray $coneRamp), (ConvertTo-IntArray $emberRamp))

$sky = New-Canvas $skyWidth $skyHeight
try {
  Copy-BufferToBitmap ([VolcanoBackdrop]::Buf) $sky
  Save-Art $sky (Join-Path $outputDirectory 'volcano_sky.png') | Out-Null
  "volcano_sky: {0}x{1}px" -f $skyWidth, $skyHeight
} finally { $sky.Dispose() }

# ---------------------------------------------------------------------------
# Planos cercanos
# ---------------------------------------------------------------------------

$planes = @(
  @{
    Name = 'volcano_ridge_mid'
    Width = 640; Height = 132; Base = 74.0; Seed = 6301
    Ramp = @((New-Color 26 16 16), (New-Color 38 24 22),
             (New-Color 52 33 28), (New-Color 68 44 36))
    Crest = New-Color 214 92 26
    Second = New-Color 118 44 24
    Forms = @(
      @{Pack='terrain'; Cell=6;  X=58;  Width=44; Flip=$false; Sink=4}
      @{Pack='caves';   Cell=1;  X=150; Width=86; Flip=$false; Sink=7}
      @{Pack='vents';   Cell=0;  X=262; Width=96; Flip=$false; Sink=8}
      @{Pack='strata';  Cell=7;  X=372; Width=88; Flip=$true;  Sink=7}
      @{Pack='vents';   Cell=2;  X=478; Width=92; Flip=$false; Sink=8}
      @{Pack='terrain'; Cell=10; X=584; Width=46; Flip=$true;  Sink=4}
    )
  },
  @{
    Name = 'volcano_flows_near'
    Width = 640; Height = 112; Base = 58.0; Seed = 6427
    Ramp = @((New-Color 12 8 9), (New-Color 20 14 14),
             (New-Color 30 21 20), (New-Color 42 30 27))
    Crest = New-Color 176 68 20
    Second = New-Color 96 34 18
    Forms = @(
      @{Pack='strata'; Cell=4; X=48;  Width=112; Flip=$false; Sink=10}
      @{Pack='strata'; Cell=9; X=168; Width=104; Flip=$true;  Sink=9}
      @{Pack='vents';  Cell=8; X=282; Width=94;  Flip=$false; Sink=9}
      @{Pack='strata'; Cell=5; X=392; Width=98;  Flip=$true;  Sink=9}
      @{Pack='vents';  Cell=3; X=506; Width=106; Flip=$false; Sink=10}
      @{Pack='strata'; Cell=4; X=612; Width=88;  Flip=$true;  Sink=9}
    )
  }
)

$atlasDefinitions = [ordered]@{
  terrain='assets\concepts\world3_atlases\world3_terrain_alpha.png'
  strata='assets\concepts\world3_atlases\world3_strata_alpha.png'
  vents='assets\concepts\world3_atlases\world3_vents_alpha.png'
  caves='assets\concepts\world3_atlases\world3_caves_alpha.png'
}

$packs = @{}
try {
  foreach ($definition in $atlasDefinitions.GetEnumerator()) {
    $packs[$definition.Key] = Import-AtlasPack $root $definition.Key $definition.Value
  }

  foreach ($plane in $planes) {
    $canvas = New-Canvas $plane.Width $plane.Height
    try {
      $ridge = New-Ridge $plane.Width $plane.Height $plane.Base $plane.Seed
      foreach ($form in $plane.Forms) {
        $baseY = $ridge[[Math]::Min($plane.Width - 1,
          [Math]::Max(0, [int]$form.X))] + [int]$form.Sink
        Add-Silhouette $canvas $packs $form.Pack ([int]$form.Cell) `
          ([int]$form.X) $baseY ([int]$form.Width) ([bool]$form.Flip)
      }

      $buffer = Copy-BitmapToBuffer $canvas
      [VolcanoBackdrop]::Configure($buffer, $plane.Width, $plane.Height, $plane.Seed)
      $ramp = ConvertTo-IntArray $plane.Ramp
      [VolcanoBackdrop]::Silhouette($ramp)
      [VolcanoBackdrop]::Despeckle()
      [VolcanoBackdrop]::RemoveSmallIslands(48, 6)
      [VolcanoBackdrop]::FillRidge($ridge, $ramp)
      [VolcanoBackdrop]::EmberRim($plane.Crest.ToArgb(), $plane.Second.ToArgb())

      $seam = [VolcanoBackdrop]::SeamMismatch()
      if ($seam -gt 0) { throw ("{0} no cierra: {1} filas; primera {2}; izq {3:X8} der {4:X8}" -f $plane.Name, $seam, [VolcanoBackdrop]::SeamFirstRow, [VolcanoBackdrop]::SeamLeft, [VolcanoBackdrop]::SeamRight) }
      $opaque = [VolcanoBackdrop]::OpaquePixels()
      if ($opaque -lt ($plane.Width * $plane.Height / 6)) {
        throw "$($plane.Name) tiene demasiado poco cuerpo: $opaque px"
      }

      Copy-BufferToBitmap ([VolcanoBackdrop]::Buf) $canvas
      Save-Art $canvas (Join-Path $outputDirectory "$($plane.Name).png") | Out-Null
      "{0}: {1}x{2}px; opacos={3:N0}; costura=0" -f `
        $plane.Name, $plane.Width, $plane.Height, $opaque
    } finally { $canvas.Dispose() }
  }
} finally {
  Close-World2Atlases $packs
}

"Fondo del Mundo 3 generado en assets/environments/volcano/backgrounds"
