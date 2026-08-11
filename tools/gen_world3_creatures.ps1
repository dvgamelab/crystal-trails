# Hojas de las criaturas de las Tierras Volcanicas.
#
# Cuatro hojas, con el mismo contrato tecnico que las del hielo para que las escenas
# de enemigo no tengan que cambiar de forma:
#
#   magma_salamander.png  160x32  4 fotogramas de 40x32   (acecho, agazapo, salto, caida)
#   ember_wisp.png        160x32  4 fotogramas de 40x32   (flota, carga, embestida, recobro)
#   scoria_golem.png      160x32  4 fotogramas de 40x32   (paso A, paso B, paso C, paso D)
#   magma_boss.png        320x56  5 fotogramas de 64x56   (paso A, paso B, coraza, aturdido, caido)
#
# NINGUNA TRAE IA NUEVA. La salamandra reutiliza la maquina del saltador de escarcha,
# el ascua la del espiritu de hielo, el golem el andar base y el jefe el guion del
# Yeti, que a su vez es el de la tortuga. El propio documento del Mundo 2 fija la
# regla: parametrizar antes de anadir casos nuevos.
#
# La paleta es la del bioma, con la lava como unico color caliente. Los ojos son el
# unico punto que puede competir con ella, y por eso son cian: si un enemigo brillase
# naranja, la regla "si algo es naranja, mata" dejaria de distinguir suelo de bicho.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File tools\gen_world3_creatures.ps1

. "$PSScriptRoot\pixelart.ps1"

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$outputDirectory = Join-Path $root 'assets\enemies\volcano'

# Escoria, no amatista. Mismo error y misma correccion que el terreno: el cuerpo
# lavanda hacia que el Golem de Magma pareciese un golem de cristal.
$rock = @(
  (New-Color 12 9 10), (New-Color 24 18 18), (New-Color 38 28 27),
  (New-Color 54 40 37), (New-Color 72 54 48), (New-Color 94 71 62),
  (New-Color 120 92 79)
)
$lava = @(
  (New-Color 128 26 10), (New-Color 208 68 14), (New-Color 246 132 28),
  (New-Color 255 212 116)
)
# LOS OJOS ERAN CIAN. Un ojo azul hielo sobre un cuerpo de magma es la pieza que mas
# delataba el error de bioma, porque el ojo es lo primero que se mira de un bicho.
$eye = New-Color 255 218 130
$eyeDark = New-Color 214 84 14

function Get-Hash01([int]$x, [int]$y, [int]$seed) {
  $mask = 0x7FFFFFFF
  $n = ([int64]$x * 374761393L + [int64]$y * 668265263L +
    [int64]$seed * 1442695040L) -band $mask
  $n = (($n -bxor ($n -shr 13)) * 1274126177L) -band $mask
  $n = ($n -bxor ($n -shr 16)) -band $mask
  return ($n % 10000) / 10000.0
}

## Rellena una silueta con material de roca y grietas. La grieta no es ruido: sigue
## una linea que recorre el cuerpo, para que se lea como una fractura y no como sarna.
# Las paletas llegan por parametro y no por ambito: un indice fuera de rango en
# PowerShell devuelve $null en silencio, y el error aparece muy lejos, en SetPixel.
function Fill-Body($bmp, $mask, [int]$ox, [int]$oy, [int]$w, [int]$h,
    [int]$seed, [double]$crackBias, $rockRamp, $lavaRamp) {
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      if (-not $mask[$y][$x]) { continue }
      # Luz arriba-izquierda: mismo criterio que el resto del juego.
      $lit = (-not $mask[[Math]::Max(0,$y-1)][$x]) -or
             (-not $mask[$y][[Math]::Max(0,$x-1)])
      $shadow = ($y -ge $h - 2) -or
        ($x + 1 -lt $w -and -not $mask[$y][$x+1])
      $index = 3
      if ($lit) { $index = 5 } elseif ($shadow) { $index = 1 }
      $grain = Get-Hash01 $x $y $seed
      if ($grain -gt 0.86) { $index += 1 } elseif ($grain -lt 0.12) { $index -= 1 }

      # Grieta incandescente. El periodo se mide en cuerpos, no en pixeles: con un
      # valor fijo, un bicho de 40 px lleva cuatro grietas y el jefe de 64 lleva
      # nueve, y a esa densidad dejan de ser fracturas para ser un jersey de rayas.
      $period = [Math]::Max(9.0, $w * 0.42)
      $band = [Math]::Abs((($x * 0.7 + $y * 1.3) % $period) - $period * 0.5)
      if ($band -lt 1.1 -and $grain -gt $crackBias -and -not $lit) {
        $heat = 1 + [int](2.99 * (Get-Hash01 ($x+3) $y ($seed+7)))
        Set-Px $bmp ($ox + $x) ($oy + $y) $lavaRamp[[Math]::Max(0, [Math]::Min($lavaRamp.Count - 1, $heat))]
        continue
      }
      Set-Px $bmp ($ox + $x) ($oy + $y) $rockRamp[[Math]::Max(0, [Math]::Min($rockRamp.Count - 1, $index))]
    }
  }
}

