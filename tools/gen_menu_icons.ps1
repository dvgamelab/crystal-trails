# Iconos del menu principal, 12x12, uno por entrada.
#
# Uso:  powershell -ExecutionPolicy Bypass -File tools\gen_menu_icons.ps1
#
# Se generan LOS CINCO JUNTOS y con la misma receta —silueta llena, luz arriba a la
# izquierda, canto oscuro abajo a la derecha, sin contorno negro— porque lo que hace
# que una fila de iconos se lea como un conjunto no es que cada uno sea bonito, sino
# que compartan grosor, paleta y direccion de luz. Reaprovechar iconos sueltos de otras
# pantallas (el engranaje es de 20x20 y la medalla es una hoja de 3) daba una fila
# desparejada.
#
# 12 px de lado: la fila del menu mide 13 px de alto, asi que un icono mas grande
# empujaria el texto y uno mas pequeno se perderia al lado de una mayuscula de 8 px.

. "$PSScriptRoot\pixelart.ps1"

$root = Split-Path -Parent $PSScriptRoot
$S = 12

function New-Icon { New-Canvas $S $S }

function Save-Icon($bmp, [string]$name) {
  # Oclusion en el borde: da volumen sin necesidad de linea negra alrededor.
  Add-EdgeOcclusion $bmp -Strength 0.82 -Radius 1
  Save-Art $bmp (Join-Path $root ("assets\ui\menu_" + $name + ".png"))
  $bmp.Dispose()
}

# --- Continuar: cristal, el material del juego ---
$ramp = New-Ramp -Steps 7 -Base (New-Color 108 206 240)
$bmp = New-Icon
for ($y = 0; $y -lt 11; $y++) {
  $half = if ($y -lt 3) { $y } elseif ($y -lt 8) { 3 } else { 3 - ($y - 7) }
  for ($dx = -$half; $dx -le $half; $dx++) {
    $idx = if ($dx -lt 0) { 6 } elseif ($dx -eq $half) { 1 } else { 4 }
    Set-Px $bmp (5 + $dx) ($y + 1) $ramp[$idx]
  }
}
Save-Icon $bmp "continue"

# --- Niveles: tres losas apiladas, como un mapa de fases ---
$ramp = New-Ramp -Steps 7 -Base (New-Color 96 190 96)
$bmp = New-Icon
foreach ($tier in @(@{y=8; x0=1; w=10}, @{y=5; x0=2; w=8}, @{y=2; x0=3; w=6})) {
  Set-Rect $bmp $tier.x0 $tier.y $tier.w 3 $ramp[3]
  Set-Rect $bmp $tier.x0 $tier.y $tier.w 1 $ramp[6]
  Set-Rect $bmp $tier.x0 ($tier.y + 2) $tier.w 1 $ramp[1]
}
Save-Icon $bmp "levels"

# --- Opciones: engranaje ---
$ramp = New-Ramp -Steps 7 -Base (New-Color 176 184 200)
$bmp = New-Icon
Set-Disc $bmp 6 6 4.2 $ramp[3]
foreach ($a in 0..5) {
  $ang = $a * [Math]::PI / 3.0
  $x = 6 + [Math]::Cos($ang) * 5.0
  $y = 6 + [Math]::Sin($ang) * 5.0
  Set-Disc $bmp $x $y 1.6 $ramp[3]
}
Set-Disc $bmp 4.8 4.8 2.2 $ramp[6]
Set-Disc $bmp 6 6 1.8 (New-Color 0 0 0 0)
Save-Icon $bmp "options"

# --- Records: copa ---
$ramp = New-Ramp -Steps 7 -Base (New-Color 232 186 68)
$bmp = New-Icon
Set-Rect $bmp 3 1 6 4 $ramp[3]
Set-Rect $bmp 3 1 2 4 $ramp[6]
Set-Disc $bmp 6 5 3.0 $ramp[3]
Set-Rect $bmp 1 2 2 3 $ramp[2]
Set-Rect $bmp 9 2 2 3 $ramp[2]
Set-Rect $bmp 5 7 2 3 $ramp[2]
Set-Rect $bmp 3 10 6 2 $ramp[4]
Set-Rect $bmp 3 11 6 1 $ramp[1]
Save-Icon $bmp "records"

# --- Creditos: libro abierto ---
$ramp = New-Ramp -Steps 7 -Base (New-Color 158 118 208)
$paper = New-Ramp -Steps 7 -Base (New-Color 234 228 214)
$bmp = New-Icon
Set-Rect $bmp 1 2 10 9 $ramp[3]
Set-Rect $bmp 1 2 10 1 $ramp[6]
Set-Rect $bmp 2 3 4 7 $paper[5]
Set-Rect $bmp 7 3 4 7 $paper[3]
Set-Rect $bmp 6 2 1 9 $ramp[1]
Save-Icon $bmp "credits"
