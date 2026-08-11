# Reescribe los nueve mapas jugables de Montanas Heladas (ice_01..ice_09).
#
# POR QUE UN GENERADOR Y NO NUEVE MAPAS A MANO. Los mapas viejos eran el mismo
# esqueleto nueve veces: una escalera diagonal de plataformas flotantes con los
# cristales 1..7 en las mismas filas y el inicio y la meta en el mismo sitio. Al
# rehacerlos lo que hay que garantizar es aburrido y mecanico —suelo continuo,
# escalones que no superen el salto, cristales apoyados— y es justo lo que se falla
# dibujando a ojo. Definiendo cada nivel por su PERFIL DE ALTURAS, esas tres cosas
# salen por construccion y el diseno se concentra en la silueta y el ritmo.
#
# La fisica manda: el salto efectivo son 72 px sobre celdas de 32, o sea 2 celdas con
# 8 px de margen. Ningun escalon del perfil sube mas de 2, y los fosos no pasan de 3
# celdas de ancho.
#
# Uso:  powershell -ExecutionPolicy Bypass -File tools\gen_world2_maps.ps1

$ErrorActionPreference = 'Stop'
# Todos los problemas de colocacion se acumulan y se informan JUNTOS al final: un
# generador que aborta al primero obliga a nueve pasadas para nueve niveles.
$script:Problems = New-Object System.Collections.ArrayList
$root = Split-Path -Parent $PSScriptRoot

# --- Utilidades de perfil -------------------------------------------------

# Construye un perfil de alturas a partir de tramos {W=ancho; H=fila del suelo} o
# {W=ancho; Pit=$true} para un foso. Valida que ningun escalon supere 2 celdas.
function New-Profile([object[]]$Segments) {
  $heights = New-Object System.Collections.ArrayList
  $previous = $null
  foreach ($seg in $Segments) {
    $isPit = $seg.ContainsKey('Pit') -and $seg.Pit
    if (-not $isPit) {
      if ($null -ne $previous -and [Math]::Abs($seg.H - $previous) -gt 2) {
        throw "Escalon de $([Math]::Abs($seg.H - $previous)) celdas: el salto solo cubre 2"
      }
      $previous = $seg.H
    } elseif ($seg.W -gt 3) {
      throw "Foso de $($seg.W) celdas: el salto solo cruza 3"
    }
    for ($i = 0; $i -lt $seg.W; $i++) {
      [void]$heights.Add($(if ($isPit) { -1 } else { $seg.H }))
    }
  }
  return $heights.ToArray()
}

# Pinta el mapa: aire arriba, '#' desde la altura del perfil hasta abajo.
function New-Map([int[]]$Heights, [int]$Rows, [hashtable]$Entities, [object[]]$Extra, [string]$LevelId) {
  $width = $Heights.Count
  $grid = @()
  for ($y = 0; $y -lt $Rows; $y++) { $grid += ,(New-Object char[] $width) }
  for ($y = 0; $y -lt $Rows; $y++) { for ($x = 0; $x -lt $width; $x++) { $grid[$y][$x] = '.' } }

  for ($x = 0; $x -lt $width; $x++) {
    $h = $Heights[$x]
    if ($h -lt 0) { continue }
    for ($y = $h; $y -lt $Rows; $y++) { $grid[$y][$x] = '#' }
  }

  # Bloques sueltos (techos de roca, repisas, plataformas de una via).
  foreach ($block in $Extra) {
    for ($i = 0; $i -lt $block.W; $i++) {
      $x = $block.X + $i
      if ($x -lt 0 -or $x -ge $width) { continue }
      # OJO con el nombre: en PowerShell las variables NO distinguen mayusculas, asi
      # que llamar a esto $rows machacaba el parametro $Rows y el mapa salia de una
      # sola fila. Mismo aviso que la cabecera de gen_tileset.ps1.
      $blockRows = if ($block.ContainsKey('H')) { $block.H } else { 1 }
      for ($j = 0; $j -lt $blockRows; $j++) {
        $y = $block.Y + $j
        if ($y -ge 0 -and $y -lt $Rows) { $grid[$y][$x] = [char]$block.S }
      }
    }
  }

  # Entidades: la clave es "x" y el valor el simbolo; se apoyan sobre el suelo.
  # Si una entidad no cabe se AVISA, nunca se descarta. Descartarla en silencio es
  # como se acaba con un nivel de seis cristales que declara siete y no se puede
  # completar: el mapa se genera, nada se queja y el fallo aparece jugando.
  foreach ($key in $Entities.Keys) {
    $spec = $Entities[$key]
    $x = [int]$spec.X
    if ($x -lt 0 -or $x -ge $width) {
      [void]$script:Problems.Add("$LevelId : '$($spec.S)' fuera del mapa en x=$x")
      continue
    }
    $y = if ($spec.ContainsKey('Y')) { [int]$spec.Y } else { $Heights[$x] - 1 }
    if (-not $spec.ContainsKey('Y') -and $Heights[$x] -lt 0) {
      [void]$script:Problems.Add("$LevelId : '$($spec.S)' sobre un foso en x=$x")
      continue
    }
    if ($y -lt 0 -or $y -ge $Rows) {
      [void]$script:Problems.Add("$LevelId : '$($spec.S)' fuera de rango en ($x,$y)")
      continue
    }
    if ($grid[$y][$x] -ne '.') {
      [void]$script:Problems.Add(
        "$LevelId : '$($spec.S)' pisa a '$($grid[$y][$x])' en ($x,$y)")
      continue
    }
    $grid[$y][$x] = [char]$spec.S
  }

  $lines = @()
  for ($y = 0; $y -lt $Rows; $y++) { $lines += (-join $grid[$y]) }
  return $lines
}