function New-Mask([int]$w, [int]$h) {
  $mask = @()
  for ($y = 0; $y -lt $h; $y++) {
    $row = New-Object 'bool[]' $w
    $mask += ,$row
  }
  return $mask
}

function Set-Ellipse($mask, [double]$cx, [double]$cy, [double]$rx, [double]$ry) {
  $h = $mask.Count; $w = $mask[0].Length
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $dx = ($x + 0.5 - $cx) / $rx; $dy = ($y + 0.5 - $cy) / $ry
      if ($dx*$dx + $dy*$dy -le 1.0) { $mask[$y][$x] = $true }
    }
  }
}

## Triangulo relleno por barrido de aristas. Hace falta para el ala: un ala es una
## superficie que se estrecha, y dibujarla como una tira de cajas -que es lo que hacia
## la primera version- da un palo de grosor casi constante clavado en el cuerpo.
function Set-Triangle($mask, [double]$ax, [double]$ay, [double]$bx, [double]$by,
    [double]$cx, [double]$cy) {
  $h = $mask.Count; $w = $mask[0].Length
  $minX = [Math]::Max(0, [int][Math]::Floor([Math]::Min($ax, [Math]::Min($bx, $cx))))
  $maxX = [Math]::Min($w - 1, [int][Math]::Ceiling([Math]::Max($ax, [Math]::Max($bx, $cx))))
  $minY = [Math]::Max(0, [int][Math]::Floor([Math]::Min($ay, [Math]::Min($by, $cy))))
  $maxY = [Math]::Min($h - 1, [int][Math]::Ceiling([Math]::Max($ay, [Math]::Max($by, $cy))))
  $area = ($bx - $ax) * ($cy - $ay) - ($cx - $ax) * ($by - $ay)
  if ([Math]::Abs($area) -lt 1e-6) { return }
  for ($y = $minY; $y -le $maxY; $y++) {
    for ($x = $minX; $x -le $maxX; $x++) {
      $px = $x + 0.5; $py = $y + 0.5
      $w0 = (($bx - $ax) * ($py - $ay) - ($px - $ax) * ($by - $ay)) / $area
      $w1 = (($px - $ax) * ($cy - $ay) - ($cx - $ax) * ($py - $ay)) / $area
      if ($w0 -ge 0.0 -and $w1 -ge 0.0 -and ($w0 + $w1) -le 1.0) { $mask[$y][$x] = $true }
    }
  }
}

function Set-Box($mask, [int]$x0, [int]$y0, [int]$w, [int]$h) {
  for ($y = $y0; $y -lt $y0 + $h; $y++) {
    if ($y -lt 0 -or $y -ge $mask.Count) { continue }
    for ($x = $x0; $x -lt $x0 + $w; $x++) {
      if ($x -lt 0 -or $x -ge $mask[0].Length) { continue }
      $mask[$y][$x] = $true
    }
  }
}

