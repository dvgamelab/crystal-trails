param(
  [string] $Output = ''
)

# Genera la hoja de cinco estados del Guardian Tortuga del Mundo 1.
#
# El sprite anterior era una cupula casi plana de nueve colores. Esta version conserva
# el contrato jugable (cinco fotogramas, en el mismo orden), pero cada estado tiene una
# silueta propia y materiales que pertenecen al bosque: piedra antigua, tierra, musgo,
# raices y el mismo cian funcional del sendero de cristal.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File .\tools\gen_boss_turtle.ps1
#
# Salida:
#   assets/sprites/boss_turtle.png, 320 x 48, cinco frames de 64 x 48.

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\pixelart.ps1"

$root = Split-Path $PSScriptRoot -Parent
if ([string]::IsNullOrWhiteSpace($Output)) {
  $Output = Join-Path $root 'assets\sprites\boss_turtle.png'
} elseif (-not [System.IO.Path]::IsPathRooted($Output)) {
  $Output = Join-Path $root $Output
}

$FrameWidth = 64
$FrameHeight = 48
$FrameCount = 5

# Paleta del Mundo 1 (assets/palettes/forest.gpl). No se introducen colores ajenos:
# la riqueza sale de combinar materiales, no de inflar la paleta.
$OUTLINE       = New-Color  26  20  32
$CRYSTAL_DARK  = New-Color  12  40  44
$VOID_DARK     = New-Color   9  16  28
$BODY_DARK     = New-Color  60 133  56
$BODY          = New-Color  92 176  74
$DIRT_DARK     = New-Color  92  61  43
$DIRT          = New-Color 122  84  58
$STONE_DARK    = New-Color  74  80  94
$STONE         = New-Color 110 116 130
$STONE_LIGHT   = New-Color 140 146 160
$ROOT_DARK     = New-Color 110  74  46
$ROOT_COLOR    = New-Color 150 106  66
$MOSS_DARK     = New-Color  60 133  56
$MOSS          = New-Color  92 176  74
$CYAN_DARK     = New-Color  29 138 128
$CYAN          = New-Color  47 184 168
$CRYSTAL       = New-Color 126 242 225
$CRYSTAL_LIGHT = New-Color 199 250 243
$ACCENT        = New-Color 242 225  76
$WHITE         = New-Color 255 255 255

function Set-Ellipse {
  param($Bmp, [int]$Cx, [int]$Cy, [int]$Rx, [int]$Ry, $Color)
  for ($y = $Cy - $Ry; $y -le $Cy + $Ry; $y++) {
    for ($x = $Cx - $Rx; $x -le $Cx + $Rx; $x++) {
      $dx = (($x + 0.5) - $Cx) / [double]$Rx
      $dy = (($y + 0.5) - $Cy) / [double]$Ry
      if (($dx * $dx + $dy * $dy) -le 1.0) {
        Set-Px $Bmp $x $y $Color
      }
    }
  }
}

function Set-Line {
  param($Bmp, [int]$X0, [int]$Y0, [int]$X1, [int]$Y1, $Color)
  $dx = [Math]::Abs($X1 - $X0)
  $sx = if ($X0 -lt $X1) { 1 } else { -1 }
  $dy = -[Math]::Abs($Y1 - $Y0)
  $sy = if ($Y0 -lt $Y1) { 1 } else { -1 }
  $err = $dx + $dy
  while ($true) {
    Set-Px $Bmp $X0 $Y0 $Color
    if ($X0 -eq $X1 -and $Y0 -eq $Y1) { break }
    $e2 = 2 * $err
    if ($e2 -ge $dy) { $err += $dy; $X0 += $sx }
    if ($e2 -le $dx) { $err += $dx; $Y0 += $sy }
  }
}

function Set-ThickLine {
  param($Bmp, [int]$X0, [int]$Y0, [int]$X1, [int]$Y1, $Color,
        [int]$Radius = 1)
  for ($oy = -$Radius; $oy -le $Radius; $oy++) {
    for ($ox = -$Radius; $ox -le $Radius; $ox++) {
      if ([Math]::Abs($ox) + [Math]::Abs($oy) -le $Radius) {
        Set-Line $Bmp ($X0 + $ox) ($Y0 + $oy) ($X1 + $ox) ($Y1 + $oy) $Color
      }
    }
  }
}