function Set-LevelMap([string]$LevelId, [string[]]$Lines) {
  $path = Join-Path $root "resources\levels\$LevelId.tres"
  $text = [System.IO.File]::ReadAllText($path)
  $match = [regex]::Match($text, 'map = "(?s)(.*?)"')
  if (-not $match.Success) { throw "No se encontro el mapa en $LevelId" }
  $new = $Lines -join "\n"
  $text = $text.Replace($match.Groups[1].Value, $new)
  [System.IO.File]::WriteAllText($path, $text, (New-Object System.Text.UTF8Encoding($false)))
  "{0,-8} {1} x {2}" -f $LevelId, $Lines[0].Length, $Lines.Count
}

# --- Los nueve niveles ----------------------------------------------------
#
# Cada uno tiene una silueta reconocible y una mecanica dominante. El orden es la
# curva: primero se aprende a resbalar sobre suelo firme, y solo despues el suelo
# empieza a faltar, a romperse, a caer y a empujar.

$levels = @()

# 1. LLANURA. Lomas suaves y suelo continuo: solo inercia, nada que falle bajo los
#    pies. Es lo contrario de la escalera flotante que habia aqui.
$levels += @{
  Id = 'ice_01'; Rows = 15
  Profile = @(
    @{W=8;H=12}, @{W=6;H=11}, @{W=7;H=12}, @{W=5;H=10}, @{W=8;H=11},
    @{W=6;H=9}, @{W=7;H=10}, @{W=9;H=9}, @{W=8;H=8}
  )
  Entities = @{
    p=@{X=3;S='P'}; f1=@{X=10;S='f'}; c1=@{X=12;S='1'}; b1=@{X=17;S='B'}
    c2=@{X=21;S='2'}; c3=@{X=27;S='3'}; ck=@{X=31;S='C'}; c4=@{X=34;S='4'}
    f2=@{X=38;S='f'}; c5=@{X=41;S='5'}; b2=@{X=45;S='B'}; c6=@{X=50;S='6'}
    c7=@{X=57;S='7'}; g=@{X=61;S='G'}
  }
  Extra = @()
}

# 2. GRIETAS. El suelo empieza a faltar. Fosos cortos y puentes de hielo fragil
#    apoyados en los bordes: la primera vez que pisar algo no basta.
$levels += @{
  Id = 'ice_02'; Rows = 15
  Profile = @(
    @{W=9;H=11}, @{W=3;Pit=$true}, @{W=7;H=11}, @{W=3;Pit=$true}, @{W=6;H=10},
    @{W=2;Pit=$true}, @{W=8;H=10}, @{W=3;Pit=$true}, @{W=7;H=9}, @{W=2;Pit=$true},
    @{W=14;H=9}
  )
  Entities = @{
    p=@{X=3;S='P'}; c1=@{X=7;S='1'}; b1=@{X=14;S='B'}; c2=@{X=17;S='2'}
    c3=@{X=25;S='3'}; ck=@{X=31;S='C'}; c4=@{X=34;S='4'}; f1=@{X=36;S='f'}
    c5=@{X=41;S='5'}; c6=@{X=51;S='6'}; b2=@{X=55;S='B'}; c7=@{X=59;S='7'}
    g=@{X=61;S='G'}
  }
  Extra = @(
    @{X=9;Y=11;W=3;S='I'}, @{X=19;Y=11;W=3;S='I'}, @{X=38;Y=10;W=3;S='I'}
    @{X=49;Y=9;W=2;S='I'}
  )
}