function Add-Eye($bmp, [int]$x, [int]$y, $bright, $dark) {
  Set-Px $bmp $x $y $bright
  Set-Px $bmp ($x+1) $y $bright
  Set-Px $bmp $x ($y+1) $dark
  Set-Px $bmp ($x+1) ($y+1) $dark
}

if (-not (Test-Path $outputDirectory)) {
  New-Item -ItemType Directory -Force -Path $outputDirectory | Out-Null
}

# ---------------------------------------------------------------------------
# Salamandra de magma: cuadrupedo bajo con cola larga. Silueta HORIZONTAL para que
# no se confunda con el golem, que es vertical.
# ---------------------------------------------------------------------------
$frameW = 40; $frameH = 32
$sheet = New-Canvas ($frameW * 4) $frameH
for ($f = 0; $f -lt 4; $f++) {
  $mask = New-Mask $frameW $frameH
  # Altura del cuerpo por fotograma: acecho, agazapo, salto, caida.
  $lift = @(0, 3, -6, -2)[$f]
  $bodyY = 22 + $lift
  Set-Ellipse $mask 19.0 ([double]$bodyY) 11.0 5.5
  Set-Ellipse $mask 10.0 ([double]$bodyY - 1) 6.0 4.5        # cabeza
  # Cola: se estira en el salto.
  $tailLength = @(9, 7, 14, 11)[$f]
  for ($i = 0; $i -lt $tailLength; $i++) {
    $tx = 29 + $i
    $ty = $bodyY - 1 + [int][Math]::Round(2.0 * [Math]::Sin($i * 0.55 + $f))
    Set-Box $mask $tx $ty 2 2
  }
  # Patas: recogidas en el salto.
  if ($f -ne 2) {
    Set-Box $mask 12 ($bodyY + 4) 3 5
    Set-Box $mask 22 ($bodyY + 4) 3 5
  } else {
    Set-Box $mask 13 ($bodyY + 3) 3 3
    Set-Box $mask 22 ($bodyY + 3) 3 3
  }
  Fill-Body $sheet $mask ($f * $frameW) 0 $frameW $frameH (410 + $f) 0.30 $rock $lava
  Add-Eye $sheet ($f * $frameW + 8) ($bodyY - 3) $eye $eyeDark
}
Save-Art $sheet (Join-Path $outputDirectory 'magma_salamander.png')
$sheet.Dispose()

# ---------------------------------------------------------------------------
# Ascua alada: nucleo encendido con estela. Es el UNICO enemigo mayormente lava,
# porque flota y no se pisa: su naranja significa lo mismo que el del suelo.
# ---------------------------------------------------------------------------
$sheet = New-Canvas ($frameW * 4) $frameH
for ($f = 0; $f -lt 4; $f++) {
  $ox = $f * $frameW
  $cx = @(20.0, 18.0, 15.0, 22.0)[$f]
  $radius = @(6.0, 5.0, 5.5, 6.5)[$f]
  # Nucleo: capas concentricas de la rampa de lava, la mas clara dentro.
  for ($y = 0; $y -lt $frameH; $y++) {
    for ($x = 0; $x -lt $frameW; $x++) {
      $d = [Math]::Sqrt([Math]::Pow($x + 0.5 - $cx, 2) + [Math]::Pow($y + 0.5 - 15.0, 2))
      if ($d -gt $radius) { continue }
      $t = $d / $radius
      $index = if ($t -lt 0.34) { 3 } elseif ($t -lt 0.62) { 2 } elseif ($t -lt 0.86) { 1 } else { 0 }
      Set-Px $sheet ($ox + $x) $y $lava[$index]
    }
  }
  # Estela: se alarga en la embestida.
  $trail = @(7, 5, 15, 10)[$f]
  for ($i = 1; $i -le $trail; $i++) {
    $tx = [int]($cx + $radius - 1 + $i)
    $ty = 15 + [int][Math]::Round(2.2 * [Math]::Sin($i * 0.6 + $f * 1.4))
    $index = if ($i -lt $trail * 0.4) { 2 } elseif ($i -lt $trail * 0.75) { 1 } else { 0 }
    Set-Px $sheet ($ox + $tx) $ty $lava[$index]
    if ($i -lt $trail * 0.5) { Set-Px $sheet ($ox + $tx) ($ty + 1) $lava[[Math]::Max(0,$index-1)] }
  }
  Add-Eye $sheet ($ox + [int]$cx - 3) 13 $eye $eyeDark
}
Save-Art $sheet (Join-Path $outputDirectory 'ember_wisp.png')
$sheet.Dispose()

