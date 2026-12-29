shader_type fog;

// Mist that lies on the terrain, pools in hollows and over the pond, and drifts.
// Sun and moon light it, which gives the light shafts between trees.

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 map_origin = vec2(-128.0);
uniform float map_size = 256.0;
uniform vec3 pond = vec3(0.0);
uniform float pond_radius = 10.0;
uniform float ground_density = 0.06;
uniform float haze_density = 0.004;
uniform float falloff = 0.75;
uniform vec3 mist_color : source_color = vec3(0.85, 0.88, 0.9);

void fog() {
	vec3 p = WORLD_POSITION;
	float ground = textureLod(height_map, (p.xz - map_origin) / map_size, 0.0).r;
	float h = p.y - max(ground, pond.y * step(distance(p.xz, pond.xz), pond_radius));
	float a = textureLod(noise_tex, p.xz * 0.012 + vec2(TIME * 0.0035, TIME * 0.0012), 0.0).r;
	float b = textureLod(noise_tex, p.xz * 0.041 - vec2(TIME * 0.006, -TIME * 0.003) + p.y * 0.03, 0.0).r;
	float wisps = smoothstep(0.28, 0.78, a * 0.65 + b * 0.35);
	float over_pond = 1.0 - smoothstep(pond_radius * 0.6, pond_radius * 1.8, distance(p.xz, pond.xz));
	float low = exp(-max(h, 0.0) * falloff) * mix(0.25, 1.6, wisps) * (1.0 + over_pond * 1.2);
	DENSITY = (ground_density * low + haze_density * exp(-max(h, 0.0) * 0.09)) * step(-0.8, h);
	ALBEDO = mist_color;
}
