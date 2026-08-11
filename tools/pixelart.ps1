# Biblioteca compartida de pixel art.
#
# POR QUE EXISTE. El arte anterior se generaba con scripts sueltos que pintaban
# rectangulos de color plano y les echaban ruido aleatorio por encima. El resultado
# tiene el problema clasico del pixel art amateur: mucho ruido y ninguna forma. Se
# ve tosco no por falta de pixeles, sino por falta de tecnica.
#
# Lo que separa el pixel art moderno del de 1990 no es la resolucion. Son cuatro
# cosas, y las cuatro estan aqui:
#
#   1. RAMPAS CON DESPLAZAMIENTO DE TONO. Una sombra no es el color base mas oscuro:
#      es mas oscuro Y mas frio Y mas saturado. Una luz es mas clara Y mas calida Y
#      menos saturada. Bajar la luminosidad sin mas da ese gris sucio caracteristico
#      de los degradados hechos a ojo. Es la palanca de calidad mas grande de todas.
#   2. LUZ DIRECCIONAL COHERENTE. Arriba-izquierda a 45 grados en todo el juego, como
#      fija docs/ART_DIRECTION_GUIDE.md. Si cada asset se ilumina por su cuenta, el
#      conjunto no se lee como un mundo.
#   3. OCLUSION EN LOS BORDES. Oscurecer donde una superficie se encuentra con otra.
#      Es lo que da volumen y separa las piezas sin necesidad de contorno negro.
#   4. TRAMADO ORDENADO. Para pasar de un tono al siguiente sin banda dura. Con matriz
#      de Bayer, no aleatorio: el tramado aleatorio es ruido, el ordenado es textura.
#
# Uso:
#   . "$PSScriptRoot\pixelart.ps1"

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Color y rampas
# ---------------------------------------------------------------------------

function New-Color([int]$r, [int]$g, [int]$b, [int]$a = 255) {
  [System.Drawing.Color]::FromArgb($a, [Math]::Max(0,[Math]::Min(255,$r)),
    [Math]::Max(0,[Math]::Min(255,$g)), [Math]::Max(0,[Math]::Min(255,$b)))
}

function ConvertTo-Hsv($color) {
  $r = $color.R / 255.0; $g = $color.G / 255.0; $b = $color.B / 255.0
  $max = [Math]::Max($r, [Math]::Max($g, $b))
  $min = [Math]::Min($r, [Math]::Min($g, $b))
  $d = $max - $min
  $h = 0.0
  if ($d -gt 0) {
    if ($max -eq $r)     { $h = 60 * ((($g - $b) / $d) % 6) }
    elseif ($max -eq $g) { $h = 60 * ((($b - $r) / $d) + 2) }
    else                 { $h = 60 * ((($r - $g) / $d) + 4) }
  }
  if ($h -lt 0) { $h += 360 }
  $s = if ($max -eq 0) { 0.0 } else { $d / $max }
  @{ H = $h; S = $s; V = $max }
}

function ConvertFrom-Hsv([double]$h, [double]$s, [double]$v, [int]$a = 255) {
  $h = (($h % 360) + 360) % 360
  $s = [Math]::Max(0.0, [Math]::Min(1.0, $s))
  $v = [Math]::Max(0.0, [Math]::Min(1.0, $v))
  $c = $v * $s
  $x = $c * (1 - [Math]::Abs((($h / 60.0) % 2) - 1))
  $m = $v - $c
  switch ([Math]::Floor($h / 60.0)) {
    0 { $rgb = @($c, $x, 0) }
    1 { $rgb = @($x, $c, 0) }
    2 { $rgb = @(0, $c, $x) }
    3 { $rgb = @(0, $x, $c) }
    4 { $rgb = @($x, 0, $c) }
    default { $rgb = @($c, 0, $x) }
  }
  New-Color ([int](($rgb[0] + $m) * 255)) ([int](($rgb[1] + $m) * 255)) ([int](($rgb[2] + $m) * 255)) $a
}