# ---------------------------------------------------------------------------
# Golem de escoria: bipedo ancho y VERTICAL. Camina; su coraza es lo que lo separa
# de la salamandra a simple vista.
# ---------------------------------------------------------------------------
$sheet = New-Canvas ($frameW * 4) $frameH
for ($f = 0; $f -lt 4; $f++) {
  $mask = New-Mask $frameW $frameH
  $bob = @(0, -1, 0, -1)[$f]
  Set-Box $mask 13 (10 + $bob) 15 14      # torso
  Set-Box $mask 15 (5 + $bob) 10 6        # cabeza hundida en los hombros
  Set-Box $mask 9 (12 + $bob) 5 9         # brazo izquierdo
  Set-Box $mask 27 (12 + $bob) 5 9        # brazo derecho
  # Piernas alternas: es lo unico que cambia entre paso y paso.
  $left = @(24, 22, 24, 26)[$f]
  $rightLeg = @(24, 26, 24, 22)[$f]
  Set-Box $mask 15 $left 5 (32 - $left)
  Set-Box $mask 22 $rightLeg 5 (32 - $rightLeg)
  Fill-Body $sheet $mask ($f * $frameW) 0 $frameW $frameH (520 + $f) 0.24 $rock $lava
  Add-Eye $sheet ($f * $frameW + 17) (8 + $bob) $eye $eyeDark
  Add-Eye $sheet ($f * $frameW + 21) (8 + $bob) $eye $eyeDark
}
Save-Art $sheet (Join-Path $outputDirectory 'scoria_golem.png')
$sheet.Dispose()

# ---------------------------------------------------------------------------
# Golem de Magma: el jefe. Cinco fotogramas con el mismo guion que el Yeti, porque
# comparten script: paso A, paso B, coraza, aturdido y caido.
# ---------------------------------------------------------------------------
$bossW = 64; $bossH = 56
$sheet = New-Canvas ($bossW * 5) $bossH
for ($f = 0; $f -lt 5; $f++) {
  $mask = New-Mask $bossW $bossH
  $crouch = @(0, 0, 4, 12, 22)[$f]
  $top = 10 + $crouch
  Set-Box $mask 18 $top 28 (40 - $crouch)             # torso
  Set-Box $mask 22 ($top - 9) 20 10                   # cabeza
  # Brazos: en coraza se cierran por delante; caido cuelgan.
  if ($f -eq 2) {
    Set-Box $mask 14 ($top + 6) 36 12
  } elseif ($f -eq 4) {
    Set-Box $mask 10 ($top + 10) 12 8
    Set-Box $mask 42 ($top + 10) 12 8
  } else {
    Set-Box $mask 10 ($top + 4) 9 18
    Set-Box $mask 45 ($top + 4) 9 18
  }
  if ($f -lt 2) {
    $left = @(46, 42)[$f]; $rightLeg = @(42, 46)[$f]
    Set-Box $mask 22 $left 9 ($bossH - $left)
    Set-Box $mask 34 $rightLeg 9 ($bossH - $rightLeg)
  } elseif ($f -lt 4) {
    Set-Box $mask 22 48 9 8
    Set-Box $mask 34 48 9 8
  }
  # El aturdido y el caido pierden la coraza: mas grieta a la vista, que es lo que
  # comunica "ahora si".
  $bias = if ($f -ge 3) { 0.34 } else { 0.58 }
  Fill-Body $sheet $mask ($f * $bossW) 0 $bossW $bossH (610 + $f) $bias $rock $lava
  if ($f -lt 4) {
    Add-Eye $sheet ($f * $bossW + 26) ($top - 5) $eye $eyeDark
    Add-Eye $sheet ($f * $bossW + 34) ($top - 5) $eye $eyeDark
  }
}
Save-Art $sheet (Join-Path $outputDirectory 'magma_boss.png')
$sheet.Dispose()

