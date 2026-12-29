shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, skip_vertex_transform;

// A whole tree on one quad. Used for distant trees, for the pond reflection and,
// turned towards the light, as a very cheap tree-shaped shadow caster.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float scissor = 0.3;
uniform bool shadow_caster = false;
uniform vec3 light_dir = vec3(0.0, 1.0, 0.0);
uniform float fade_begin = 0.0;
uniform float fade_end = 0.001;
uniform vec3 backlight : source_color = vec3(0.12, 0.16, 0.06);

varying float v_keep;

float dither_noise(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 facing = shadow_caster ? light_dir : CAMERA_POSITION_WORLD - base;
	facing.y = 0.0;
	facing = normalize(facing + vec3(0.0001, 0.0, 0.0));
	vec3 right = cross(vec3(0.0, 1.0, 0.0), facing);
	v_keep = shadow_caster ? 1.0 : smoothstep(fade_begin, fade_end, distance(base, CAMERA_POSITION_WORLD));
	if (v_keep <= 0.0) {
		size = 0.0;
	}
	vec3 world = base + right * VERTEX.x * size + vec3(0.0, VERTEX.y * size, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	// Rounded normal so the crown is shaded like a volume, not like a board.
	vec3 n = normalize(facing * 0.7 + right * (UV.x - 0.5) * 1.6 + vec3(0.0, 0.55, 0.0));
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	float mip = max(textureQueryLod(albedo_tex, UV).x, 0.0);
	ALPHA = clamp(tex.a * (1.0 + mip * 0.35), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = scissor;
	if (!shadow_caster && 1.0 - v_keep >= dither_noise(FRAGCOORD.xy)) {
		discard;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = tex.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	BACKLIGHT = backlight;
}