# Rampa de N tonos a partir de un color base, con DESPLAZAMIENTO DE TONO.
#
# Es la funcion mas importante del archivo. Las sombras giran el tono hacia el azul
# (-1 en la rueda por paso) y ganan saturacion; las luces giran hacia el amarillo
# (+1 por paso) y la pierden. Eso es lo que hace que una piedra gris parezca piedra
# iluminada por un sol y no un gris al que le han bajado el brillo.
#
# `steps` = 5 devuelve indices 0..4: 0 la sombra mas profunda, 2 el color base,
# 4 la luz mas alta.
function New-Ramp {
  param(
    [Parameter(Mandatory)] $Base,
    [int] $Steps = 5,
    # Los tres numeros estan calibrados, no elegidos a ojo. La primera version usaba
    # 14 grados de tono, 0,13 de luminosidad y 0,07 de saturacion, y la tierra naranja
    # salia ROSA: el giro de tono se comia el material y la saturacion extra en sombra
    # lo remataba. La regla que funciona es que la sombra la haga sobre todo la
    # LUMINOSIDAD; el giro de tono es un condimento, no el plato.
    [double] $HueShift = 6.0,    # grados por paso
    [double] $ValueStep = 0.17,  # luminosidad por paso: es quien hace el trabajo
    [double] $SatStep = 0.035    # saturacion por paso (algo mas en sombra)
  )
  $hsv = ConvertTo-Hsv $Base
  $mid = [Math]::Floor($Steps / 2)
  $ramp = @()
  for ($i = 0; $i -lt $Steps; $i++) {
    $d = $i - $mid                      # negativo = sombra, positivo = luz
    $h = $hsv.H + ($HueShift * $d * -1) # sombra hacia el azul, luz hacia el calido
    $v = $hsv.V + ($ValueStep * $d)
    $s = $hsv.S - ($SatStep * $d)       # sombras mas saturadas, luces mas lavadas
    $ramp += (ConvertFrom-Hsv $h $s $v)
  }
  , $ramp
}

# ---------------------------------------------------------------------------
# Lienzo
# ---------------------------------------------------------------------------

function New-Canvas([int]$w, [int]$h) {
  New-Object System.Drawing.Bitmap $w, $h, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
}

function Set-Px($bmp, [int]$x, [int]$y, $color) {
  if ($x -ge 0 -and $y -ge 0 -and $x -lt $bmp.Width -and $y -lt $bmp.Height) {
    $bmp.SetPixel($x, $y, $color)
  }
}

function Get-Px($bmp, [int]$x, [int]$y) {
  if ($x -ge 0 -and $y -ge 0 -and $x -lt $bmp.Width -and $y -lt $bmp.Height) {
    return $bmp.GetPixel($x, $y)
  }
  return (New-Color 0 0 0 0)
}

function Set-Rect($bmp, [int]$x, [int]$y, [int]$w, [int]$h, $color) {
  for ($j = 0; $j -lt $h; $j++) { for ($i = 0; $i -lt $w; $i++) {
    Set-Px $bmp ($x + $i) ($y + $j) $color } }
}

function Set-Disc($bmp, [double]$cx, [double]$cy, [double]$r, $color) {
  $r2 = $r * $r
  for ($y = [int]($cy - $r - 1); $y -le [int]($cy + $r + 1); $y++) {
    for ($x = [int]($cx - $r - 1); $x -le [int]($cx + $r + 1); $x++) {
      $dx = ($x + 0.5) - $cx; $dy = ($y + 0.5) - $cy
      if (($dx * $dx + $dy * $dy) -le $r2) { Set-Px $bmp $x $y $color }
    }
  }
}

# ---------------------------------------------------------------------------
# Tramado ordenado (Bayer 4x4)
# ---------------------------------------------------------------------------

# Aleatorio produce ruido; ordenado produce textura. La diferencia se ve a simple
# vista en cuanto hay dos tonos contiguos.
$script:Bayer4 = @(
  @( 0,  8,  2, 10),
  @(12,  4, 14,  6),
  @( 3, 11,  1,  9),
  @(15,  7, 13,  5)
)

# Devuelve $true si el pixel (x,y) debe llevar el tono CLARO para una mezcla `t`
# (0 = todo oscuro, 1 = todo claro).
function Test-Dither([int]$x, [int]$y, [double]$t) {
  $threshold = ($script:Bayer4[$y % 4][$x % 4] + 0.5) / 16.0
  return ($t -gt $threshold)
}