function Set-Diamond {
  param($Bmp, [int]$Cx, [int]$Cy, [int]$Radius, $Color)
  for ($y = -$Radius; $y -le $Radius; $y++) {
    $half = $Radius - [Math]::Abs($y)
    Set-Rect $Bmp ($Cx - $half) ($Cy + $y) (2 * $half + 1) 1 $Color
  }
}

function Draw-ContactShadow {
  param($Bmp, [int]$Ox, [int]$Left = 7, [int]$Right = 57)
  Set-Ellipse $Bmp ($Ox + [int](($Left + $Right) / 2)) 44 `
      ([int](($Right - $Left) / 2)) 3 $VOID_DARK
  Set-Rect $Bmp ($Ox + $Left + 7) 44 ($Right - $Left - 13) 2 $VOID_DARK
}

function Draw-Foot {
  param($Bmp, [int]$Ox, [int]$Cx, [int]$Cy, [switch]$Forward)
  $x = $Ox + $Cx
  Set-Ellipse $Bmp $x $Cy 8 5 $OUTLINE
  Set-Ellipse $Bmp ($x - 1) ($Cy - 1) 6 3 $BODY_DARK
  Set-Rect $Bmp ($x - 5) ($Cy - 3) 9 3 $BODY
  $toe = if ($Forward) { 1 } else { -1 }
  Set-Rect $Bmp ($x + 4 * $toe) ($Cy + 1) 2 2 $STONE_LIGHT
  Set-Rect $Bmp ($x + 1 * $toe) ($Cy + 2) 2 1 $STONE_LIGHT
}

function Draw-Head {
  param($Bmp, [int]$Ox, [int]$Cx, [int]$Cy, [switch]$Hurt)
  $x = $Ox + $Cx
  # Cuello detras de la cabeza y del caparazon.
  Set-Rect $Bmp ($x - 9) ($Cy - 4) 10 9 $OUTLINE
  Set-Rect $Bmp ($x - 8) ($Cy - 3) 9 7 $BODY_DARK
  Set-Ellipse $Bmp $x $Cy 8 7 $OUTLINE
  Set-Ellipse $Bmp ($x - 1) ($Cy - 1) 6 5 $BODY_DARK
  Set-Rect $Bmp ($x - 5) ($Cy - 4) 9 5 $BODY
  # Hocico cuadrado: segunda senal de orientacion, tambien sin depender del color.
  Set-Rect $Bmp ($x + 3) ($Cy - 1) 5 4 $OUTLINE
  Set-Rect $Bmp ($x + 3) ($Cy - 1) 4 2 $BODY
  if ($Hurt) {
    # Ojo cerrado y boca caida.
    Set-Line $Bmp ($x + 1) ($Cy - 3) ($x + 4) ($Cy - 2) $OUTLINE
    Set-Line $Bmp ($x + 3) ($Cy + 2) ($x + 6) ($Cy + 1) $OUTLINE
  } else {
    Set-Rect $Bmp ($x + 1) ($Cy - 4) 3 3 $CRYSTAL_DARK
    Set-Px $Bmp ($x + 2) ($Cy - 4) $ACCENT
    Set-Px $Bmp ($x + 3) ($Cy - 4) $WHITE
    Set-Px $Bmp ($x + 6) ($Cy + 1) $CRYSTAL_DARK
  }
}

function Draw-Tail {
  param($Bmp, [int]$Ox, [int]$Y, [switch]$Raised)
  $tipY = if ($Raised) { $Y - 3 } else { $Y + 2 }
  Set-ThickLine $Bmp ($Ox + 10) $Y ($Ox + 4) $tipY $OUTLINE 2
  Set-ThickLine $Bmp ($Ox + 10) ($Y - 1) ($Ox + 5) $tipY $BODY_DARK 1
  Set-Px $Bmp ($Ox + 4) $tipY $BODY
}

function Draw-MossClump {
  param($Bmp, [int]$Ox, [int]$Cx, [int]$Cy, [int]$Rx, [int]$Ry)
  $x = $Ox + $Cx
  Set-Ellipse $Bmp $x $Cy ($Rx + 1) ($Ry + 1) $MOSS_DARK
  Set-Ellipse $Bmp ($x - 1) ($Cy - 1) $Rx $Ry $MOSS
  Set-Rect $Bmp ($x - $Rx + 1) ($Cy - $Ry) ([Math]::Max(2, $Rx - 1)) 1 $STONE_LIGHT
}

function Draw-Root {
  param($Bmp, [int]$Ox, [int]$X0, [int]$Y0, [int]$X1, [int]$Y1)
  Set-ThickLine $Bmp ($Ox + $X0) $Y0 ($Ox + $X1) $Y1 $ROOT_DARK 2
  Set-Line $Bmp ($Ox + $X0) ($Y0 - 1) ($Ox + $X1) ($Y1 - 1) $ROOT_COLOR
}

function Draw-FullShell {
  param($Bmp, [int]$Ox, [int]$Cx, [int]$Cy, [int]$Variant = 0,
        [switch]$Damaged)
  $x = $Ox + $Cx

  # Silueta de boveda, estrato terroso y masa de piedra. Las elipses se solapan para
  # que el borde no parezca un bloque rectangular.
  Set-Ellipse $Bmp $x $Cy 27 18 $OUTLINE
  Set-Ellipse $Bmp $x ($Cy - 1) 25 16 $DIRT_DARK
  Set-Ellipse $Bmp $x ($Cy - 3) 23 13 $STONE_DARK
  Set-Ellipse $Bmp ($x - 2) ($Cy - 5) 20 10 $STONE
  Set-Ellipse $Bmp ($x - 6) ($Cy - 8) 11 5 $STONE_LIGHT

  # Franja de tierra compactada visible bajo las placas de piedra.
  Set-Ellipse $Bmp $x ($Cy + 8) 22 7 $DIRT
  Set-Rect $Bmp ($x - 19) ($Cy + 5) 38 3 $DIRT
  Set-Line $Bmp ($x - 20) ($Cy + 5) ($x + 19) ($Cy + 5) $DIRT_DARK

  # Placas radiales del caparazon. Las juntas oscuras y su pequeno bisel claro hacen
  # que se lean como piedra encajada, no como estampado encima de una pelota.
  Set-Line $Bmp $x ($Cy - 15) ($x - 1) ($Cy + 5) $DIRT_DARK
  Set-Line $Bmp ($x - 1) ($Cy + 5) ($x - 14) ($Cy + 12) $DIRT_DARK
  Set-Line $Bmp ($x - 1) ($Cy + 5) ($x + 14) ($Cy + 12) $DIRT_DARK
  Set-Line $Bmp ($x - 1) ($Cy + 5) ($x - 17) ($Cy - 2) $DIRT_DARK
  Set-Line $Bmp ($x - 1) ($Cy + 5) ($x + 18) ($Cy - 4) $DIRT_DARK
  Set-Line $Bmp ($x + 1) ($Cy - 13) ($x + 1) ($Cy + 3) $STONE_LIGHT
  Set-Line $Bmp ($x - 13) ($Cy - 1) ($x - 3) ($Cy + 4) $STONE_LIGHT

  # Desconchones: formas pequenas agrupadas, nunca ruido por pixel.
  Set-Rect $Bmp ($x - 17) ($Cy - 7) 5 2 $STONE_LIGHT
  Set-Rect $Bmp ($x - 19) ($Cy - 5) 3 2 $STONE
  Set-Rect $Bmp ($x + 10) ($Cy - 10) 5 2 $STONE_DARK
  Set-Rect $Bmp ($x + 15) ($Cy - 8) 3 2 $DIRT
  Set-Rect $Bmp ($x + 8) ($Cy + 7) 5 2 $ROOT_DARK
  Set-Px $Bmp ($x - 11) ($Cy + 9) $STONE_LIGHT
  Set-Px $Bmp ($x - 9) ($Cy + 10) $STONE_DARK

  # Raices que abrazan la boveda y unen visualmente piedra con tierra.
  if ($Variant % 2 -eq 0) {
    Draw-Root $Bmp $Ox ($Cx - 22) ($Cy - 2) ($Cx - 9) ($Cy + 9)
    Draw-Root $Bmp $Ox ($Cx + 16) ($Cy - 8) ($Cx + 8) ($Cy + 11)
  } else {
    Draw-Root $Bmp $Ox ($Cx - 18) ($Cy - 9) ($Cx - 8) ($Cy + 11)
    Draw-Root $Bmp $Ox ($Cx + 21) ($Cy - 1) ($Cx + 10) ($Cy + 9)
  }

  # Musgo superior y dos caidas verticales: rompe la curva perfecta del caparazon.
  Draw-MossClump $Bmp $Ox ($Cx - 13) ($Cy - 14) 6 3
  Draw-MossClump $Bmp $Ox ($Cx - 4) ($Cy - 17) 6 3
  Draw-MossClump $Bmp $Ox ($Cx + 7) ($Cy - 15) 5 3
  Set-ThickLine $Bmp ($x - 18) ($Cy - 12) ($x - 19) ($Cy - 4) $MOSS_DARK 1
  Set-Line $Bmp ($x - 18) ($Cy - 12) ($x - 19) ($Cy - 5) $MOSS
  Set-ThickLine $Bmp ($x + 12) ($Cy - 13) ($x + 15) ($Cy - 7) $MOSS_DARK 1
  Set-Px $Bmp ($x + 15) ($Cy - 6) $MOSS

  if ($Damaged) {
    # La grieta tiene contorno, luz calida y cambia la silueta con escombros. Incluso
    # en monocromo se distingue por su trazo quebrado y por la cabeza abatida.
    Set-ThickLine $Bmp ($x - 4) ($Cy - 14) ($x + 2) ($Cy - 4) $OUTLINE 1
    Set-ThickLine $Bmp ($x + 2) ($Cy - 4) ($x - 2) ($Cy + 4) $OUTLINE 1
    Set-ThickLine $Bmp ($x - 2) ($Cy + 4) ($x + 6) ($Cy + 12) $OUTLINE 1
    Set-Line $Bmp ($x - 4) ($Cy - 13) ($x + 2) ($Cy - 4) $ACCENT
    Set-Line $Bmp ($x + 2) ($Cy - 4) ($x - 2) ($Cy + 4) $CRYSTAL
    Set-Line $Bmp ($x - 2) ($Cy + 4) ($x + 6) ($Cy + 11) $ACCENT
    Set-Rect $Bmp ($x - 24) ($Cy - 13) 3 3 $STONE
    Set-Rect $Bmp ($x + 22) ($Cy - 9) 2 2 $MOSS
  }
}

function Draw-WalkFrame {
  param($Bmp, [int]$Index)
  $ox = $Index * $FrameWidth
  Draw-ContactShadow $Bmp $ox
  if ($Index -eq 0) {
    Draw-Tail $Bmp $ox 29 -Raised
    Draw-Foot $Bmp $ox 16 40
    Draw-Foot $Bmp $ox 44 39 -Forward
    Draw-Head $Bmp $ox 55 31
    Draw-FullShell $Bmp $ox 31 24 0
  } else {
    Draw-Tail $Bmp $ox 31
    Draw-Foot $Bmp $ox 14 38
    Draw-Foot $Bmp $ox 45 41 -Forward
    Draw-Head $Bmp $ox 55 32
    Draw-FullShell $Bmp $ox 31 25 1
  }
}

function Draw-ClosedFrame {
  param($Bmp)
  $ox = 2 * $FrameWidth
  Draw-ContactShadow $Bmp $ox 4 60
  # Compacto y bajo: cabeza, cola y patas desaparecen por completo.
  Set-Ellipse $Bmp ($ox + 32) 27 28 17 $OUTLINE
  Set-Ellipse $Bmp ($ox + 32) 26 26 15 $DIRT_DARK
  Set-Ellipse $Bmp ($ox + 32) 23 24 12 $STONE_DARK
  Set-Ellipse $Bmp ($ox + 29) 20 20 9 $STONE
  Set-Ellipse $Bmp ($ox + 24) 17 10 4 $STONE_LIGHT
  Set-Ellipse $Bmp ($ox + 32) 35 21 6 $DIRT
  Set-Line $Bmp ($ox + 10) 34 ($ox + 54) 34 $DIRT_DARK
  # Cierre central en forma de cerradura/espiral.
  Set-ThickLine $Bmp ($ox + 32) 11 ($ox + 32) 35 $DIRT_DARK 1
  Set-Line $Bmp ($ox + 33) 12 ($ox + 33) 33 $STONE_LIGHT
  Set-Line $Bmp ($ox + 32) 26 ($ox + 21) 34 $DIRT_DARK
  Set-Line $Bmp ($ox + 32) 26 ($ox + 44) 34 $DIRT_DARK
  Draw-Root $Bmp $ox 9 27 23 38
  Draw-Root $Bmp $ox 55 26 42 38
  Draw-MossClump $Bmp $ox 18 13 6 3
  Draw-MossClump $Bmp $ox 29 10 7 3
  Draw-MossClump $Bmp $ox 41 13 6 3
  Set-ThickLine $Bmp ($ox + 12) 17 ($ox + 11) 25 $MOSS_DARK 1
  Set-ThickLine $Bmp ($ox + 48) 16 ($ox + 51) 23 $MOSS_DARK 1
}

function Draw-VulnerableFrame {
  param($Bmp)
  $ox = 3 * $FrameWidth
  Draw-ContactShadow $Bmp $ox 4 60
  Draw-Foot $Bmp $ox 17 41
  Draw-Foot $Bmp $ox 47 41 -Forward
  Draw-Head $Bmp $ox 56 33

  # Cuenco inferior del caparazon.
  Set-Ellipse $Bmp ($ox + 32) 33 26 12 $OUTLINE
  Set-Ellipse $Bmp ($ox + 32) 32 24 10 $DIRT_DARK
  Set-Ellipse $Bmp ($ox + 32) 34 21 7 $DIRT
  Set-Line $Bmp ($ox + 10) 31 ($ox + 54) 31 $ROOT_DARK

  # Cavidad central antes de las dos valvas; el hueco oscuro hace legible la apertura
  # incluso si el usuario no distingue el cian.
  Set-Diamond $Bmp ($ox + 32) 27 11 $CRYSTAL_DARK
  Set-Diamond $Bmp ($ox + 32) 27 8 $CYAN_DARK

  # Dos placas levantadas, con un hueco real entre ambas.
  Set-Ellipse $Bmp ($ox + 17) 17 14 11 $OUTLINE
  Set-Ellipse $Bmp ($ox + 17) 16 12 9 $STONE_DARK
  Set-Ellipse $Bmp ($ox + 14) 14 9 6 $STONE
  Set-Rect $Bmp ($ox + 7) 10 8 3 $STONE_LIGHT
  Set-Line $Bmp ($ox + 19) 8 ($ox + 24) 24 $DIRT_DARK
  Set-Line $Bmp ($ox + 18) 9 ($ox + 23) 22 $ROOT_COLOR

  Set-Ellipse $Bmp ($ox + 47) 17 14 11 $OUTLINE
  Set-Ellipse $Bmp ($ox + 47) 16 12 9 $STONE_DARK
  Set-Ellipse $Bmp ($ox + 43) 14 9 6 $STONE
  Set-Rect $Bmp ($ox + 38) 10 8 3 $STONE_LIGHT
  Set-Line $Bmp ($ox + 45) 8 ($ox + 40) 24 $DIRT_DARK
  Set-Line $Bmp ($ox + 46) 9 ($ox + 41) 22 $ROOT_COLOR

  Draw-MossClump $Bmp $ox 11 8 5 3
  Draw-MossClump $Bmp $ox 22 7 4 2
  Draw-MossClump $Bmp $ox 42 7 5 3
  Draw-MossClump $Bmp $ox 53 9 4 2

  # Nucleo: diamante, halo pixelado y brillo arriba-izquierda.
  Set-Rect $Bmp ($ox + 31) 14 3 2 $CYAN
  Set-Rect $Bmp ($ox + 20) 26 4 2 $CYAN_DARK
  Set-Rect $Bmp ($ox + 41) 26 4 2 $CYAN_DARK
  Set-Rect $Bmp ($ox + 31) 38 3 2 $CYAN_DARK
  Set-Diamond $Bmp ($ox + 32) 27 7 $OUTLINE
  Set-Diamond $Bmp ($ox + 32) 27 6 $CYAN
  Set-Diamond $Bmp ($ox + 32) 26 4 $CRYSTAL
  Set-Diamond $Bmp ($ox + 31) 24 2 $CRYSTAL_LIGHT
  Set-Rect $Bmp ($ox + 30) 23 2 2 $WHITE
}

function Draw-HurtFrame {
  param($Bmp)
  $ox = 4 * $FrameWidth
  Draw-ContactShadow $Bmp $ox 3 60
  # Patas abiertas y cabeza baja: cambia la postura, no solo el color.
  Draw-Tail $Bmp $ox 32 -Raised
  Draw-Foot $Bmp $ox 13 42
  Draw-Foot $Bmp $ox 46 42 -Forward
  Draw-Head $Bmp $ox 55 36 -Hurt
  Draw-FullShell $Bmp $ox 30 25 1 -Damaged
  # Fragmentos fuera de la boveda refuerzan el impacto.
  Set-Rect $Bmp ($ox + 3) 16 3 2 $STONE
  Set-Px $Bmp ($ox + 5) 14 $STONE_LIGHT
  Set-Rect $Bmp ($ox + 57) 13 2 3 $MOSS_DARK
  Set-Px $Bmp ($ox + 60) 18 $ROOT_COLOR
}

$sheet = New-Canvas ($FrameWidth * $FrameCount) $FrameHeight
try {
  Draw-WalkFrame $sheet 0
  Draw-WalkFrame $sheet 1
  Draw-ClosedFrame $sheet
  Draw-VulnerableFrame $sheet
  Draw-HurtFrame $sheet

  # Validacion en el generador: el PNG nunca se guarda si rompe su contrato.
  if ($sheet.Width -ne 320 -or $sheet.Height -ne 48) {
    throw "Dimensiones invalidas: $($sheet.Width)x$($sheet.Height), se esperaba 320x48."
  }

  $alphas = @{}
  $colors = @{}
  $framePixels = @(0, 0, 0, 0, 0)
  $cyanPixels = 0
  for ($y = 0; $y -lt $sheet.Height; $y++) {
    for ($x = 0; $x -lt $sheet.Width; $x++) {
      $c = $sheet.GetPixel($x, $y)
      $alphas[[int]$c.A] = $true
      if ($c.A -gt 0) {
        $colors[[int]$c.ToArgb()] = $true
        $framePixels[[int][Math]::Floor($x / [double]$FrameWidth)]++
        if ($x -ge 3 * $FrameWidth -and $x -lt 4 * $FrameWidth -and
            (($c.R -eq $CRYSTAL.R -and $c.G -eq $CRYSTAL.G -and $c.B -eq $CRYSTAL.B) -or
             ($c.R -eq $CRYSTAL_LIGHT.R -and $c.G -eq $CRYSTAL_LIGHT.G -and
              $c.B -eq $CRYSTAL_LIGHT.B))) {
          $cyanPixels++
        }
      }
    }
  }

  $badAlpha = @($alphas.Keys | Where-Object { $_ -ne 0 -and $_ -ne 255 })
  if ($badAlpha.Count -gt 0) {
    throw "Alpha suavizado detectado: $($badAlpha -join ', ')."
  }
  for ($i = 0; $i -lt $FrameCount; $i++) {
    if ($framePixels[$i] -lt 700) {
      throw "El frame $i tiene solo $($framePixels[$i]) pixeles visibles."
    }
  }
  if ($colors.Count -lt 16) {
    throw "Paleta demasiado plana: solo $($colors.Count) colores visibles."
  }
  if ($cyanPixels -lt 40) {
    throw "El nucleo vulnerable no tiene masa cian suficiente ($cyanPixels pixeles)."
  }

  Save-Art $sheet $Output
  "Frames visibles: {0}; colores: {1}; alpha: {2}; nucleo cian: {3} px" -f `
      ($framePixels -join ', '), $colors.Count, (($alphas.Keys | Sort-Object) -join '/'), `
      $cyanPixels
} finally {
  $sheet.Dispose()
}

# Previsualizacion ampliada: ayuda a revisar grupos de pixeles sin tocar el asset de
# runtime. builds/ ya esta excluido del paquete Android.
$preview = Join-Path $root 'builds\boss_turtle_zoom.png'
$previewDir = Split-Path $preview -Parent
if (-not (Test-Path $previewDir)) {
  New-Item -ItemType Directory -Force -Path $previewDir | Out-Null
}
Export-Zoom -Source $Output -Target $preview -Scale 4 -Background $VOID_DARK
"Preview: $preview"
