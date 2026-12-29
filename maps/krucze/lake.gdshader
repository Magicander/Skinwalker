shader_type spatial;
render_mode depth_draw_never, cull_back, specular_schlick_ggx;

// Both data textures are baked once. The quad has one texel per atlas metre.
uniform sampler2D shore : filter_linear, repeat_disable;
uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shallows : source_color = vec3(0.31, 0.48, 0.445);
uniform vec3 deep : source_color = vec3(0.068, 0.204, 0.239);
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 field = texture(shore, UV).rg;
	float bank = (field.g - 0.5) * 16.0;
	if (bank < 0.0) {
		discard;
	}
	float depth = field.r * 8.0;
	vec2 wind = vec2(0.028, -0.015) * TIME;
	vec2 swell = texture(ripples, world_xz * vec2(0.049, 0.094) + wind * 0.59).rg;
	vec2 chop = texture(ripples, world_xz.yx * vec2(0.19, 0.124) + wind.yx).gr;
	// Broader wind streaks survive the mip levels seen in flight.
	vec2 gust = texture(ripples, world_xz * vec2(0.0031, 0.0068) + wind * 0.06).rg - 0.5;
	vec2 normal_xy = (swell + chop * 0.52 - 0.76) * 0.55 + gust * 0.12;
	NORMAL_MAP = vec3(0.5 + normal_xy, 1.0);
	NORMAL_MAP_DEPTH = mix(0.35, 0.9, smoothstep(0.0, 3.0, bank));
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(shallows, deep, 1.0 - exp(-depth * 0.54));
	ALBEDO *= 1.0 + 0.38 * gust.y;
	ROUGHNESS = 0.23 + 0.075 * swell.x + 0.15 * gust.x;
	SPECULAR = 0.36;
	ALPHA = smoothstep(0.0, 0.86, bank) * mix(0.24, 0.995, max(grazing, 1.0 - exp(-depth * 1.25)));
}