# 3. DESCENSO. Se empieza arriba y se baja. Invierte la silueta de todo el mundo y
#    ensena que caer tambien es una ruta.
$levels += @{
  Id = 'ice_03'; Rows = 16
  Profile = @(
    @{W=7;H=5}, @{W=6;H=7}, @{W=6;H=9}, @{W=3;Pit=$true}, @{W=7;H=9},
    @{W=6;H=11}, @{W=5;H=12}, @{W=3;Pit=$true}, @{W=6;H=12}, @{W=15;H=13}
  )
  Entities = @{
    p=@{X=3;S='P'}; c1=@{X=6;S='1'}; c2=@{X=10;S='2'}; b1=@{X=15;S='B'}
    c3=@{X=18;S='3'}; ck=@{X=26;S='C'}; c4=@{X=29;S='4'}; f1=@{X=33;S='f'}
    c5=@{X=36;S='5'}; c6=@{X=44;S='6'}; b2=@{X=50;S='B'}; c7=@{X=55;S='7'}
    g=@{X=61;S='G'}
  }
  Extra = @()
}

# 4. GALERIA. Techo de roca bajo y carambanos: el peligro viene de arriba y hay que
#    elegir cuando cruzar.
$levels += @{
  Id = 'ice_04'; Rows = 15
  Profile = @(
    @{W=10;H=11}, @{W=2;Pit=$true}, @{W=12;H=11}, @{W=2;Pit=$true}, @{W=12;H=11},
    @{W=2;Pit=$true}, @{W=24;H=11}
  )
  Entities = @{
    p=@{X=3;S='P'}; c1=@{X=7;S='1'}; q1=@{X=13;S='q';Y=6}; c2=@{X=15;S='2'}
    b1=@{X=19;S='B'}; q2=@{X=22;S='q';Y=6}; c3=@{X=21;S='3'}; ck=@{X=28;S='C'}
    q3=@{X=32;S='q';Y=6}; c4=@{X=34;S='4'}; f1=@{X=36;S='f'}; q4=@{X=41;S='q';Y=6}
    c5=@{X=43;S='5'}; c6=@{X=49;S='6'}; b2=@{X=53;S='B'}; c7=@{X=57;S='7'}
    g=@{X=61;S='G'}
  }
  Extra = @(@{X=6;Y=5;W=52;S='S'})
}

# 5. DOS RUTAS. Una repisa alta y el suelo bajo corren en paralelo con balizas
#    termicas repartidas: el frio convierte elegir camino en una decision.
$levels += @{
  Id = 'ice_05'; Rows = 16
  Profile = @(
    @{W=12;H=12}, @{W=3;Pit=$true}, @{W=14;H=12}, @{W=3;Pit=$true}, @{W=14;H=12},
    @{W=18;H=11}
  )
  Entities = @{
    p=@{X=3;S='P'}; r1=@{X=8;S='r'}; c1=@{X=11;S='1'}; c2=@{X=17;S='2'}
    b1=@{X=22;S='B'}; ck=@{X=27;S='C'}; r2=@{X=33;S='r'}; c3=@{X=36;S='3'}
    f1=@{X=40;S='f'}; c4=@{X=44;S='4'}; r3=@{X=49;S='r'}; c5=@{X=53;S='5'}
    b2=@{X=57;S='B'}; g=@{X=62;S='G'}
    c6=@{X=20;S='6';Y=7}; c7=@{X=42;S='7';Y=7}
  }
  Extra = @(
    @{X=16;Y=8;W=8;S='='}, @{X=30;Y=8;W=6;S='='}, @{X=39;Y=8;W=8;S='='}
  )
}

# 6. CAMPO ABIERTO. Monticulos separados y saltadores de escarcha: espacio para
#    esquivar y coberturas donde respirar.
$levels += @{
  Id = 'ice_06'; Rows = 15
  Profile = @(
    @{W=11;H=11}, @{W=4;H=9}, @{W=8;H=11}, @{W=5;H=9}, @{W=9;H=11},
    @{W=4;H=9}, @{W=9;H=11}, @{W=14;H=10}
  )
  Entities = @{
    p=@{X=3;S='P'}; c1=@{X=8;S='1'}; y1=@{X=13;S='y'}; c2=@{X=17;S='2'}
    b1=@{X=21;S='B'}; y2=@{X=25;S='y'}; c3=@{X=28;S='3'}; ck=@{X=32;S='C'}
    c4=@{X=36;S='4'}; y3=@{X=40;S='y'}; f1=@{X=43;S='f'}; c5=@{X=46;S='5'}
    y4=@{X=50;S='y'}; c6=@{X=53;S='6'}; b2=@{X=56;S='B'}; c7=@{X=59;S='7'}
    g=@{X=62;S='G'}
  }
  Extra = @()
}

