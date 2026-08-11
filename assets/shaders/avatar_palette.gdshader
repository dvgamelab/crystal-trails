shader_type canvas_item;
render_mode unshaded;

uniform vec4 hair_dark : source_color = vec4(0.267, 0.157, 0.094, 1.0);
uniform vec4 hair_mid : source_color = vec4(0.416, 0.259, 0.149, 1.0);
uniform vec4 hair_light : source_color = vec4(0.580, 0.376, 0.220, 1.0);
uniform vec4 skin_light : source_color = vec4(0.949, 0.808, 0.651, 1.0);
uniform vec4 skin_mid : source_color = vec4(0.776, 0.612, 0.471, 1.0);
uniform vec4 skin_blush : source_color = vec4(0.925, 0.588, 0.588, 1.0);
uniform vec4 tunic_light : source_color = vec4(0.455, 0.941, 0.910, 1.0);
uniform vec4 tunic_mid : source_color = vec4(0.251, 0.800, 0.776, 1.0);
uniform vec4 tunic_dark : source_color = vec4(0.118, 0.565, 0.580, 1.0);

bool near_color(vec3 value, vec3 source) {
	return distance(value, source) < 0.018;
}

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	vec3 color = pixel.rgb;

	if (near_color(color, vec3(0.267, 0.157, 0.094))) {
		color = hair_dark.rgb;
	} else if (near_color(color, vec3(0.416, 0.259, 0.149))) {
		color = hair_mid.rgb;
	} else if (near_color(color, vec3(0.580, 0.376, 0.220))) {
		color = hair_light.rgb;
	} else if (near_color(color, vec3(0.949, 0.808, 0.651))) {
		color = skin_light.rgb;
	} else if (near_color(color, vec3(0.776, 0.612, 0.471))) {
		color = skin_mid.rgb;
	} else if (near_color(color, vec3(0.925, 0.588, 0.588))) {
		color = skin_blush.rgb;
	} else if (near_color(color, vec3(0.455, 0.941, 0.910))) {
		color = tunic_light.rgb;
	} else if (near_color(color, vec3(0.251, 0.800, 0.776))) {
		color = tunic_mid.rgb;
	} else if (near_color(color, vec3(0.118, 0.565, 0.580))) {
		color = tunic_dark.rgb;
	}

	COLOR = vec4(color, pixel.a) * COLOR;
}
