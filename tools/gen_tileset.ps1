# Genera el tileset del Bosque a 32 px con tecnica de pixel art moderno.
#
# Mantiene EXACTAMENTE las seis primeras filas y el significado de cada casilla que usan
# scripts/gameplay/level.gd y forest_tileset.tres. Si se reordenase el atlas habria
# que tocar 25 constantes y la seleccion por vecindad; no merece la pena.
#
# Diferencia con el generador anterior, que es de lo que va todo esto:
#
#   antes                              ahora
#   ------------------------------     ------------------------------------------
#   2-3 tonos planos por material      rampa de 5 con desplazamiento de tono
#   ruido aleatorio por pixel          ruido de valor con manchas de tamano dado
#   sin luz                            luz direccional coherente, 45 arriba-izq
#   sin volumen en los bordes          oclusion en el contacto entre superficies
#   bandas duras entre tonos           tramado ordenado de Bayer
#
# Uso:  powershell -ExecutionPolicy Bypass -File tools\gen_tileset.ps1

. "$PSScriptRoot\pixelart.ps1"

$root = Split-Path -Parent $PSScriptRoot
$TILE = 32
$COLS = 8
# De 6 a 14 filas: 48 -> 112 piezas.
#
# Las seis primeras filas NO se tocan ni se reordenan: son las que referencian las 25
# constantes de level.gd y las 48 entradas del .tres. Lo nuevo se anade DEBAJO, que es
# la unica forma de ampliar un atlas sin romper todo lo que apunta a el.
#
# Que aportan las ocho filas nuevas, y por que estas y no otras:
#
#   fila 6  superficie con vida: flores, musgo, setas, piedras asomando. Un tramo
#           largo de suelo con una sola variante de cesped se lee como papel pintado.
#   fila 7  tierra con historia: raices gruesas, vetas de cristal (el material del
#           juego, asomando en el terreno), bolsas de grava, musgo colgante.
#   fila 8  muro de FONDO, sin colision y mas oscuro. Es lo que da profundidad a una
#           galeria: sin el, un hueco excavado es un agujero negro.
#   fila 9  remates: enredaderas colgando de un saliente, raices que bajan, borde de
#           roca. Lo que en la referencia cuelga del techo y rompe la linea recta.
#   fila 10 bordes alternativos y plataformas naturales con silueta transparente.
#   fila 11 transiciones sin colision que cruzan materiales por delante del terreno.
#   fila 12 bordes de roca irregulares para columnas y acantilados.
#   fila 13 plataformas de madera finas, rotas y con elementos colgantes.
$ROWS = 14

# ---------------------------------------------------------------------------
# Paleta base. Un color por material; las rampas salen de aqui.
# ---------------------------------------------------------------------------

# Paleta calibrada contra la referencia que fijaste. El cambio grande es la tierra:
# era naranja saturado (196,138,92) y en la referencia es un MARRON rico y terroso.
# El naranja es lo que hacia que las sombras derivasen a salmon por mucho que se
# bajase el giro de tono — el problema estaba en el color base, no en la rampa.
$MAT = @{
  Grass  = (New-Color  96 178  56)
  Dirt   = (New-Color 150 104  68)
  Deep   = (New-Color 104  70  46)
  Stone  = (New-Color 138 152 168)
  Wood   = (New-Color 158 106  62)
  Brick  = (New-Color 178  84  70)
  # Guijarros: gris CALIDO y oscuro, muy cerca en valor de la tierra que los rodea.
  # La primera version usaba un gris claro (132,124,118) y con la luz de la rampa
  # salian casi blancos: parecian basura esparcida por encima, no piedras metidas
  # dentro. Una piedra incrustada se distingue por la FORMA y por su sombra, no por
  # ser mas clara que el suelo.
  Pebble = (New-Color 116  98  86)
}

# OJO: en PowerShell los nombres de variable son INSENSIBLES A MAYUSCULAS, asi que
# una $ramp local dentro de una funcion tapa a la $RAMP global para todo lo que esa
# funcion llame despues (el ambito es dinamico). Eso hacia que Draw-Body recibiese un
# array donde esperaba la tabla y fallase con "no se puede indizar en una matriz
# nula". Por eso el nombre es distinto Y lleva ambito explicito.
$script:MatRamps = @{}
foreach ($k in $MAT.Keys) { $script:MatRamps[$k] = New-Ramp -Base $MAT[$k] -Steps 7 }

# ---------------------------------------------------------------------------
# Pintado de materiales
# ---------------------------------------------------------------------------

# Cuerpo de tierra: base tramada de oscuro a claro segun la profundidad dentro del
# tile, mas manchas de ruido de valor. Las manchas usan la rampa, no un color suelto,
# asi que la textura nunca se sale de la paleta del material.
function Draw-Body {
  param($bmp, [int]$ox, [int]$oy, [string]$Mat, [int]$Seed,
        [double]$NoiseScale = 2.4, [double]$Contrast = 0.36,
        [double]$DepthDarken = 1.0)
  $ramp = $script:MatRamps[$Mat]
  # SEMILLA POR MATERIAL, no por tile, y coordenadas LOCALES al tile.
  #
  # Esto es lo que hace que la textura sea uniforme. Antes cada tile usaba su propia
  # semilla y muestreaba el ruido en su posicion DENTRO DEL ATLAS, asi que dos tiles de
  # tierra contiguos en el mapa mostraban dos trozos inconexos de textura y el borde se
  # veia como una linea. Con la misma semilla, coordenadas LOCALES y ruido PERIODICO a
  # 32 px, cualquier tile de tierra empalma con cualquier otro: el suelo se lee como una
  # masa continua y no como un mosaico.
  #
  # La variedad NO viene de aqui: viene de lo que se dibuja encima (guijarros, grietas,
  # vetas de cristal, musgo), que va esparcido y sin tocar los bordes.
  $matSeed = 0
  foreach ($ch in $Mat.ToCharArray()) { $matSeed = $matSeed * 31 + [int]$ch }
  for ($y = 0; $y -lt $TILE; $y++) {
    # La profundidad elige DIRECTAMENTE un tono mas bajo de la rampa, en lugar de
    # echar un tramado oscuro por encima.
    #
    # La primera version lo hacia con Bayer sobre el ultimo tercio del tile y el
    # resultado era una rejilla de puntos visible sobre todo el suelo: parecia una
    # mosquitera. El tramado sirve para suavizar una transicion de dos tonos en unos
    # pocos pixeles, no para tenir una superficie entera. Aqui el ruido ya rompe las
    # bandas, asi que bajar de tono sin mas queda limpio.
    $depth = ($y / [double]($TILE - 1)) * $DepthDarken
    for ($x = 0; $x -lt $TILE; $x++) {
      # Nivel CONTINUO sobre la rampa de 7, en lugar de saltar entre tres tonos.
      #
      # La version de 5 tonos elegia entre el base y sus dos vecinos, y el resultado
      # eran manchas: se veian tres colores planos peleandose. Con 7 tonos y una
      # posicion continua, la textura recorre toda la rampa y las transiciones son
      # graduales. Es la diferencia entre "tres verdes" y "verde".
      $level = 3.0

      # Textura: dos octavas de ruido. La gruesa da regiones amplias (zonas mas
      # claras y mas oscuras del terreno) y la fina el grano. Una sola octava a
      # frecuencia alta es moteado; a frecuencia baja son manchas. Las dos juntas son
      # material.
      # Escalas 16 y 4: las dos dividen 32 exactamente, que es la condicion para que el
      # ruido periodico case en el borde. Con 2,4 (el valor anterior) la rejilla del
      # ruido caia a 13,3 celdas y la costura reaparecia por mucho periodo que se
      # pidiese.
      # TRES octavas, y el peso repartido al reves de como parece intuitivo.
      #
      # La primera version periodica cargaba la mano en la octava gruesa (escala 16), y
      # con periodo 32 esa octava solo tiene 2x2 nodos por tile: dibuja SIEMPRE la misma
      # mancha grande. El suelo perdio las costuras pero gano un motivo en forma de V
      # que se repetia en cada celda — cambiar una rejilla por un estampado.
      #
      # La regla: cuanto MAS BAJA es la frecuencia, mas reconocible es su repeticion.
      # Asi que la gruesa se queda en un matiz y el trabajo lo hacen las finas, que a
      # 32 px de periodo el ojo ya no encadena.
      $coarse = (Get-ValueNoise $x $y $matSeed 16.0 $TILE) - 0.5
      $fine   = (Get-ValueNoise $x $y ($matSeed + 41) 4.0 $TILE) - 0.5
      $grain  = (Get-ValueNoise $x $y ($matSeed + 83) 2.0 $TILE) - 0.5
      $level += ($coarse * 0.6 + $fine * 1.5 + $grain * 1.3) * ($Contrast * 2.6)

      # Profundidad DENTRO del tile: solo para el tile de superficie, y suave.
      #
      # Esto solo se vio jugando, no mirando el atlas. Con el degradado aplicado a
      # todos los tiles, cada celda se oscurecia hacia SU borde inferior y al apilarse
      # el muro salia una cuadricula de cuadros claros y oscuros — el defecto mas
      # visible de la primera captura en juego.
      #
      # La profundidad de verdad ya la resuelve level.gd cambiando a las variantes de
      # tierra profunda a partir de DEEP_DIRT_DEPTH. Un tile no sabe a que altura del
      # muro esta, asi que no puede decidir su propia profundidad: solo el mapa lo
      # sabe. Aqui se deja un matiz minimo para que el tile no sea liso.
      $wobble = (Get-ValueNoise $x $y ($matSeed + 907) 8.0 $TILE) - 0.5
      $level -= ($depth + $wobble * 0.16) * 0.55 * $DepthDarken
      $level += 0.25 * $DepthDarken

      $idx = [Math]::Max(0, [Math]::Min(6, [int][Math]::Round($level)))
      Set-Px $bmp ($ox + $x) ($oy + $y) $ramp[$idx]
    }
  }
}

