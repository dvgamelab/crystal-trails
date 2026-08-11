# Genera los recursos de bosque y hielo para las 112 piezas del atlas a 32 px.
#
# Se genera en vez de editarse a mano por una razon practica: son 112 tiles con su
# poligono de colision cada uno, y a mano es cuestion de tiempo que uno se quede sin
# colision o con la de otro. Eso no da error: simplemente el jugador atraviesa un
# trozo de suelo, y hay que encontrarlo jugando.
#
# Uso:  powershell -ExecutionPolicy Bypass -File tools\gen_tileset_resource.ps1

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$TILE = 32
$H = $TILE / 2          # media celda: los poligonos van centrados en el tile

# --- Que colisiona y como ---
#
# SOLIDO      cuadrado completo
# UNIDIRECCIONAL  franja fina arriba, atravesable desde abajo (§6.2)
# NADA        decoracion, muro de fondo y remates colgantes
#
# Las cuatro filas nuevas: 6 y 7 son suelo de verdad y colisionan; 8 (muro de fondo) y
# 9 (remates) NO pueden colisionar bajo ningun concepto — si lo hiciesen, el jugador
# se quedaria enganchado en una enredadera decorativa, que es de los bugs mas
# desconcertantes que existen porque lo que le bloquea no parece solido.
$oneWay = @('2:0', '4:3', '5:3', '6:3', '0:3', '1:3', '2:3', '3:3')
$noCollision = @()
foreach ($c in 0..7) {
  $noCollision += "$($c):5"   # decoracion
  $noCollision += "$($c):8"   # muro de fondo
  $noCollision += "$($c):9"   # remates colgantes
  $noCollision += "$($c):11"  # transiciones superpuestas
}
$noCollision += '7:4'         # sombra de contacto
$oneWay += @('3:10', '4:10', '5:10', '6:10')
$oneWay += @('0:13', '1:13', '2:13', '3:13', '4:13', '5:13', '6:13', '7:13')

$lines = @()
$lines += '[gd_resource type="TileSet" load_steps=3 format=3]'
$lines += ''
$lines += '[ext_resource type="Texture2D" path="res://assets/tilesets/forest_tiles.png" id="1_tiles"]'
$lines += ''
$lines += '[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_forest"]'
$lines += 'texture = ExtResource("1_tiles")'
$lines += "texture_region_size = Vector2i($TILE, $TILE)"

$solid = 0; $thin = 0; $none = 0
foreach ($row in 0..13) {
  foreach ($col in 0..7) {
    $id = "$($col):$($row)"
    $lines += "$id/0 = 0"
    if ($noCollision -contains $id) { $none++; continue }
    if ($oneWay -contains $id) {
      # Franja de 5 px en el borde superior: gruesa para que el apoyo sea estable,
      # fina para que al subir desde abajo no se atrape al jugador.
      $top = -$H
      $bottom = -$H + 5
      $lines += "$id/0/physics_layer_0/polygon_0/points = PackedVector2Array($(-$H), $top, $H, $top, $H, $bottom, $(-$H), $bottom)"
      $lines += "$id/0/physics_layer_0/polygon_0/one_way = true"
      $thin++
    } else {
      $lines += "$id/0/physics_layer_0/polygon_0/points = PackedVector2Array($(-$H), $(-$H), $H, $(-$H), $H, $H, $(-$H), $H)"
      $solid++
    }
  }
}

$lines += ''
$lines += '[resource]'
$lines += "tile_size = Vector2i($TILE, $TILE)"
$lines += 'physics_layer_0/collision_layer = 1'
$lines += 'sources/0 = SubResource("TileSetAtlasSource_forest")'

$target = Join-Path $root 'assets\tilesets\forest_tileset.tres'
[System.IO.File]::WriteAllText($target, ($lines -join "`n") + "`n", (New-Object System.Text.UTF8Encoding $false))
"forest_tileset.tres: {0} tiles ({1} solidos, {2} unidireccionales, {3} sin colision)" -f ($solid + $thin + $none), $solid, $thin, $none

$iceText = (($lines -join "`n") + "`n") `
  -replace 'res://assets/tilesets/forest_tiles.png', 'res://assets/tilesets/ice_tiles.png' `
  -replace 'TileSetAtlasSource_forest', 'TileSetAtlasSource_ice'
$iceTarget = Join-Path $root 'assets\tilesets\ice_tileset.tres'
[System.IO.File]::WriteAllText($iceTarget, $iceText, (New-Object System.Text.UTF8Encoding $false))
"ice_tileset.tres: {0} tiles ({1} solidos, {2} unidireccionales, {3} sin colision)" -f ($solid + $thin + $none), $solid, $thin, $none
