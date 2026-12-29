shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float scissor = 0.12;
uniform float wind = 0.035;
uniform float fade_begin = 26.0;
uniform float fade_end = 40.0;
uniform float sss = 0.4;

varying float v_dist;
varying float v_height;

float dither_noise(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

void vertex() {
	v_height = max(VERTEX.y, 0.0);
	if (wind > 0.0) {
		float gust = 0.55 + 0.45 * sin(TIME * 0.65 + VERTEX.x * 0.11 + VERTEX.z * 0.09);
		float sway = sin(TIME * 2.0 + VERTEX.x * 1.6 + VERTEX.z * 1.1);
		float bend = wind * gust * sway * v_height;
		VERTEX.x += bend;
		VERTEX.z += bend * 0.45;
	}
	v_dist = distance(VERTEX, CAMERA_POSITION_WORLD);
}

void fragment() {
	ALPHA = COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = scissor;
	if (!IN_SHADOW_PASS) {
		float keep = 1.0 - smoothstep(fade_begin, fade_end, v_dist);
		if (keep < dither_noise(FRAGCOORD.xy)) {
			discard;
		}
	}
	ALBEDO = COLOR.rgb * 1.25;
	ROUGHNESS = 0.95;
	SPECULAR = 0.0;
	BACKLIGHT = COLOR.rgb * 0.28;
	SSS_STRENGTH = sss;
}