# Degradado vertical de profundidad: la parte baja del tile mas oscura. Sin esto, un
# muro de cinco tiles de alto es una pared plana del mismo color de arriba abajo.
function Add-DepthGradient {
  param($bmp, [int]$ox, [int]$oy, [string]$Mat, [double]$Amount = 0.30)
  $ramp = $script:MatRamps[$Mat]
  for ($y = 0; $y -lt $TILE; $y++) {
    $t = $y / [double]($TILE - 1)
    # Solo el ultimo tercio. Cubriendo desde la mitad, el tramado de Bayer tapaba
    # tanta superficie que se leia como una rejilla de mosquitera sobre el material.
    if ($t -lt 0.66) { continue }
    $strength = ($t - 0.66) / 0.34 * $Amount
    for ($x = 0; $x -lt $TILE; $x++) {
      if (Test-Dither ($ox + $x) ($oy + $y) $strength) {
        $c = Get-Px $bmp ($ox + $x) ($oy + $y)
        $dark = $ramp[0]
        # Mezcla al 55% hacia el tono mas bajo: mantiene la textura visible.
        Set-Px $bmp ($ox + $x) ($oy + $y) (New-Color `
          ([int]($c.R * 0.62 + $dark.R * 0.38)) `
          ([int]($c.G * 0.62 + $dark.G * 0.38)) `
          ([int]($c.B * 0.62 + $dark.B * 0.38)))
      }
    }
  }
}

# Remate de cesped sobre tierra, con briznas que caen por el borde.
# Manto de cesped grueso, con el borde inferior irregular y matas que cuelgan.
#
# En la referencia el cesped NO es una franja: es un manto mullido que sobresale del
# borde y cae sobre la tierra en mechones de distinta longitud. Dos cambios frente a
# la version anterior: el grosor varia por columna (antes era constante, y el
# contacto con la tierra salia como una linea recta) y los mechones se agrupan en
# matas en vez de caer sueltos pixel a pixel.
function Draw-GrassCap {
  param($bmp, [int]$ox, [int]$oy, [int]$Seed, [int]$Thickness = 12)
  $g = $script:MatRamps.Grass
  # Mismo criterio que la tierra: semilla fija y ruido periodico. El grosor del manto
  # tiene que continuar de un tile al siguiente, o cada 32 px se ve un escalon en la
  # linea de hierba — que es exactamente el borde "en pico" que se veia en el mapa.
  $grassSeed = 5150
  for ($x = 0; $x -lt $TILE; $x++) {
    # Grosor ondulado: +-2 px sobre el nominal.
    $wob = (Get-ValueNoise $x 0 ($grassSeed + 311) 8.0 $TILE) - 0.5
    $th = $Thickness + [int][Math]::Round($wob * 4)
    for ($y = 0; $y -lt $th; $y++) {
      # Gradiente continuo sobre los 7 verdes: filo brillante arriba y oscurecimiento
      # progresivo hacia abajo, sin escalones.
      $t = $y / [double][Math]::Max(1, $th - 1)
      $level = 6.0 - $t * 4.2
      # Matas: variacion suave dentro del manto, no puntos sueltos.
      $n = (Get-ValueNoise $x $y ($grassSeed + 77) 4.0 $TILE) - 0.5
      $level += $n * 2.0
      # Los dos pixeles de arriba son el filo que recibe el sol de lleno.
      if ($y -le 1) { $level = 6.0 }
      $idx = [Math]::Max(0, [Math]::Min(6, [int][Math]::Round($level)))
      Set-Px $bmp ($ox + $x) ($oy + $y) $g[$idx]
    }

    # Mechon colgante. La longitud viene de ruido de baja frecuencia, asi que las
    # columnas vecinas cuelgan parecido y forman matas en lugar de un peine.
    $hang = Get-ValueNoise $x 0 ($grassSeed + 191) 4.0 $TILE
    $extra = [int]([Math]::Round($hang * 6))
    for ($k = 0; $k -lt $extra; $k++) {
      $idx = if ($k -lt 2) { 3 } elseif ($k -lt 4) { 2 } else { 0 }
      Set-Px $bmp ($ox + $x) ($oy + $th + $k) $g[$idx]
    }

    # OCLUSION bajo el manto: la tierra que queda justo debajo del cesped se oscurece.
    # Es lo que hace que el cesped parezca APOYADO encima y proyectando sombra, en
    # lugar de pegado como una calcomania. En la referencia esa linea oscura bajo la
    # hierba esta clarisima, y es de las cosas que mas separan un tile con volumen de
    # uno plano.
    $d = $script:MatRamps.Dirt
    for ($k = 0; $k -lt 3; $k++) {
      $yy = $oy + $th + $extra + $k
      $shade = if ($k -eq 0) { $d[0] } elseif ($k -eq 1) { $d[1] } else { $d[2] }
      $cur = Get-Px $bmp ($ox + $x) $yy
      # Solo sobre tierra: si ya hay verde, no se toca.
      if ($cur.A -ge 250 -and $cur.G -lt ($cur.R + 20)) {
        Set-Px $bmp ($ox + $x) $yy $shade
      }
    }
  }
}

# Luz de contacto en el borde superior de una masa solida expuesta al aire.
function Add-TopLight {
  param($bmp, [int]$ox, [int]$oy, [string]$Mat)
  $ramp = $script:MatRamps[$Mat]
  for ($x = 0; $x -lt $TILE; $x++) {
    Set-Px $bmp ($ox + $x) $oy $ramp[6]
    Set-Px $bmp ($ox + $x) ($oy + 1) $ramp[4]
  }
}

# Oclusion en un lateral: donde la masa termina y empieza el aire.
function Add-SideOcclusion {
  param($bmp, [int]$ox, [int]$oy, [string]$Mat, [string]$Side, [int]$Depth = 3)
  $ramp = $script:MatRamps[$Mat]
  for ($y = 0; $y -lt $TILE; $y++) {
    for ($d = 0; $d -lt $Depth; $d++) {
      $x = if ($Side -eq 'left') { $d } else { $TILE - 1 - $d }
      $t = 1.0 - ($d / [double]$Depth)
      if (Test-Dither ($ox + $x) ($oy + $y) $t) {
        # El lado izquierdo recibe la luz, el derecho la pierde: coherente con la
        # direccion fijada en el documento de arte.
        $target = if ($Side -eq 'left') { $ramp[4] } else { $ramp[0] }
        Set-Px $bmp ($ox + $x) ($oy + $y) $target
      }
    }
  }
}

# Grietas y piedrecillas: detalle esporadico. Baja frecuencia a proposito — el
# detalle se nota cuando es ocasional; a alta frecuencia vuelve a ser ruido.
# Guijarros incrustados en la tierra, de tamanos variados.
#
# Es LA textura del suelo de la referencia, y sustituye al moteado de ruido: en la
# imagen que fijaste la tierra no tiene manchas de color, tiene PIEDRAS de distinto
# tamano metidas dentro, cada una con su luz arriba-izquierda y su sombra proyectada
# abajo-derecha. Eso es lo que hace que se lea como tierra compacta y no como una
# superficie sucia.
#
# Los tamanos van de 1 a 3 px de radio: mezclar tamanos es lo que evita que parezca
# un patron. Todas comparten la direccion de luz del resto del juego.
function Add-Pebbles {
  param($bmp, [int]$ox, [int]$oy, [int]$Seed, [int]$Count = 7)
  $p = $script:MatRamps.Pebble
  $rand = New-Object System.Random ($Seed)
  for ($i = 0; $i -lt $Count; $i++) {
    # Mayoria de 1 px. Con radios 2-3 dominando salian pedruscos, no gravilla.
    $r = @(1, 1, 1, 1, 2, 2)[$rand.Next(0, 6)]
    $x = $rand.Next(2 + $r, $TILE - 3 - $r)
    $y = $rand.Next(10 + $r, $TILE - 3 - $r)

    Set-Disc $bmp ($ox + $x) ($oy + $y) $r $p[3]
    # Luz arriba-izquierda y canto oscuro abajo-derecha: dos pixeles bastan para que
    # se lea como volumen. Un disco de luz entero era lo que las volvia blancas.
    Set-Px $bmp ($ox + $x - $r) ($oy + $y - $r) $p[4]
    Set-Px $bmp ($ox + $x + $r) ($oy + $y + $r) $p[0]
    # Sombra proyectada minima sobre la tierra, solo bajo la piedra.
    Set-Px $bmp ($ox + $x) ($oy + $y + $r + 1) $script:MatRamps.Dirt[0]
  }
}

# Grietas: hendiduras cortas con luz en el labio inferior. Escasas a proposito.
function Add-Detail {
  param($bmp, [int]$ox, [int]$oy, [string]$Mat, [int]$Seed, [int]$Count = 2)
  $ramp = $script:MatRamps[$Mat]
  $rand = New-Object System.Random ($Seed)
  for ($i = 0; $i -lt $Count; $i++) {
    $x = $rand.Next(4, $TILE - 8)
    $y = $rand.Next(12, $TILE - 6)
    $len = $rand.Next(2, 4)
    $dy = if ($rand.Next(0, 2) -eq 0) { 1 } else { -1 }
    for ($k = 0; $k -lt $len; $k++) {
      Set-Px $bmp ($ox + $x + $k) ($oy + $y + $k * $dy) $ramp[0]
      Set-Px $bmp ($ox + $x + $k) ($oy + $y + $k * $dy + 1) $ramp[4]
    }
  }
}

# ---------------------------------------------------------------------------
# Composicion del atlas
# ---------------------------------------------------------------------------

$sheet = New-Canvas ($COLS * $TILE) ($ROWS * $TILE)

function Cell([int]$col, [int]$row) { @{ X = $col * $TILE; Y = $row * $TILE } }

# Redondea la esquina superior de un monticulo y hace que el cesped SE DERRAME por el
# lado expuesto.
#
# Es lo que quita el aspecto de caja. Un bloque de terreno que acaba en angulo recto
# con el cesped cortado en seco se lee como un ladrillo; en la referencia el manto
# envuelve el canto y la esquina esta comida. Dos cosas, las dos baratas:
#
#   1. Comer la esquina: quitar unos pixeles en diagonal del vertice expuesto y dejar
#      que se vea el cielo. La silueta deja de tener un pico.
#   2. Derramar el cesped: continuar el verde unos pixeles hacia abajo por el canto,
#      estrechandose, como hierba que crece por el borde.
function Add-RoundedEdge {
  param([int]$ox, [int]$oy, [string]$Side, [int]$Seed)
  $g = $script:MatRamps.Grass
  $d = $script:MatRamps.Dirt
  $outward = if ($Side -eq 'left') { -1 } else { 1 }
  $edgeX = if ($Side -eq 'left') { 0 } else { $TILE - 1 }

  # 1. Bocado en la esquina: perfil curvo, no una diagonal recta.
  for ($y = 0; $y -lt 7; $y++) {
    $bite = [int]([Math]::Round(6.0 * [Math]::Sqrt(1.0 - ($y / 7.0) * ($y / 7.0))))
    for ($k = 0; $k -lt $bite; $k++) {
      $px = $edgeX - $outward * -$k
      Set-Px $sheet ($ox + $px) ($oy + $y) (New-Color 0 0 0 0)
    }
    # Filo de cesped siguiendo la curva, para que el bocado no deje tierra pelada.
    $lip = $edgeX - $outward * -$bite
    Set-Px $sheet ($ox + $lip) ($oy + $y) $g[6]
    Set-Px $sheet ($ox + $lip + $outward * -1) ($oy + $y) $g[4]
  }

  # 2. Derrame de cesped por el canto, estrechandose hacia abajo.
  for ($y = 7; $y -lt 22; $y++) {
    $t = ($y - 7) / 15.0
    $w = [int]([Math]::Round(5.0 * (1.0 - $t * $t)))
    $n = Get-ValueNoise $y 0 ($Seed + 404) 4.0 $TILE
    if ($n -gt 0.62) { $w += 1 }
    for ($k = 0; $k -lt $w; $k++) {
      $px = $edgeX - $outward * $k
      $idx = if ($k -eq 0) { 4 } elseif ($k -ge $w - 1) { 1 } else { 3 }
      Set-Px $sheet ($ox + $px) ($oy + $y) $g[$idx]
    }
  }

  # 3. Oclusion justo por dentro del derrame: separa el canto de la masa de tierra.
  for ($y = 8; $y -lt 26; $y++) {
    $px = $edgeX - $outward * 6
    $c = Get-Px $sheet ($ox + $px) ($oy + $y)
    if ($c.A -ge 250 -and $c.G -lt ($c.R + 20)) {
      Set-Px $sheet ($ox + $px) ($oy + $y) $d[1]
    }
  }
}

function Make-GrassTile([int]$col, [int]$row, [int]$seed, [string]$Edge = 'none') {
  $c = Cell $col $row
  # DepthDarken 1.0: este SI es un tile de superficie, y ahi el degradado tiene
  # sentido porque de verdad hay mas luz arriba que en la tierra de debajo.
  Draw-Body $sheet $c.X $c.Y 'Dirt' $seed 2.4 0.36 1.0
  # Sin grietas en la superficie: leian como aranazos negros sobre el terreno.
  Add-Pebbles $sheet $c.X $c.Y $seed 4
  Draw-GrassCap $sheet $c.X $c.Y $seed
  if ($Edge -eq 'left' -or $Edge -eq 'both') { Add-RoundedEdge $c.X $c.Y 'left' $seed }
  if ($Edge -eq 'right' -or $Edge -eq 'both') { Add-RoundedEdge $c.X $c.Y 'right' $seed }
}

function Make-DirtTile([int]$col, [int]$row, [int]$seed, [string]$Mat = 'Dirt',
                       [string]$Edge = 'none', [switch]$TopLight) {
  $c = Cell $col $row
  # DepthDarken 0.0: SIN degradado propio.
  #
  # Esto es la correccion del fallo que solo se vio jugando. Un tile de tierra puede
  # estar en cualquier altura de un muro de cinco celdas, y no sabe en cual. Si se
  # oscurece hacia su propio borde inferior, al apilarlos sale una CUADRICULA de
  # cuadros claros y oscuros a lo largo de todo el muro. La profundidad real la
  # resuelve level.gd cambiando a las variantes de tierra profunda a partir de
  # DEEP_DIRT_DEPTH: eso si sabe a que altura esta cada celda.
  Draw-Body $sheet $c.X $c.Y $Mat $seed 2.4 0.36 0.0
  if ($Mat -eq 'Deep') { Add-Detail $sheet $c.X $c.Y $Mat $seed 1 }
  if ($Mat -eq 'Dirt' -or $Mat -eq 'Deep') { Add-Pebbles $sheet $c.X $c.Y $seed 5 }
  if ($TopLight) { Add-TopLight $sheet $c.X $c.Y $Mat }
  if ($Edge -eq 'left' -or $Edge -eq 'both') { Add-SideOcclusion $sheet $c.X $c.Y $Mat 'left' }
  if ($Edge -eq 'right' -or $Edge -eq 'both') { Add-SideOcclusion $sheet $c.X $c.Y $Mat 'right' }
}

# --- Fila 0: base y remates de cesped ---
Make-GrassTile 0 0 1001                      # TILE_GRASS
Make-DirtTile  1 0 1002                      # TILE_DIRT
Make-DirtTile  2 0 1003 'Wood' 'both' -TopLight   # TILE_WOOD
Make-DirtTile  3 0 1004 'Stone' 'none' -TopLight  # TILE_STONE
Make-GrassTile 4 0 1005 'left'               # TILE_GRASS_LEFT
Make-GrassTile 5 0 1006 'right'              # TILE_GRASS_RIGHT
Make-GrassTile 6 0 1007 'both'               # TILE_GRASS_SINGLE
Make-GrassTile 7 0 1008                      # variante

# --- Fila 1: variantes de cesped y tierra ---
Make-GrassTile 0 1 1011
Make-GrassTile 1 1 1012
Make-GrassTile 2 1 1013
Make-DirtTile  3 1 1014
Make-DirtTile  4 1 1015
Make-DirtTile  5 1 1016
Make-DirtTile  6 1 1017 'Dirt' 'left'        # TILE_DIRT_LEFT
Make-DirtTile  7 1 1018 'Dirt' 'right'       # TILE_DIRT_RIGHT

# --- Fila 2: columna, tierra profunda y esquinas ---
Make-DirtTile  0 2 1021 'Dirt' 'both'        # TILE_DIRT_COLUMN
Make-DirtTile  1 2 1022 'Deep'
Make-DirtTile  2 2 1023 'Deep'
Make-DirtTile  3 2 1024 'Deep'
Make-GrassTile 4 2 1025 'left'               # TILE_CORNER_OUT_LEFT
Make-GrassTile 5 2 1026 'right'              # TILE_CORNER_OUT_RIGHT
Make-DirtTile  6 2 1027 'Dirt' 'left'        # TILE_CORNER_IN_LEFT
Make-DirtTile  7 2 1028 'Dirt' 'right'       # TILE_CORNER_IN_RIGHT

# --- Fila 3: plataformas y madera ---
# Las plataformas son finas: masa de 12 px con aire arriba y abajo. Se dibujan a mano
# porque su silueta no es un tile completo.
# Plataforma de tablones que ocupa el tile ENTERO.
#
# La primera version dibujaba una tira de 12 px y dejaba el resto transparente. En el
# atlas eso se ve como un hueco negro, y en juego dejaba la plataforma flotando sobre
# nada con el borde cortado. Las plataformas del juego son solidas de tile completo:
# lo que las distingue es la veta de los tablones y el remate, no ser mas finas.
function Make-Platform([int]$col, [int]$row, [int]$seed, [string]$Edge) {
  $c = Cell $col $row
  $ramp = $script:MatRamps.Wood
  Draw-Body $sheet $c.X $c.Y 'Wood' $seed 7.0 0.22

  # Vetas horizontales: dos tablones por tile, junta oscura con luz debajo.
  foreach ($y in @(0, 16)) {
    for ($x = 0; $x -lt $TILE; $x++) {
      Set-Px $sheet ($c.X + $x) ($c.Y + $y) $ramp[2]
      Set-Px $sheet ($c.X + $x) ($c.Y + $y + 1) $ramp[6]
    }
  }
  # Vetas finas de la madera, siguiendo el grano.
  for ($x = 0; $x -lt $TILE; $x++) {
    for ($y = 3; $y -lt $TILE; $y += 5) {
      $n = Get-ValueNoise $x $y ($seed + 31) 8.0 $TILE
      if ($n -gt 0.58) { Set-Px $sheet ($c.X + $x) ($c.Y + $y) $ramp[2] }
    }
  }
  if ($Edge -eq 'left' -or $Edge -eq 'both') { Add-SideOcclusion $sheet $c.X $c.Y 'Wood' 'left' }
  if ($Edge -eq 'right' -or $Edge -eq 'both') { Add-SideOcclusion $sheet $c.X $c.Y 'Wood' 'right' }
}
Make-Platform 0 3 1031 'left'
Make-Platform 1 3 1032 'none'
Make-Platform 2 3 1033 'right'
Make-Platform 3 3 1034 'both'
Make-DirtTile 4 3 1035 'Wood' 'left' -TopLight
Make-DirtTile 5 3 1036 'Wood' 'right' -TopLight
Make-DirtTile 6 3 1037 'Wood' 'both' -TopLight
Make-DirtTile 7 3 1038 'Stone' 'none' -TopLight

# --- Fila 4: piedra, ladrillo secreto, base y sombra de contacto ---
Make-DirtTile 0 4 1041 'Stone'
Make-DirtTile 1 4 1042 'Stone'
foreach ($i in 0..3) {
  $col = 2 + $i
  $c = Cell $col 4
  Draw-Body $sheet $c.X $c.Y 'Brick' (1050 + $i) 6.0 0.22
  # Junta horizontal y vertical alternada: ladrillo de verdad, no cuadricula.
  $bh = 8
  for ($y = 0; $y -lt $TILE; $y++) {
    if ($y % $bh -eq 0) {
      for ($x = 0; $x -lt $TILE; $x++) { Set-Px $sheet ($c.X + $x) ($c.Y + $y) $script:MatRamps.Brick[0] }
      for ($x = 0; $x -lt $TILE; $x++) { Set-Px $sheet ($c.X + $x) ($c.Y + $y + 1) $script:MatRamps.Brick[3] }
    }
  }
  for ($row2 = 0; $row2 -lt ($TILE / $bh); $row2++) {
    $offset = if ($row2 % 2 -eq 0) { 0 } else { 16 }
    for ($y = 1; $y -lt $bh; $y++) {
      Set-Px $sheet ($c.X + $offset) ($c.Y + $row2 * $bh + $y) $script:MatRamps.Brick[0]
    }
  }
}
Make-DirtTile 6 4 1055 'Deep'                # TILE_DIRT_BOTTOM

# Sombra de contacto: degradado tramado transparente, no un rectangulo negro.
$c = Cell 7 4
for ($y = 0; $y -lt 10; $y++) {
  $t = 1.0 - ($y / 10.0)
  for ($x = 0; $x -lt $TILE; $x++) {
    if (Test-Dither ($c.X + $x) ($c.Y + $y) ($t * 0.75)) {
      Set-Px $sheet ($c.X + $x) ($c.Y + $y) (New-Color 20 14 34 150)
    }
  }
}

# --- Fila 5: decoracion sin colision ---
function Make-Decor([int]$col, [scriptblock]$Draw) {
  $c = Cell $col 5
  & $Draw $c.X $c.Y
}

# Flor
Make-Decor 0 {
  param($ox, $oy)
  $stem = New-Ramp -Steps 7 -Base (New-Color 92 168 60)
  for ($y = 18; $y -lt 30; $y++) { Set-Px $sheet ($ox + 15) ($oy + $y) $stem[3] }
  $pet = New-Ramp -Steps 7 -Base (New-Color 240 196 70)
  Set-Disc $sheet ($ox + 15.5) ($oy + 15.5) 4.5 $pet[3]
  Set-Disc $sheet ($ox + 14.5) ($oy + 14.5) 2.6 $pet[6]
  Set-Disc $sheet ($ox + 15.5) ($oy + 15.5) 1.6 (New-Color 214 128 52)
}
# Mata de hierba. Briznas de 2 px de ancho y no de 1: a 1 px con separacion de 2
# quedaba un peine de rayas verticales, no una mata.
Make-Decor 1 {
  param($ox, $oy)
  $g = $script:MatRamps.Grass
  for ($i = 0; $i -lt 7; $i++) {
    $bx = $ox + 8 + $i * 3
    $h = 8 + [int](9 * (Get-ValueNoise ($bx * 3) $oy 4242 2.5))
    $lean = [int](($i - 3) * 0.6)
    for ($k = 0; $k -lt $h; $k++) {
      $idx = if ($k -gt $h - 3) { 4 } elseif ($k -lt 3) { 1 } else { 2 }
      $sx = $bx + [int]($lean * $k / [double]$h)
      Set-Px $sheet $sx ($oy + 31 - $k) $g[$idx]
      Set-Px $sheet ($sx + 1) ($oy + 31 - $k) $g[[Math]::Max(0, $idx - 1)]
    }
  }
}
# Piedra: media esfera apoyada, con luz arriba-izquierda y sombra propia bajo ella.
Make-Decor 2 {
  param($ox, $oy)
  $s = $script:MatRamps.Stone
  Set-Disc $sheet ($ox + 16) ($oy + 25) 7.0 $s[3]
  Set-Rect $sheet ($ox + 6) ($oy + 26) 21 6 (New-Color 0 0 0 0)
  Set-Disc $sheet ($ox + 16) ($oy + 25) 7.0 $s[3]
  Set-Rect $sheet ($ox + 6) ($oy + 27) 21 5 (New-Color 0 0 0 0)
  Set-Disc $sheet ($ox + 13.5) ($oy + 22.5) 3.2 $s[6]
  Set-Disc $sheet ($ox + 19) ($oy + 25) 2.4 $s[2]
  for ($x = 8; $x -lt 25; $x++) { Set-Px $sheet ($ox + $x) ($oy + 27) $s[0] }
}
# Seta
Make-Decor 3 {
  param($ox, $oy)
  $cap = New-Ramp -Steps 7 -Base (New-Color 214 84 96)
  $stalk = New-Ramp -Steps 7 -Base (New-Color 232 220 198)
  Set-Rect $sheet ($ox + 13) ($oy + 20) 6 11 $stalk[3]
  Set-Rect $sheet ($ox + 13) ($oy + 20) 2 11 $stalk[6]
  Set-Disc $sheet ($ox + 16) ($oy + 19) 8.0 $cap[3]
  Set-Rect $sheet ($ox + 8) ($oy + 20) 17 12 (New-Color 0 0 0 0)
  Set-Disc $sheet ($ox + 13) ($oy + 16) 4.0 $cap[6]
  Set-Disc $sheet ($ox + 20) ($oy + 18) 2.2 $stalk[4]
}
# Monticulo de tierra: media cupula apoyada en el suelo, no un circulo flotando.
Make-Decor 4 {
  param($ox, $oy)
  $d = $script:MatRamps.Dirt
  Set-Disc $sheet ($ox + 16) ($oy + 31) 10.0 $d[3]
  Set-Rect $sheet ($ox + 4) ($oy + 32) 25 4 (New-Color 0 0 0 0)
  Set-Disc $sheet ($ox + 12.5) ($oy + 27.5) 4.0 $d[6]
  Set-Disc $sheet ($ox + 21) ($oy + 30) 3.0 $d[2]
  for ($x = 6; $x -lt 27; $x++) { Set-Px $sheet ($ox + $x) ($oy + 31) $d[2] }
}
# Rama seca
Make-Decor 5 {
  param($ox, $oy)
  $w = $script:MatRamps.Wood
  for ($x = 6; $x -lt 26; $x++) {
    $y = 28 + [int](2 * [Math]::Sin($x / 3.0))
    Set-Px $sheet ($ox + $x) ($oy + $y) $w[2]
    Set-Px $sheet ($ox + $x) ($oy + $y - 1) $w[4]
  }
}
# Brote de cristal (guino al tema del juego)
Make-Decor 6 {
  param($ox, $oy)
  $cr = New-Ramp -Steps 7 -Base (New-Color 122 214 232)
  for ($y = 0; $y -lt 14; $y++) {
    $half = [int](1 + (14 - $y) * 0.28)
    for ($x = -$half; $x -le $half; $x++) {
      $idx = if ($x -lt 0) { 4 } elseif ($x -eq $half) { 1 } else { 2 }
      Set-Px $sheet ($ox + 16 + $x) ($oy + 17 + $y) $cr[$idx]
    }
  }
}

# ---------------------------------------------------------------------------
# FILAS 6-9: el catalogo ampliado
# ---------------------------------------------------------------------------
#
# Todo lo de aqui se dibuja SOBRE un tile base ya pintado, no desde cero. Asi las
# variantes comparten el material exacto del suelo normal y encajan sin costura; si
# cada una se pintase por su cuenta, se notaria el salto al ponerlas seguidas.

$CRYSTAL = New-Ramp -Steps 7 -Base (New-Color 122 214 232)
$MOSS    = New-Ramp -Steps 7 -Base (New-Color  74 148  74)

# Flores diminutas asomando entre la hierba.
function Add-Flowers([int]$ox, [int]$oy, [int]$Seed, [int]$Count = 3) {
  $rand = New-Object System.Random ($Seed)
  $tints = @((New-Color 244 208  86), (New-Color 236 132 176), (New-Color 232 240 250))
  for ($i = 0; $i -lt $Count; $i++) {
    $x = $rand.Next(3, $TILE - 4)
    $y = $rand.Next(2, 8)
    $c = $tints[$rand.Next(0, 3)]
    Set-Px $sheet ($ox + $x) ($oy + $y) $c
    Set-Px $sheet ($ox + $x + 1) ($oy + $y) $c
    Set-Px $sheet ($ox + $x) ($oy + $y + 1) $c
    # Un pixel de sombra propia: sin el, la flor flota sobre la hierba.
    Set-Px $sheet ($ox + $x + 1) ($oy + $y + 1) $script:MatRamps.Grass[1]
  }
}

# Mata de musgo: verde mas frio y oscuro que el cesped, en manchas redondeadas.
function Add-Moss([int]$ox, [int]$oy, [int]$Seed, [int]$YFrom = 10) {
  for ($y = $YFrom; $y -lt $TILE; $y++) {
    for ($x = 0; $x -lt $TILE; $x++) {
      $n = Get-ValueNoise $x $y ($Seed + 555) 8.0 $TILE
      if ($n -gt 0.70) {
        $idx = if ($n -gt 0.80) { 4 } else { 2 }
        Set-Px $sheet ($ox + $x) ($oy + $y) $MOSS[$idx]
      }
    }
  }
}

# Veta de cristal dentro de la tierra. Es el material que da nombre al juego asomando
# en el terreno: ata el escenario a la mecanica sin decir nada.
function Add-CrystalVein([int]$ox, [int]$oy, [int]$Seed) {
  $rand = New-Object System.Random ($Seed)
  $x = $rand.Next(6, $TILE - 10)
  $y = $rand.Next(13, $TILE - 10)
  for ($i = 0; $i -lt 3; $i++) {
    $h = $rand.Next(4, 8)
    $bx = $x + $i * 4 + $rand.Next(-1, 2)
    $by = $y + $rand.Next(-2, 3)
    for ($k = 0; $k -lt $h; $k++) {
      $half = [int](1 + (($h - $k) * 0.22))
      for ($dx = -$half; $dx -le $half; $dx++) {
        $idx = if ($dx -lt 0) { 5 } elseif ($dx -eq $half) { 1 } else { 3 }
        Set-Px $sheet ($ox + $bx + $dx) ($oy + $by + $k) $CRYSTAL[$idx]
      }
    }
  }
}

# Raiz gruesa. Con luz en el lomo y sombra debajo, para que cruce por delante.
function Add-Root([int]$ox, [int]$oy, [int]$Seed, [switch]$Vertical) {
  $w = $script:MatRamps.Wood
  $rand = New-Object System.Random ($Seed)
  $base = $rand.Next(14, $TILE - 8)
  for ($t = 0; $t -lt $TILE; $t++) {
    $off = [int](3 * [Math]::Sin(($t + $Seed % 7) / 5.0))
    for ($k = 0; $k -lt 3; $k++) {
      if ($Vertical) {
        $px = $ox + $base + $off + $k
        $py = $oy + $t
      } else {
        $px = $ox + $t
        $py = $oy + $base + $off + $k
      }
      $idx = if ($k -eq 0) { 5 } elseif ($k -eq 2) { 1 } else { 3 }
      Set-Px $sheet $px $py $w[$idx]
    }
  }
}

# Bolsa de grava: muchos guijarros juntos.
function Add-GravelPocket([int]$ox, [int]$oy, [int]$Seed) {
  Add-Pebbles $sheet $ox $oy ($Seed + 12) 14
}

# Pequenos huecos erosionados dentro de la masa. Se mantienen lejos de la superficie
# jugable: dejan asomar el fondo sin prometer un hueco fisico.
function Add-ErosionPockets([int]$ox, [int]$oy, [int]$Seed, [int]$Count = 3) {
  $rand = New-Object System.Random $Seed
  for ($i = 0; $i -lt $Count; $i++) {
    $cx = $rand.Next(5, $TILE - 5)
    $cy = $rand.Next(13, $TILE - 4)
    $rx = $rand.Next(1, 3)
    $ry = $rand.Next(1, 3)
    for ($dy = -$ry; $dy -le $ry; $dy++) {
      for ($dx = -$rx; $dx -le $rx; $dx++) {
        if (($dx * $dx) / [double]($rx * $rx + 1) +
            ($dy * $dy) / [double]($ry * $ry + 1) -le 1.0) {
          Set-Px $sheet ($ox + $cx + $dx) ($oy + $cy + $dy) (New-Color 0 0 0 0)
        }
      }
    }
  }
}

# --- Fila 6: superficie con vida ---
for ($i = 0; $i -lt 8; $i++) { Make-GrassTile $i 6 (2100 + $i) }
$c = Cell 0 6; Add-Flowers $c.X $c.Y 2200 3
$c = Cell 1 6; Add-Moss    $c.X $c.Y 2201 12
$c = Cell 2 6; Add-Flowers $c.X $c.Y 2202 5
$c = Cell 3 6; Add-Pebbles $sheet $c.X $c.Y 2203 9
$c = Cell 4 6; Add-Flowers $c.X $c.Y 2204 2; Add-Moss $c.X $c.Y 2214 14
$c = Cell 5 6; Add-CrystalVein $c.X $c.Y 2205
$c = Cell 6 6; Add-Flowers $c.X $c.Y 2206 4
$c = Cell 7 6; Add-GravelPocket $c.X $c.Y 2207
foreach ($i in @(1, 4, 5, 7)) {
  $c = Cell $i 6
  Add-ErosionPockets $c.X $c.Y (2260 + $i) 2
}

# --- Fila 7: tierra con historia ---
for ($i = 0; $i -lt 8; $i++) {
  $mat = if ($i -lt 5) { 'Dirt' } else { 'Deep' }
  Make-DirtTile $i 7 (2300 + $i) $mat
}
$c = Cell 0 7; Add-Root $c.X $c.Y 2300
$c = Cell 1 7; Add-CrystalVein $c.X $c.Y 2301
$c = Cell 2 7; Add-GravelPocket $c.X $c.Y 2302
$c = Cell 3 7; Add-GravelPocket $c.X $c.Y 2303
$c = Cell 4 7; Add-Moss $c.X $c.Y 2304 2
$c = Cell 5 7; Add-CrystalVein $c.X $c.Y 2305
$c = Cell 6 7; Add-GravelPocket $c.X $c.Y 2306
$c = Cell 7 7; Add-Moss $c.X $c.Y 2307 4
foreach ($i in @(0, 1, 4, 5, 7)) {
  $c = Cell $i 7
  Add-ErosionPockets $c.X $c.Y (2360 + $i) 3
}

# --- Fila 8: muro de fondo, SIN colision ---
#
# Es la fila que mas cambia la sensacion de un mapa y la que no existia. Un hueco
# excavado sin muro detras es un agujero al vacio; con muro, es una galeria. Va mas
# oscuro y desaturado a proposito: tiene que hundirse, no competir con el suelo por
# el que se camina.
function Make-BackWall([int]$col, [int]$seed, [string]$Mat, [scriptblock]$Extra = $null) {
  $c = Cell $col 8
  Draw-Body $sheet $c.X $c.Y $Mat $seed 2.4 0.26
  if ($null -ne $Extra) { & $Extra $c.X $c.Y }
  # Oscurecer y desaturar todo el tile: es el truco de profundidad de toda la vida.
  for ($y = 0; $y -lt $TILE; $y++) {
    for ($x = 0; $x -lt $TILE; $x++) {
      $p = Get-Px $sheet ($c.X + $x) ($c.Y + $y)
      $grey = ($p.R * 0.35 + $p.G * 0.45 + $p.B * 0.20)
      Set-Px $sheet ($c.X + $x) ($c.Y + $y) (New-Color `
        ([int](($p.R * 0.45 + $grey * 0.55) * 0.52)) `
        ([int](($p.G * 0.45 + $grey * 0.55) * 0.52)) `
        ([int](($p.B * 0.45 + $grey * 0.55) * 0.60)))
    }
  }
}
Make-BackWall 0 2400 'Dirt'
Make-BackWall 1 2401 'Dirt'  { param($x,$y) Add-Root $x $y 2401 }
Make-BackWall 2 2402 'Dirt'  { param($x,$y) Add-GravelPocket $x $y 2402 }
Make-BackWall 3 2403 'Deep'
Make-BackWall 4 2404 'Stone'
Make-BackWall 5 2405 'Stone' { param($x,$y) Add-CrystalVein $x $y 2405 }
Make-BackWall 6 2406 'Deep'  { param($x,$y) Add-Root $x $y 2406 -Vertical }
Make-BackWall 7 2407 'Brick'

# --- Fila 9: remates colgantes, sobre fondo transparente ---
#
# Lo que cuelga de un saliente es lo que rompe la horizontal y da el aire selvatico de
# la referencia. Van sin colision, encima del borde de una plataforma.
function Make-Hanging([int]$col, [scriptblock]$Draw) {
  $c = Cell $col 9
  & $Draw $c.X $c.Y
}
# Enredaderas cortas y largas
foreach ($pair in @(@(0, 12), @(1, 24))) {
  Make-Hanging $pair[0] {
    param($ox, $oy)
    $len = $pair[1]
    for ($i = 0; $i -lt 5; $i++) {
      $x = 3 + $i * 6 + [int](3 * (Get-ValueNoise ($i * 13) 0 (2500 + $pair[0]) 2.0))
      $h = [int]($len * (0.5 + (Get-ValueNoise $x 7 (2510 + $pair[0]) 3.0)))
      for ($k = 0; $k -lt $h -and $k -lt $TILE; $k++) {
        $sway = [int](1.5 * [Math]::Sin($k / 4.0))
        Set-Px $sheet ($ox + $x + $sway) ($oy + $k) $MOSS[3]
        Set-Px $sheet ($ox + $x + $sway - 1) ($oy + $k) $MOSS[5]
        # Hojas cada pocos pixeles.
        if ($k % 5 -eq 3) {
          Set-Px $sheet ($ox + $x + $sway + 1) ($oy + $k) $script:MatRamps.Grass[4]
          Set-Px $sheet ($ox + $x + $sway - 2) ($oy + $k + 1) $script:MatRamps.Grass[3]
        }
      }
    }
  }
}
# Raices colgantes
Make-Hanging 2 {
  param($ox, $oy)
  $w = $script:MatRamps.Wood
  for ($i = 0; $i -lt 4; $i++) {
    $x = 4 + $i * 7
    $h = 10 + [int](14 * (Get-ValueNoise ($x * 5) 3 2520 2.5))
    for ($k = 0; $k -lt $h -and $k -lt $TILE; $k++) {
      $sway = [int](2 * [Math]::Sin($k / 6.0 + $i))
      Set-Px $sheet ($ox + $x + $sway) ($oy + $k) $w[3]
      Set-Px $sheet ($ox + $x + $sway - 1) ($oy + $k) $w[5]
    }
  }
}
# Borde de roca que sobresale
Make-Hanging 3 {
  param($ox, $oy)
  $s = $script:MatRamps.Stone
  for ($x = 0; $x -lt $TILE; $x++) {
    $h = 6 + [int](6 * (Get-ValueNoise ($x * 3) 0 2530 5.0))
    for ($y = 0; $y -lt $h; $y++) {
      $idx = if ($y -le 1) { 5 } elseif ($y -ge $h - 2) { 1 } else { 3 }
      Set-Px $sheet ($ox + $x) ($oy + $y) $s[$idx]
    }
  }
}
# Mata de hierba colgando del borde
Make-Hanging 4 {
  param($ox, $oy)
  $g = $script:MatRamps.Grass
  for ($x = 0; $x -lt $TILE; $x++) {
    $h = [int](12 * (Get-ValueNoise ($x * 4) 1 2540 3.0))
    for ($k = 0; $k -lt $h; $k++) {
      $idx = if ($k -lt 2) { 5 } elseif ($k -gt $h - 3) { 0 } else { 3 }
      Set-Px $sheet ($ox + $x) ($oy + $k) $g[$idx]
    }
  }
}
# Musgo goteando
Make-Hanging 5 {
  param($ox, $oy)
  for ($x = 0; $x -lt $TILE; $x++) {
    $h = [int](9 * (Get-ValueNoise ($x * 6) 2 2550 2.2))
    for ($k = 0; $k -lt $h; $k++) {
      Set-Px $sheet ($ox + $x) ($oy + $k) $MOSS[[Math]::Max(0, 4 - $k)]
    }
  }
}
# Racimo de cristales colgando: el remate tematico del mundo.
Make-Hanging 6 {
  param($ox, $oy)
  for ($i = 0; $i -lt 4; $i++) {
    $x = 5 + $i * 7
    $h = 8 + $i % 3 * 5
    for ($k = 0; $k -lt $h; $k++) {
      $half = [int](1 + (($h - $k) * 0.20))
      for ($dx = -$half; $dx -le $half; $dx++) {
        $idx = if ($dx -lt 0) { 5 } elseif ($dx -eq $half) { 1 } else { 3 }
        Set-Px $sheet ($ox + $x + $dx) ($oy + $k) $CRYSTAL[$idx]
      }
    }
  }
}
# Hojas sueltas cayendo
Make-Hanging 7 {
  param($ox, $oy)
  $g = $script:MatRamps.Grass
  $rand = New-Object System.Random 2570
  for ($i = 0; $i -lt 7; $i++) {
    $x = $rand.Next(2, $TILE - 3); $y = $rand.Next(1, $TILE - 3)
    Set-Px $sheet ($ox + $x) ($oy + $y) $g[4]
    Set-Px $sheet ($ox + $x + 1) ($oy + $y) $g[2]
    Set-Px $sheet ($ox + $x) ($oy + $y + 1) $g[1]
  }
}

# --- Fila 10: segundos bordes y plataformas naturales ---
#
# Los bordes de topologia rara eran hasta ahora piezas unicas. Esta fila duplica las
# siluetas que mas llaman la atencion y evita que cada saliente repita el mismo perfil.
Make-GrassTile 0 10 2600 'left'
$c = Cell 0 10; Add-Root $c.X $c.Y 2610 -Vertical; Add-ErosionPockets $c.X $c.Y 2620 2
Make-GrassTile 1 10 2601 'right'
$c = Cell 1 10; Add-Moss $c.X $c.Y 2611 8; Add-ErosionPockets $c.X $c.Y 2621 2
Make-GrassTile 2 10 2602 'both'
$c = Cell 2 10; Add-CrystalVein $c.X $c.Y 2612; Add-ErosionPockets $c.X $c.Y 2622 3

function Make-NaturalPlatform([int]$col, [int]$seed, [string]$Edge) {
  Make-GrassTile $col 10 $seed $Edge
  $c = Cell $col 10
  # Perfil inferior ondulado y profundo en el centro. La fisica sigue siendo la
  # franja one-way superior; solo cambia la silueta visible.
  for ($x = 0; $x -lt $TILE; $x++) {
    $edgeFactor = [Math]::Min($x, $TILE - 1 - $x) / 15.0
    $noise = Get-ValueNoise $x 0 2670 4.0 $TILE
    $depth = 11 + [int](13 * $edgeFactor + 5 * $noise)
    for ($y = $depth; $y -lt $TILE; $y++) {
      Set-Px $sheet ($c.X + $x) ($c.Y + $y) (New-Color 0 0 0 0)
    }
  }
  if ($col % 2 -eq 0) { Add-Root $c.X $c.Y ($seed + 90) -Vertical }
  else { Add-CrystalVein $c.X $c.Y ($seed + 90) }
}
Make-NaturalPlatform 3 2633 'left'
Make-NaturalPlatform 4 2634 'none'
Make-NaturalPlatform 5 2635 'right'
Make-NaturalPlatform 6 2636 'both'
Make-DirtTile 7 10 2637 'Stone' 'none' -TopLight
$c = Cell 7 10; Add-Moss $c.X $c.Y 2647 5; Add-ErosionPockets $c.X $c.Y 2657 4

# --- Fila 11: overlays de transicion, siempre sin colision ---
function Make-Transition([int]$col, [scriptblock]$Draw) {
  $c = Cell $col 11
  & $Draw $c.X $c.Y
}

Make-Transition 0 { param($ox,$oy) Add-Root $ox $oy 2710 }
Make-Transition 1 { param($ox,$oy) Add-Root $ox $oy 2711 -Vertical }
Make-Transition 2 {
  param($ox,$oy)
  $s = $script:MatRamps.Stone
  for ($x = 0; $x -lt $TILE; $x++) {
    $h = 5 + [int](9 * (Get-ValueNoise $x 0 2720 4.0 $TILE))
    for ($y = 0; $y -lt $h; $y++) {
      $idx = if ($y -lt 2) { 5 } elseif ($y -ge $h - 2) { 1 } else { 3 }
      Set-Px $sheet ($ox + $x) ($oy + $y) $s[$idx]
    }
  }
  Add-Moss $ox $oy 2721 0
}
Make-Transition 3 { param($ox,$oy) Add-CrystalVein $ox $oy 2730 }
Make-Transition 4 {
  param($ox,$oy)
  for ($x = 0; $x -lt $TILE; $x++) {
    $h = 2 + [int](8 * (Get-ValueNoise ($x * 3) 0 2740 4.0 $TILE))
    for ($y = 0; $y -lt $h; $y++) {
      Set-Px $sheet ($ox + $x) ($oy + $y) $MOSS[[Math]::Max(1, 5 - $y)]
    }
  }
}
Make-Transition 5 {
  param($ox,$oy)
  $s = $script:MatRamps.Stone
  foreach ($p in @(@(4,19,5), @(13,15,7), @(24,20,6), @(30,17,4))) {
    Set-Disc $sheet ($ox + $p[0]) ($oy + $p[1]) $p[2] $s[2]
    Set-Px $sheet ($ox + $p[0] - 1) ($oy + $p[1] - 2) $s[5]
  }
}
Make-Transition 6 {
  param($ox,$oy)
  Add-Flowers $ox $oy 2760 5
  $g = $script:MatRamps.Grass
  for ($x = 0; $x -lt $TILE; $x += 4) {
    $h = 2 + [int](5 * (Get-ValueNoise $x 0 2761 4.0 $TILE))
    for ($y = 0; $y -lt $h; $y++) {
      Set-Px $sheet ($ox + $x) ($oy + 10 - $y) $g[3]
    }
  }
}
Make-Transition 7 {
  param($ox,$oy)
  for ($y = 2; $y -lt $TILE; $y++) {
    $x = 16 + [int](3 * [Math]::Sin($y / 5.0))
    Set-Px $sheet ($ox + $x) ($oy + $y) $CRYSTAL[5]
    if ($y % 7 -eq 0) { Set-Px $sheet ($ox + $x + 1) ($oy + $y) $CRYSTAL[2] }
  }
}

# --- Fila 12: roca que rompe la vertical ---
function Add-RockEdge([int]$ox, [int]$oy, [string]$Side, [int]$Seed) {
  $edgeX = if ($Side -eq 'left') { 0 } else { $TILE - 1 }
  $inward = if ($Side -eq 'left') { 1 } else { -1 }
  for ($y = 0; $y -lt $TILE; $y++) {
    $bite = 1 + [int](4 * (Get-ValueNoise $y 0 $Seed 4.0 $TILE))
    if ($y % 11 -in @(0, 1)) { $bite += 2 }
    for ($x = 0; $x -lt $bite; $x++) {
      Set-Px $sheet ($ox + $edgeX + $inward * $x) ($oy + $y) (New-Color 0 0 0 0)
    }
    $lip = $edgeX + $inward * $bite
    Set-Px $sheet ($ox + $lip) ($oy + $y) $script:MatRamps.Stone[2]
    if ($y % 7 -eq 0) {
      Set-Px $sheet ($ox + $lip + $inward) ($oy + $y) $script:MatRamps.Stone[5]
    }
  }
}

function Make-RockEdge([int]$col, [int]$seed, [string]$Edge, [switch]$Top) {
  Make-DirtTile $col 12 $seed 'Stone' 'none' -TopLight:$Top
  $c = Cell $col 12
  if ($Edge -eq 'left' -or $Edge -eq 'both') {
    Add-RockEdge $c.X $c.Y 'left' ($seed + 10)
  }
  if ($Edge -eq 'right' -or $Edge -eq 'both') {
    Add-RockEdge $c.X $c.Y 'right' ($seed + 20)
  }
}
Make-RockEdge 0 2800 'left'
Make-RockEdge 1 2801 'right'
Make-RockEdge 2 2802 'both'
Make-RockEdge 3 2803 'left' -Top
Make-RockEdge 4 2804 'right' -Top
Make-RockEdge 5 2805 'both' -Top
Make-RockEdge 6 2806 'none'
$c = Cell 6 12; Add-CrystalVein $c.X $c.Y 2816
Make-RockEdge 7 2807 'none' -Top
$c = Cell 7 12; Add-ErosionPockets $c.X $c.Y 2817 4

# --- Fila 13: madera fina, rota y organica ---
function Make-OrganicWood([int]$col, [int]$seed, [string]$Edge, [int]$Variant) {
  $c = Cell $col 13
  $w = $script:MatRamps.Wood
  for ($x = 0; $x -lt $TILE; $x++) {
    $bottom = 10 + [int](4 * (Get-ValueNoise $x 0 (2900 + $Variant) 4.0 $TILE))
    if (($x + $Variant * 3) % 13 -in @(0, 1)) { $bottom -= 3 }
    for ($y = 0; $y -lt $bottom; $y++) {
      $idx = if ($y -lt 2) { 6 } elseif ($y -ge $bottom - 2) { 1 } else { 3 }
      Set-Px $sheet ($c.X + $x) ($c.Y + $y) $w[$idx]
    }
    if ($x % 9 -eq ($Variant % 4)) {
      Set-Px $sheet ($c.X + $x) ($c.Y + 3) $w[1]
      Set-Px $sheet ($c.X + $x) ($c.Y + 4) $w[5]
    }
  }
  if ($Edge -eq 'left' -or $Edge -eq 'both') {
    for ($y = 0; $y -lt 8; $y++) {
      for ($x = 0; $x -lt (6 - $y / 2); $x++) {
        Set-Px $sheet ($c.X + $x) ($c.Y + $y) (New-Color 0 0 0 0)
      }
    }
  }
  if ($Edge -eq 'right' -or $Edge -eq 'both') {
    for ($y = 0; $y -lt 8; $y++) {
      for ($x = 0; $x -lt (6 - $y / 2); $x++) {
        Set-Px $sheet ($c.X + $TILE - 1 - $x) ($c.Y + $y) (New-Color 0 0 0 0)
      }
    }
  }
  # Raices/cuerdas cortas que invaden la celda de aire inferior.
  foreach ($x in @((7 + $Variant), (22 - $Variant))) {
    $len = 8 + (($x + $seed) % 12)
    for ($y = 8; $y -lt [Math]::Min($TILE, $len + 8); $y++) {
      $sway = [int](2 * [Math]::Sin(($y + $Variant) / 4.0))
      Set-Px $sheet ($c.X + $x + $sway) ($c.Y + $y) $w[2]
      if ($y % 5 -eq 0) { Set-Px $sheet ($c.X + $x + $sway + 1) ($c.Y + $y) $w[5] }
    }
  }
}
Make-OrganicWood 0 2900 'left' 0
Make-OrganicWood 1 2901 'none' 1
Make-OrganicWood 2 2902 'right' 2
Make-OrganicWood 3 2903 'both' 3
Make-OrganicWood 4 2904 'left' 4
Make-OrganicWood 5 2905 'none' 5
Make-OrganicWood 6 2906 'right' 6
Make-OrganicWood 7 2907 'both' 7

# Oclusion global en la decoracion: le da volumen sin contorno negro.
Add-EdgeOcclusion $sheet -Strength 0.80 -Radius 1

$target = Join-Path $root "assets\tilesets\forest_tiles.png"
Save-Art $sheet $target
$sheet.Dispose()
