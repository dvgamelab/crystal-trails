# Atlas y TileSet del Mundo 3.
#
# POR QUE EXISTE. Los diez niveles volcanicos declaraban `ice_tileset.tres`. Con las
# capas horneadas encima el TileMap se dibuja con alfa 0, asi que en una partida
# normal no se ve -y por eso paso la revision-, pero seguia siendo la red de
# seguridad: si un PNG horneado falta, esta obsoleto o no mide lo que debe,
# `_configure_authored_art` se rinde a proposito y deja el TileMap visible. El plan de
# emergencia del mundo de fuego era el mundo de hielo.
#
# COMO SE HACE. No se redibuja el atlas: se RECOLOREA el del hielo. Es deliberado y no
# es pereza. Las coordenadas del atlas son un contrato -`_pick_terrain`, `_pick_stone`
# y `_pick_wood` de `level.gd` indexan celdas concretas, y el .tres lleva un poligono
# de colision por celda-, asi que redibujarlo desde cero significaria reproducir la
# misma rejilla exacta a mano para ganar cero. Recolorear conserva silueta, rejilla y
# colisiones, y cambia lo unico que estaba mal: el color.
#
# El mapeo va por LUMINANCIA contra la rampa de basalto, con una excepcion: los
# pixeles muy saturados de azul -los brillos de cristal de hielo- pasan a la rampa de
# lava en vez de a la de roca. Sin esa excepcion los destellos helados se convertian
# en manchas grises y las piezas perdian el punto de luz que las hace legibles.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File tools\gen_world3_tileset.ps1

. "$PSScriptRoot\pixelart.ps1"

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$sourceAtlas = Join-Path $root 'assets\environments\ice_world\tiles\ice_world_atlas.png'
$outputDirectory = Join-Path $root 'assets\environments\volcano\tiles'
$outputAtlas = Join-Path $outputDirectory 'volcano_atlas.png'
$sourceTileset = Join-Path $root 'assets\tilesets\ice_tileset.tres'
$outputTileset = Join-Path $root 'assets\tilesets\volcano_tileset.tres'

if (-not (Test-Path -LiteralPath $sourceAtlas)) {
  throw "Falta el atlas de origen: $sourceAtlas"
}

# Las mismas rampas que el resto del bioma.
$rock = @(
  (New-Color 9 7 9), (New-Color 19 15 17), (New-Color 31 24 26),
  (New-Color 44 34 35), (New-Color 58 45 45), (New-Color 74 58 56),
  (New-Color 92 73 68), (New-Color 112 90 82), (New-Color 134 110 98)
)
$lava = @(
  (New-Color 96 20 10), (New-Color 176 46 12), (New-Color 240 110 18),
  (New-Color 254 182 60), (New-Color 255 244 198)
)

Add-Type -AssemblyName System.Drawing
$source = [System.Drawing.Bitmap]::FromFile($sourceAtlas)
try {
  $width = $source.Width
  $height = $source.Height
  $target = New-Canvas $width $height
  try {
    $transparent = 0
    $recolored = 0
    $hot = 0
    for ($y = 0; $y -lt $height; $y++) {
      for ($x = 0; $x -lt $width; $x++) {
        $px = $source.GetPixel($x, $y)
        if ($px.A -lt 8) { $transparent++; continue }

        $luma = (0.2126 * $px.R + 0.7152 * $px.G + 0.0722 * $px.B) / 255.0

        # "Azul de hielo": el canal azul manda con claridad sobre el rojo y el pixel
        # es claro. Es el destello del cristal, no la roca.
        $blueBias = ($px.B - $px.R) / 255.0
        if ($blueBias -gt 0.22 -and $luma -gt 0.45) {
          $index = [int][Math]::Floor($luma * ($lava.Count - 1) + 0.5)
          $index = [Math]::Max(0, [Math]::Min($lava.Count - 1, $index))
          Set-Px $target $x $y $lava[$index]
          $hot++
          continue
        }

        # Curva ligeramente hacia abajo: el basalto es mas oscuro que el hielo a
        # igualdad de forma, y sin esto el atlas salia lavado.
        $curved = [Math]::Pow($luma, 1.28)
        $scaled = $curved * ($rock.Count - 1)
        $index = [int][Math]::Floor($scaled)
        if (Test-Dither $x $y ($scaled - $index)) { $index += 1 }
        $index = [Math]::Max(0, [Math]::Min($rock.Count - 1, $index))
        Set-Px $target $x $y $rock[$index]
        $recolored++
      }
    }

    if (-not (Test-Path $outputDirectory)) {
      New-Item -ItemType Directory -Force -Path $outputDirectory | Out-Null
    }
    Save-Art $target $outputAtlas | Out-Null
    "volcano_atlas: {0}x{1}; roca={2} brasa={3} transparente={4}" -f `
      $width, $height, $recolored, $hot, $transparent

    if ($hot -eq 0) {
      throw "ni un pixel paso a la rampa de lava: el umbral de azul no casa con el atlas"
    }
  } finally { $target.Dispose() }
} finally { $source.Dispose() }

# El .tres se copia cambiando UNICAMENTE la textura y el uid. Todo lo demas -tamano de
# region, poligonos de colision, capas fisicas- es el contrato que comparte con el
# hielo y que `level.gd` da por bueno.
$tilesetText = Get-Content -Raw -LiteralPath $sourceTileset
$replaced = $tilesetText -replace `
  'res://assets/environments/ice_world/tiles/ice_world_atlas\.png', `
  'res://assets/environments/volcano/tiles/volcano_atlas.png'
if ($replaced -eq $tilesetText) {
  throw "no se encontro la ruta del atlas dentro de $sourceTileset"
}
# El uid del recurso tiene que ser distinto o Godot carga uno de los dos y descarta el
# otro sin decir nada.
$replaced = [regex]::Replace($replaced, 'uid="uid://[^"]*"', 'uid="uid://cv3ktilesetlava"', 1)
# SIN BOM. `Set-Content -Encoding UTF8` en PowerShell 5.1 escribe la marca de orden de
# bytes, y el analizador de .tres de Godot no la tolera: falla con "Expected '['" en la
# linea 1, que no dice absolutamente nada sobre la causa real.
[System.IO.File]::WriteAllText($outputTileset, $replaced,
  (New-Object System.Text.UTF8Encoding($false)))
"volcano_tileset.tres escrito desde ice_tileset.tres"
