shader_type sky;

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform vec3 top_color : source_color = vec3(0.22, 0.42, 0.72);
uniform vec3 horizon_color : source_color = vec3(0.78, 0.82, 0.84);
uniform vec3 sun_color : source_color = vec3(1.0, 0.9, 0.74);
uniform float sun_power = 1.0;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.4;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float star_turn = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 turn(vec3 d, float a) {
	// The star dome turns around a tilted pole.
	vec3 k = normalize(vec3(0.0, 0.75, -0.66));
	return d * cos(a) + cross(k, d) * sin(a) + k * dot(k, d) * (1.0 - cos(a));
}

vec3 star_layer(vec3 d, float scale, float rarity, float size) {
	vec3 cell = floor(d * scale);
	float h = hash13(cell);
	if (h < rarity) {
		return vec3(0.0);
	}
	vec3 jitter = vec3(hash13(cell + 7.1), hash13(cell + 13.7), hash13(cell + 21.3)) * 0.5 + 0.25;
	vec3 star = normalize((cell + jitter) / scale);
	float glow = smoothstep(size, 0.0, distance(d, star));
	float power = (h - rarity) / (1.0 - rarity);
	float twinkle = 0.75 + 0.25 * sin(TIME * (1.5 + power * 3.0) + h * 900.0);
	vec3 hue = mix(vec3(0.7, 0.82, 1.0), vec3(1.0, 0.86, 0.7), hash13(cell + 3.3));
	return hue * glow * twinkle * mix(0.18, 1.7, power * power * power);
}

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 col = mix(horizon_color, top_color, pow(up, 0.55));
	float to_sun = max(dot(d, sun_dir), 0.0);

	// Light scattered around the sun, strongest near the horizon.
	float low = pow(1.0 - up, 3.0);
	col += sun_color * sun_power * (pow(to_sun, 6.0) * 0.16 * (0.4 + low) + pow(to_sun, 48.0) * 0.28);

	if (!AT_CUBEMAP_PASS) {
		vec3 space = vec3(0.0);
		if (night > 0.0 && d.y > -0.05) {
			vec3 s = turn(d, star_turn);
			space += star_layer(s, 80.0, 0.976, 0.0026) * 2.4;
			space += star_layer(s, 170.0, 0.955, 0.0018) * 1.1;
			// Faint Milky Way.
			float band = exp(-pow(dot(s, normalize(vec3(0.55, 0.35, 0.75))) * 3.6, 2.0));
			float dust = texture(noise_tex, s.xz * 0.9 + s.y * 0.4).r;
			space += vec3(0.055, 0.065, 0.1) * band * smoothstep(0.25, 0.8, dust);
			space *= night * smoothstep(-0.02, 0.18, d.y);
		}

		vec3 disc = sun_color * smoothstep(0.99985, 0.99993, dot(d, sun_dir)) * 14.0 * sun_power;
		float moon_edge = smoothstep(0.99968, 0.99978, dot(d, moon_dir));
		if (moon_edge > 0.0) {
			vec3 mx = normalize(cross(vec3(0.0, 1.0, 0.0), moon_dir));
			vec3 my = cross(moon_dir, mx);
			vec2 muv = vec2(dot(d, mx), dot(d, my)) * 22.0;
			float seas = texture(noise_tex, muv * 0.35 + 0.31).r;
			disc += vec3(0.85, 0.9, 1.0) * mix(0.55, 1.35, smoothstep(0.3, 0.7, seas)) * moon_edge * night;
			space *= 1.0 - moon_edge;
		}
		col += vec3(0.32, 0.4, 0.55) * night * (pow(max(dot(d, moon_dir), 0.0), 220.0) * 0.12 + pow(max(dot(d, moon_dir), 0.0), 18.0) * 0.02);

		// Two drifting cloud layers, lit from the side of the sun.
		float cloud = 0.0;
		if (d.y > 0.015) {
			vec2 uv = d.xz / (d.y + 0.16);
			vec2 drift = vec2(TIME * 0.0016, TIME * 0.0007);
			float n = texture(noise_tex, uv * 0.075 + drift).r * 0.6;
			n += texture(noise_tex, uv * 0.19 - drift * 1.6).r * 0.28;
			n += texture(noise_tex, uv * 0.52 + drift * 2.4).r * 0.12;
			float edge = mix(0.72, 0.24, cloud_cover);
			cloud = smoothstep(edge, edge + 0.26, n) * smoothstep(0.015, 0.16, d.y);
			float toward = texture(noise_tex, (uv + sun_dir.xz * 0.35) * 0.075 + drift).r;
			float shade = clamp(0.5 + (n - toward) * 1.6, 0.0, 1.0);
			vec3 lit = mix(horizon_color, vec3(1.0), 0.25) * 0.72 + sun_color * sun_power * (0.22 + 0.5 * pow(to_sun, 5.0));
			vec3 dark = mix(top_color, horizon_color, 0.55) * 0.62;
			vec3 cloud_col = mix(dark, lit, shade);
			cloud_col = mix(cloud_col, horizon_color * 1.1, night);
			col = mix(col, cloud_col, cloud * 0.92);
		}
		col += (space + disc) * (1.0 - cloud * 0.94);
	}

	// Below the horizon.
	col = mix(col, horizon_color * 0.45, smoothstep(0.0, -0.12, d.y));
	COLOR = col;
}