# Rellena un rectangulo con transicion tramada entre dos tonos, en vertical.
function Set-DitherGradient {
  param($bmp, [int]$x, [int]$y, [int]$w, [int]$h, $ColorTop, $ColorBottom,
        [double]$Bias = 0.0)
  for ($j = 0; $j -lt $h; $j++) {
    $t = if ($h -le 1) { 0.5 } else { $j / [double]($h - 1) }
    $t = [Math]::Max(0.0, [Math]::Min(1.0, $t + $Bias))
    for ($i = 0; $i -lt $w; $i++) {
      $c = if (Test-Dither ($x + $i) ($y + $j) $t) { $ColorBottom } else { $ColorTop }
      Set-Px $bmp ($x + $i) ($y + $j) $c
    }
  }
}

# ---------------------------------------------------------------------------
# Ruido con forma (no aleatorio puro)
# ---------------------------------------------------------------------------

# Ruido de valor con semilla e interpolacion suave. A diferencia del `Get-Random`
# por pixel del arte anterior, esto produce MANCHAS de tamano controlable, que es lo
# que hace que la tierra parezca tierra y no television sin senal.
# `Period` distinto de 0 hace el ruido PERIODICO: se repite exactamente cada `Period`
# pixeles en las dos direcciones, asi que un tile de ese tamano encaja consigo mismo y
# con cualquier otro sin costura.
#
# Es la pieza que faltaba. Sin periodo, cada tile muestreaba una region distinta del
# ruido y la textura NO continuaba de una celda a la siguiente: el resultado era una
# rejilla visible en todo el suelo, por mucho que los colores fuesen los correctos. Lo
# que delata un tileset no es el color, es que el grano se corte en el borde.
#
# Condicion: `Period / Scale` tiene que ser ENTERO, o la rejilla del ruido no cae en el
# borde del tile y la costura vuelve. Con tiles de 32, las escalas validas son 2, 4, 8
# y 16.
function Get-ValueNoise([int]$x, [int]$y, [int]$seed, [double]$scale = 4.0,
                        [int]$period = 0) {
  $fx = $x / $scale; $fy = $y / $scale
  $x0 = [Math]::Floor($fx); $y0 = [Math]::Floor($fy)
  $tx = $fx - $x0; $ty = $fy - $y0
  $lattice = if ($period -gt 0) { [int]($period / $scale) } else { 0 }
  # Suavizado hermite: sin esto se ven los bordes de la rejilla del ruido.
  $sx = $tx * $tx * (3 - 2 * $tx)
  $sy = $ty * $ty * (3 - 2 * $ty)

  # Aritmetica en 64 bits con mascara de 32 en cada paso. Sin la mascara, PowerShell
  # promociona a Int64, el producto se desborda y el casteo a Int32 revienta.
  $h = {
    param($ix, $iy)
    $mask = 0x7FFFFFFF
    $n = [int64]$ix * 374761393L + [int64]$iy * 668265263L + [int64]$seed * 1442695040L
    $n = $n -band $mask
    $n = (($n -bxor ($n -shr 13)) * 1274126177L) -band $mask
    $n = ($n -bxor ($n -shr 16)) -band $mask
    return ($n % 10000) / 10000.0
  }
  # Envolver los indices de la rejilla: el nodo en `lattice` es el MISMO que el 0, que
  # es lo que hace que el borde derecho del tile empalme con su borde izquierdo.
  $wrap = {
    param($i)
    if ($lattice -le 0) { return $i }
    return (($i % $lattice) + $lattice) % $lattice
  }
  $wx0 = & $wrap $x0; $wx1 = & $wrap ($x0 + 1)
  $wy0 = & $wrap $y0; $wy1 = & $wrap ($y0 + 1)

  $v00 = & $h $wx0 $wy0; $v10 = & $h $wx1 $wy0
  $v01 = & $h $wx0 $wy1; $v11 = & $h $wx1 $wy1
  $a = $v00 + ($v10 - $v00) * $sx
  $b = $v01 + ($v11 - $v01) * $sx
  return $a + ($b - $a) * $sy
}

# ---------------------------------------------------------------------------
# Luz, oclusion y contorno
# ---------------------------------------------------------------------------

