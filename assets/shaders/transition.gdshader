shader_type canvas_item;
// Cortinilla de transición con tres estilos (Fase 20).
//
// POR QUÉ UN SHADER Y NO NODOS. Un barrido pixelado hecho con nodos serían cientos de
// ColorRect encendiéndose por orden: mucho trabajo de CPU para algo que la GPU resuelve
// por píxel sin coste apreciable. Y además con nodos no se puede hacer que los bloques
// caigan siempre en la rejilla de píxeles del viewport, que es lo que hace que se vea
// retro en lugar de borroso.
//
// Los tres estilos comparten shader porque comparten TODO menos la condición de tapado.
// Tener tres shaders casi iguales es garantizar que se desincronicen.

// 0 = fundido liso, 1 = disolución tramada, 2 = iris
uniform int style : hint_range(0, 2) = 0;
// 0 = destapado, 1 = tapado del todo
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fill_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Lado del bloque de la disolución, en píxeles de viewport. 4 px a 320x180 se lee como
// pixel art; 1 px sería ruido de televisión.
uniform float cell = 4.0;
// Proporción del viewport, para que el iris salga redondo y no ovalado.
uniform float aspect = 1.7777778;

// Matriz de Bayer 4x4 normalizada. Es el patrón de tramado ordenado de toda la vida: los
// bloques no se encienden al azar sino en un orden que reparte los huecos, y por eso la
// disolución se ve pareja en lugar de a manchas.
const float BAYER[16] = float[16](
	 0.0625, 0.5625, 0.1875, 0.6875,
	 0.8125, 0.3125, 0.9375, 0.4375,
	 0.2500, 0.7500, 0.1250, 0.6250,
	 1.0000, 0.5000, 0.8750, 0.3750
);

void fragment() {
	float alpha = 0.0;

	if (style == 0) {
		alpha = progress;
	} else if (style == 1) {
		// El umbral depende de la posición en PÍXELES, no en UV: así el bloque mide lo
		// mismo esté donde esté y no se deforma al cambiar la resolución de ventana.
		vec2 block = floor(FRAGCOORD.xy / cell);
		int index = int(mod(block.x, 4.0)) + int(mod(block.y, 4.0)) * 4;
		// `progress` va de 0 a 1 y el umbral también, así que cada bloque se enciende
		// cuando el avance pasa por encima del suyo.
		alpha = progress > BAYER[index] ? 1.0 : 0.0;
	} else {
		// Iris: un círculo que se cierra desde el borde hacia el centro.
		vec2 centred = (UV - vec2(0.5)) * vec2(aspect, 1.0);
		float distance = length(centred);
		// El radio máximo es la diagonal, para que a progress = 0 no quede nada tapado
		// ni en las esquinas.
		float max_radius = length(vec2(0.5 * aspect, 0.5));
		float radius = mix(max_radius, 0.0, progress);
		alpha = distance > radius ? 1.0 : 0.0;
	}

	COLOR = vec4(fill_color.rgb, fill_color.a * alpha);
}
