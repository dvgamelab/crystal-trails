extends Node
## Bus de senales globales.
##
## Regla de arquitectura: ningun nodo busca a otro con get_node("/root/...").
## Todo lo que cruza sistemas (jugador -> HUD, sendero -> audio, muerte ->
## flujo de juego) viaja por aqui. Anadir un mundo o un enemigo nuevo no debe
## obligar a reconectar nada.
##
## Solo se declaran senales que ya tienen emisor. Las de recogidas y marea
## llegan en H4.

# --- Jugador ---
signal player_jumped(from_coyote: bool)
signal player_landed(fall_speed: float)
signal player_died(cause: StringName)
## Un enemigo derrotado cayéndole encima. Va aparte de la muerte por sendero porque el
## ticket pide que las dos formas se distingan de vista y de oído.
signal enemy_stomped(position: Vector2)
signal player_respawned(position: Vector2)

# --- Senderos y cadenas (H2) ---
signal trail_created(origin: Vector2, direction: int, segment_count: int)
signal trail_collapsed(position: Vector2, segment_count: int)
signal chain_advanced(links: int, multiplier: int, position: Vector2)
signal chain_ended(links: int, multiplier: int)

# --- Recogidas, progreso y peligros (H4/H5) ---
signal fragment_collected(amount: int, position: Vector2)
## `color_index` va de 0 a 6 en orden cromatico: es la base del secreto de §6.10.
signal crystal_collected(color_index: int, position: Vector2)
signal key_collected(position: Vector2)
signal key_state_changed(has_key: bool)
signal checkpoint_reached(position: Vector2)
signal level_completed(level_id: StringName, score: int, time: float,
		fragments: int, best_chain: int)
## Progreso de la marea ascendente, 0..1, y distancia en px hasta el jugador.
## Lo consume el indicador del HUD (§6.6: siempre visible, incluso fuera de camara).
signal tide_progress(progress: float, distance_to_player: float)

# --- Potenciadores y secretos (H6) ---
## `kind` es un PowerupSystem.Kind. Se pasa como int porque el autoload no puede
## exponer su enum como tipo de anotacion.
signal powerup_started(kind: int, duration: float)
signal powerup_time_changed(kind: int, remaining: float, duration: float)
signal powerup_ended(kind: int)
## Los 7 cristales recogidos en orden cromatico (§6.10).
## Un cristal-interruptor golpeado por el sendero. Lo escuchan las puertas del nivel.
##
## Va por el bus y no con una referencia directa del interruptor a su puerta porque el
## mapa es ASCII: no hay forma limpia de escribir «este interruptor abre AQUELLA puerta»
## en una rejilla de caracteres. Todos los interruptores de un nivel abren todas sus
## puertas, que con uno de cada —lo que pide el diseño— es exactamente lo mismo y no
## obliga a inventar una sintaxis de identificadores.
signal switch_activated(position: Vector2)

signal secret_unlocked(level_id: StringName)
## Progreso del secreto: cuantos cristales seguidos van en orden.
signal secret_progress(matched: int, total: int)

# --- Jefe (H6) ---
signal boss_health_changed(current: int, maximum: int)
signal boss_phase_changed(phase: int)
signal boss_defeated

# --- Ajustes / sistema ---
signal settings_changed(section: StringName)

# --- Depuracion (solo builds de desarrollo) ---
signal debug_message(text: String)