# ---------------------------------------------------------------------------
# Ave de ceniza: el bicho MITOLOGICO del bioma.
#
# Es el unico que no sale de la geologia. Salamandra, ascua y golem son la montana
# moviendose; el ave es un animal, y su papel es justo ese: romper la lectura de
# "aqui todo es piedra" una vez por mundo. La salamandra tambien es mitologica de
# origen -el bestiario medieval la pone viviendo en el fuego- pero en pantalla se lee
# como lagarto; el ave se lee como ave.
#
# SILUETA, Y POR QUE LA PRIMERA VERSION NO VALIA. Empece dibujandola simetrica, con
# un ala a cada lado saliendo del cuerpo, que es como se ve un ave DESDE ARRIBA. Este
# es un juego de scroll lateral: todo lo demas se ve de perfil, y de perfil un ave
# ensena UN ala. Ampliada a ocho aumentos, aquella version era un borron marron con
# palos, sin cabeza reconocible. Se ve de un vistazo y no hay que discutirlo.
#
# De perfil: cuerpo pequeno a la izquierda, cabeza y pico marcando hacia donde va,
# UN ala que sube y baja, y tres plumas de cola por detras. Las tres criaturas
# anteriores ya ocupan la horizontal baja (salamandra), la redonda (ascua) y la
# vertical ancha (golem); a esta le toca la unica silueta que dice "vuela".
#
# Cuatro fotogramas: ala arriba, ala abajo, plegada antes del picado, y el picado.
# ---------------------------------------------------------------------------
$birdW = 40; $birdH = 32
$sheet = New-Canvas ($birdW * 4) $birdH
for ($f = 0; $f -lt 4; $f++) {
  $mask = New-Mask $birdW $birdH
  $ox = $f * $birdW
  # En el picado el cuerpo baja y se inclina; en el resto solo respira.
  $bodyY = @(15, 16, 15, 19)[$f]
  $bodyX = 15.0

  # Ala PRIMERO: el cuerpo se dibuja encima y tapa el arranque, que es lo que hace
  # que el ala salga del hombro en vez de estar pegada al costado.
  # A y B son el hombro (delante y detras); C es la punta.
  $tipX = @(26.0, 24.0, 20.0, 23.0)[$f]
  # CADA ELEMENTO ENTRE PARENTESIS. La coma liga mas fuerte que la resta en
  # PowerShell, asi que `@($a - 13.0, $a + 10.0)` se lee como `$a - (13.0, $a + 10.0)`:
  # intenta restarle un array a un double y falla con "op_Subtraction", que no dice
  # nada de la causa. Sin los parentesis esto no es un array de cuatro numeros.
  $tipY = @(([double]$bodyY - 13.0), ([double]$bodyY + 10.0),
            ([double]$bodyY - 5.0), ([double]$bodyY - 2.0))[$f]
  Set-Triangle $mask 12.0 ([double]$bodyY - 2.0) 20.0 ([double]$bodyY + 1.0) `
    $tipX $tipY
  # Segunda pluma, mas corta y por detras: da grosor al ala sin ensancharla.
  Set-Triangle $mask 16.0 ([double]$bodyY - 1.0) 21.0 ([double]$bodyY + 2.0) `
    ($tipX - 3.0) (($tipY + $bodyY) * 0.5)

  Set-Ellipse $mask $bodyX ([double]$bodyY) 6.0 3.8
  Set-Ellipse $mask 9.0 ([double]$bodyY - 3) 3.4 3.0        # cabeza
  Set-Box $mask 4 ($bodyY - 3) 4 2                          # pico

  # Cola: tres plumas que se abren hacia atras.
  $tailSpread = @(2, 2, 1, 3)[$f]
  for ($i = 0; $i -lt 11; $i++) {
    $t = $i / 11.0
    $tx = 20 + $i
    for ($k = -1; $k -le 1; $k++) {
      $ty = $bodyY + 1 + [int][Math]::Round($k * $tailSpread * $t * 2.0)
      Set-Box $mask $tx $ty 2 1
    }
  }

  # `crackBias` alto: el ave lleva MENOS grieta que la roca. Es ceniza compactada,
  # no escoria fundida, y con tanta veta como el golem seria otro golem con alas.
  Fill-Body $sheet $mask $ox 0 $birdW $birdH (710 + $f) 0.62 $rock $lava
  Add-Eye $sheet ($ox + 8) ($bodyY - 4) $eye $eyeDark

  # Canto de brasa en el borde del ala y en las puntas de la cola. Es lo que la separa
  # de un murcielago a 320x180, donde las dos siluetas son la misma mancha.
  for ($i = 0; $i -lt 10; $i++) {
    $t = $i / 9.0
    $ex = [int][Math]::Round(20.0 + ($tipX - 20.0) * $t)
    $ey = [int][Math]::Round(($bodyY + 1.0) + ($tipY - ($bodyY + 1.0)) * $t)
    if ($ex -ge 0 -and $ex -lt $birdW -and $ey -ge 0 -and $ey -lt $birdH `
        -and $mask[$ey][$ex]) {
      Set-Px $sheet ($ox + $ex) $ey $lava[[Math]::Min(3, 1 + [int]($t * 3))]
    }
  }
  for ($k = -1; $k -le 1; $k++) {
    $ty = $bodyY + 1 + [int][Math]::Round($k * $tailSpread * 2.0)
    if ($ty -ge 0 -and $ty -lt $birdH -and $mask[$ty][30]) {
      Set-Px $sheet ($ox + 30) $ty $lava[2]
    }
  }
}
Save-Art $sheet (Join-Path $outputDirectory 'ash_bird.png')
$sheet.Dispose()

# ---------------------------------------------------------------------------
# Bomba de lava: el proyectil de la boca de fuego.
#
# Doce pixeles y dos fotogramas. Es pequeno a proposito: lo que el jugador tiene que
# leer es la PARABOLA, no el objeto, y una bomba grande tapa su propia trayectoria.
# El sprite gira con la velocidad (`face_velocity`), asi que los dos fotogramas no
# son rotacion sino parpadeo del nucleo.
# ---------------------------------------------------------------------------
$bombSize = 12
$sheet = New-Canvas ($bombSize * 2) $bombSize
for ($f = 0; $f -lt 2; $f++) {
  $ox = $f * $bombSize
  $core = 0.30 + 0.10 * $f
  for ($y = 0; $y -lt $bombSize; $y++) {
    for ($x = 0; $x -lt $bombSize; $x++) {
      # Ligeramente ovalada en el eje de vuelo: una bola perfecta parece una moneda.
      $dx = ($x + 0.5 - 6.0) / 5.6
      $dy = ($y + 0.5 - 6.0) / 4.6
      $d = [Math]::Sqrt($dx * $dx + $dy * $dy)
      if ($d -gt 1.0) { continue }
      $index = if ($d -lt $core) { 3 } elseif ($d -lt 0.62) { 2 }
               elseif ($d -lt 0.88) { 1 } else { 0 }
      Set-Px $sheet ($ox + $x) $y $lava[$index]
    }
  }
  # Costra: dos pixeles oscuros arriba. Sin ellos es una pelota naranja lisa y no se
  # distingue del ascua alada, que es un enemigo y se mata de otra manera.
  Set-Px $sheet ($ox + 4) 2 $rock[1]
  Set-Px $sheet ($ox + 5) 2 $rock[2]
  Set-Px $sheet ($ox + 7 - $f) 3 $rock[1]
}
Save-Art $sheet (Join-Path $outputDirectory 'lava_bomb.png')
$sheet.Dispose()

"Criaturas del Mundo 3 autoradas en assets/enemies/volcano"
