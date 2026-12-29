// Shared plant shader. Opaque pass with alpha scissor, so SSAO, soft shadows and
// subsurface scattering all work on it. Define FOLIAGE_FILTER before including.

uniform sampler2D albedo_tex : source_color, FOLIAGE_FILTER, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_depth = 1.0;
uniform float scissor = 0.35;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tint_amount = 0.0;
uniform float brightness = 1.0;
// Light that passes through a thin leaf or needle from behind.
uniform vec3 backlight : source_color = vec3(0.0);
// Screen-space subsurface scattering strength.
uniform float sss = 0.0;
uniform float up_normal = 0.0;
uniform float wind = 0.0;
uniform float fade_begin = 1000.0;
uniform float fade_end = 1010.0;

varying float v_dist;
varying float v_height;
varying vec3 v_world;

float dither_noise(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

void vertex() {
	// INSTANCE_CUSTOM.x = ground height under this plant.
	v_height = max(VERTEX.y - INSTANCE_CUSTOM.x, 0.0);
	if (wind > 0.0) {
		float gust = 0.55 + 0.45 * sin(TIME * 0.6 + VERTEX.x * 0.09 + VERTEX.z * 0.07);
		float sway = sin(TIME * 1.7 + VERTEX.x * 0.8 + VERTEX.z * 0.6) + 0.4 * sin(TIME * 3.9 + VERTEX.x * 2.1);
		float bend = wind * gust * sway * v_height * v_height;
		VERTEX.x += bend;
		VERTEX.z += bend * 0.55;
	}
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), up_normal));
	v_world = VERTEX;
	v_dist = distance(VERTEX, CAMERA_POSITION_WORLD);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	// Thin needles lose coverage in distant mipmaps; give it back.
	float mip = max(textureQueryLod(albedo_tex, UV).x, 0.0);
	ALPHA = clamp(tex.a * (1.0 + mip * 0.12), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = scissor;
	if (!IN_SHADOW_PASS) {
		float keep = 1.0 - smoothstep(fade_begin, fade_end, v_dist);
		if (keep < dither_noise(FRAGCOORD.xy)) {
			discard;
		}
	}
	float lum = min(dot(tex.rgb, vec3(0.299, 0.587, 0.114)), 0.5);
	vec3 col = tex.rgb;
	if (tint_amount > 0.0) {
		float patches = 0.5 + 0.5 * sin(v_world.x * 0.21 + sin(v_world.z * 0.17) * 2.0) * sin(v_world.z * 0.19);
		vec3 grown = tint * (0.45 + lum * 1.6) * mix(vec3(0.82, 0.92, 0.9), vec3(1.18, 1.06, 0.72), patches);
		grown *= mix(0.45, 1.15, clamp(v_height * 1.7, 0.0, 1.0));
		col = mix(col, grown, tint_amount);
	}
	ALBEDO = col * brightness;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	BACKLIGHT = backlight;
	SSS_STRENGTH = sss;
}