# 7. TORRE. Estrecha y alta: el unico nivel vertical del mundo, con repisas
#    alternas y espiritus de hielo patrullando los huecos.
$levels += @{
  Id = 'ice_07'; Rows = 26
  Profile = @(@{W=34;H=24})
  Entities = @{
    p=@{X=3;S='P'}; c1=@{X=7;S='1'}; ck=@{X=17;S='C';Y=17}
    c2=@{X=6;S='2';Y=20}; c3=@{X=27;S='3';Y=20}; b1=@{X=8;S='B';Y=16}
    c4=@{X=26;S='4';Y=16}; u1=@{X=17;S='u';Y=14}; c5=@{X=7;S='5';Y=12}
    c6=@{X=27;S='6';Y=12}; u2=@{X=16;S='u';Y=9}; b2=@{X=9;S='B';Y=8}
    c7=@{X=25;S='7';Y=8}; g=@{X=17;S='G';Y=4}
  }
  Extra = @(
    @{X=3;Y=21;W=9;S='='}, @{X=22;Y=21;W=9;S='='}
    @{X=4;Y=17;W=8;S='='}, @{X=22;Y=17;W=8;S='='}
    @{X=3;Y=13;W=9;S='='}, @{X=23;Y=13;W=8;S='='}
    @{X=5;Y=9;W=8;S='='}, @{X=21;Y=9;W=9;S='='}
    @{X=12;Y=5;W=10;S='#'}
  )
}

# 8. PUENTES. Tramos largos y estrechos con ventisca lateral: el viento decide
#    cuando se puede cruzar.
$levels += @{
  Id = 'ice_08'; Rows = 15
  Profile = @(
    @{W=10;H=11}, @{W=3;Pit=$true}, @{W=9;H=11}, @{W=3;Pit=$true}, @{W=9;H=11},
    @{W=3;Pit=$true}, @{W=9;H=11}, @{W=3;Pit=$true}, @{W=15;H=11}
  )
  Entities = @{
    p=@{X=3;S='P'}; c1=@{X=7;S='1'}; b1=@{X=15;S='B'}; c2=@{X=18;S='2'}
    ck=@{X=27;S='C'}; c3=@{X=30;S='3'}; f1=@{X=33;S='f'}; c4=@{X=39;S='4'}
    c5=@{X=44;S='5'}; b2=@{X=51;S='B'}; c6=@{X=55;S='6'}; c7=@{X=59;S='7'}
    g=@{X=62;S='G'}
  }
  Extra = @(
    @{X=13;Y=7;W=5;S='='}, @{X=34;Y=7;W=5;S='='}
  )
}

# 9. TODO JUNTO. Grietas, hielo fragil, carambanos, saltadores y ventisca en el
#    mismo recorrido. Es el examen antes del Yeti.
$levels += @{
  Id = 'ice_09'; Rows = 16
  Profile = @(
    @{W=8;H=12}, @{W=3;Pit=$true}, @{W=7;H=11}, @{W=2;Pit=$true}, @{W=6;H=12},
    @{W=3;Pit=$true}, @{W=8;H=10}, @{W=2;Pit=$true}, @{W=7;H=11},
    @{W=3;Pit=$true}, @{W=15;H=10}
  )
  Entities = @{
    p=@{X=3;S='P'}; c1=@{X=6;S='1'}; y1=@{X=13;S='y'}; b1=@{X=16;S='B'}
    c2=@{X=21;S='2'}; q1=@{X=24;S='q';Y=6}; c3=@{X=30;S='3'}; ck=@{X=31;S='C'}
    c4=@{X=34;S='4'}; u1=@{X=38;S='u';Y=7}; f1=@{X=41;S='f'}; c5=@{X=44;S='5'}
    y2=@{X=53;S='y'}; c6=@{X=52;S='6'}; b2=@{X=56;S='B'}; c7=@{X=59;S='7'}
    g=@{X=62;S='G'}
  }
  Extra = @(
    @{X=8;Y=12;W=3;S='I'}, @{X=28;Y=10;W=3;S='I'}, @{X=45;Y=11;W=3;S='I'}
  )
}

# Se construyen TODOS antes de escribir ninguno: si algo falla, los .tres se quedan
# como estaban en lugar de a medias.
$built = @()
foreach ($level in $levels) {
  $heights = New-Profile $level.Profile
  $built += ,@{ Id = $level.Id
                Lines = (New-Map $heights $level.Rows $level.Entities $level.Extra $level.Id) }
}
if ($script:Problems.Count -gt 0) {
  "PROBLEMAS DE COLOCACION ($($script:Problems.Count)) - no se ha escrito nada:"
  $script:Problems | ForEach-Object { "  $_" }
  exit 1
}
foreach ($item in $built) { Set-LevelMap $item.Id $item.Lines }
"Mundo 2: nueve mapas reescritos por perfil de alturas"