# Aclara el borde superior-izquierdo y oscurece el inferior-derecho de una masa
# opaca. La direccion es la del documento de arte: 45 grados arriba-izquierda, igual
# en todo el juego.
function Add-DirectionalLight {
  param($bmp, $Ramp, [int]$Depth = 2, [switch]$OnlyTop)
  $w = $bmp.Width; $h = $bmp.Height
  $src = $bmp.Clone()
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = Get-Px $src $x $y
      if ($c.A -lt 250) { continue }
      # Distancia al vacio en la direccion de la luz y en la contraria.
      $lit = $true; $shadowed = $true
      for ($d = 1; $d -le $Depth; $d++) {
        if ((Get-Px $src ($x - $d) ($y - $d)).A -ge 250) { $lit = $false }
        if ((Get-Px $src ($x + $d) ($y + $d)).A -ge 250) { $shadowed = $false }
      }
      if ($lit) {
        Set-Px $bmp $x $y $Ramp[[Math]::Min($Ramp.Count - 1, 3)]
      } elseif ($shadowed -and -not $OnlyTop) {
        Set-Px $bmp $x $y $Ramp[1]
      }
    }
  }
  $src.Dispose()
}

# Oscurece los pixeles pegados al borde de la silueta. Da volumen sin contorno negro,
# que es lo que separa el pixel art moderno del que lleva linea dura alrededor.
function Add-EdgeOcclusion {
  param($bmp, [double]$Strength = 0.72, [int]$Radius = 1)
  $src = $bmp.Clone()
  for ($y = 0; $y -lt $bmp.Height; $y++) {
    for ($x = 0; $x -lt $bmp.Width; $x++) {
      $c = Get-Px $src $x $y
      if ($c.A -lt 250) { continue }
      $exposed = 0
      for ($dy = -$Radius; $dy -le $Radius; $dy++) {
        for ($dx = -$Radius; $dx -le $Radius; $dx++) {
          if ($dx -eq 0 -and $dy -eq 0) { continue }
          if ((Get-Px $src ($x + $dx) ($y + $dy)).A -lt 250) { $exposed++ }
        }
      }
      if ($exposed -eq 0) { continue }
      $f = 1.0 - ((1.0 - $Strength) * [Math]::Min(1.0, $exposed / 3.0))
      Set-Px $bmp $x $y (New-Color ([int]($c.R * $f)) ([int]($c.G * $f)) ([int]($c.B * $f)) $c.A)
    }
  }
  $src.Dispose()
}

# Contorno de un tono de la propia rampa, no negro. El negro puro aisla el sprite del
# fondo y es la marca del pixel art de hace treinta anos.
function Add-Outline {
  param($bmp, $Color, [switch]$IncludeDiagonals)
  $src = $bmp.Clone()
  $offsets = @(@(-1,0), @(1,0), @(0,-1), @(0,1))
  if ($IncludeDiagonals) { $offsets += @(@(-1,-1), @(1,-1), @(-1,1), @(1,1)) }
  for ($y = 0; $y -lt $bmp.Height; $y++) {
    for ($x = 0; $x -lt $bmp.Width; $x++) {
      if ((Get-Px $src $x $y).A -ge 250) { continue }
      foreach ($o in $offsets) {
        if ((Get-Px $src ($x + $o[0]) ($y + $o[1])).A -ge 250) {
          Set-Px $bmp $x $y $Color
          break
        }
      }
    }
  }
  $src.Dispose()
}

# ---------------------------------------------------------------------------
# Guardado y utilidades de revision
# ---------------------------------------------------------------------------

function Save-Art($bmp, [string]$path) {
  $dir = Split-Path $path -Parent
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  "{0,-46} {1,4} x {2,-4} {3,6} bytes" -f (Split-Path $path -Leaf), $bmp.Width, $bmp.Height, (Get-Item $path).Length
}

# Amplia una imagen con vecino mas proximo, para poder juzgarla en pantalla. A tamano
# real un fallo de 2 px es invisible; ampliada salta a la vista.
function Export-Zoom {
  param([string]$Source, [string]$Target, [int]$Scale = 4, $Background = $null)
  $src = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Source))
  $out = New-Object System.Drawing.Bitmap ($src.Width * $Scale), ($src.Height * $Scale)
  $g = [System.Drawing.Graphics]::FromImage($out)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  if ($null -ne $Background) { $g.Clear($Background) }
  $g.DrawImage($src, 0, 0, $out.Width, $out.Height)
  $g.Dispose()
  $out.Save($Target, [System.Drawing.Imaging.ImageFormat]::Png)
  $out.Dispose(); $src.Dispose()
}
