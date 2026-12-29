shader_type spatial;
render_mode cull_back, specular_schlick_ggx, depth_draw_opaque;

// Still forest water. reflection_tex is a real second render from a camera
// mirrored below the surface (planar reflection), see pond.gd.

uniform sampler2D reflection_tex : filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float has_reflection = 0.0;
uniform vec3 fallback_color : source_color = vec3(0.4, 0.45, 0.48);
uniform vec3 deep_color : source_color = vec3(0.018, 0.03, 0.026);
uniform float ripple = 0.03;
uniform float clarity = 2.2;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float waves(vec2 p) {
	return textureLod(noise_tex, p * 0.05 + TIME * vec2(0.004, 0.0025), 2.0).r
		+ 0.5 * textureLod(noise_tex, p * 0.13 - TIME * vec2(0.006, -0.004), 2.0).r;
}

void fragment() {
	float e = 0.12;
	float c = waves(v_world.xz);
	vec2 slope = vec2(waves(v_world.xz + vec2(e, 0.0)) - c, waves(v_world.xz + vec2(0.0, e)) - c) / e;
	vec3 n = normalize(vec3(-slope.x * 0.09, 1.0, -slope.y * 0.09));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float raw = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float thickness = max(VERTEX.z - behind.z / behind.w, 0.0);
	float body = 1.0 - exp(-thickness * clarity);

	// The mirrored camera is upright, so its picture is flipped vertically.
	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + slope * ripple * vec2(1.0, 0.6);
	vec3 mirror = mix(fallback_color, textureLod(reflection_tex, clamp(uv, 0.001, 0.999), 0.0).rgb, has_reflection);
	float fresnel = 0.03 + 0.97 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);

	ALBEDO = deep_color * (1.0 - fresnel);
	EMISSION = mirror * fresnel * 0.92;
	ROUGHNESS = 0.12;
	SPECULAR = 0.35;
	ALPHA = clamp(max(body, fresnel) * smoothstep(0.0, 0.12, thickness), 0.0, 1.0);
}
