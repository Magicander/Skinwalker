// World-space coverage lives in the same opaque pass as the ground. World X,Z
// increase east/south. One cell of the sector index covers 16 m in both axes.
group_uniforms krucze;
uniform sampler2D road_index : filter_nearest, repeat_disable;
uniform sampler2D road_atlas : filter_linear, repeat_disable;
uniform sampler2D road_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 road_ranges = vec3(25.0, 55.0, 122.0);
group_uniforms;

void krucze_surface(vec3 point, vec3 eye, vec2 dx, vec2 dy,
		inout vec3 albedo, inout vec3 normal_uv, inout float n_strength,
		inout float rough, inout float spec, inout float ao) {
	float dist = length(point-eye);
	if (dist >= road_ranges.z) { return; }
	vec2 q = point.xz + 512.0;
	ivec2 cell = ivec2(floor(q / 16.0));
	if (any(lessThan(cell,ivec2(0))) || any(greaterThan(cell,ivec2(63)))) { return; }
	vec4 tile = round(texelFetch(road_index,cell,0) * 255.0);
	if (max(tile.x,tile.z) < 0.5) { return; }
	vec2 inv = 1.0 / vec2(textureSize(road_atlas,0));
	vec2 sub = mod(q,16.0)*4.0 + 2.5;
	vec2 uv = ((tile.xy-1.0)*68.0+sub)*inv;
	vec4 track = tile.x>0.5 ? textureLod(road_atlas,uv,0.0) : vec4(0.0);
	vec4 trail = tile.z>0.5 ? textureLod(road_atlas,((tile.zw-1.0)*68.0+sub)*inv,0.0) : vec4(0.0);
	float half_width = track.g*3.0;
	float side = (track.r-0.5)*8.0;
	float edge = half_width > 1.50 ? half_width-abs(side) : -4.0;
	float foot = (trail.r-0.5)*4.0;
	if (max(edge,foot) < -0.78) { return; }

	float detail = 1.0 - smoothstep(road_ranges.x,road_ranges.y,dist);
	float fade = 1.0 - smoothstep(road_ranges.y,road_ranges.z,dist);
	float farm = 1.0 - smoothstep(1.93,1.98,half_width);
	float rock = trail.g;
	float fen = trail.b;
	float patchy = textureGrad(road_noise,point.xz*0.021,dx*0.021,dy*0.021).r-0.5;
	float grit = textureGrad(road_noise,point.xz*0.175,dx*0.175,dy*0.175).r-0.5;
	float grit2 = textureGrad(road_noise,point.zx*0.57,dx.yx*0.57,dy.yx*0.57).r-0.5;
	float slow = textureGrad(road_noise,point.zx*0.0065,dx.yx*0.0065,dy.yx*0.0065).r-0.5;
	float torn = grit*0.64 + grit2*0.32 + patchy*0.36;
	float lane = smoothstep(-0.49,0.56,edge + torn);
	float tread = smoothstep(-0.31,0.37,foot + torn*0.82);
	float cover = max(lane,tread);
	float driving = lane / max(0.001,lane+tread*(1.0-lane));
	float bend = track.b;
	float mud = smoothstep(0.18,0.9,track.a + patchy*0.55 + grit*0.29);
	float slot = side - (0.54*slow + 0.18*patchy + 0.057*grit + 0.014*grit2);
	float half_rut = clamp(0.152 + 0.058*grit + 0.025*mud + 0.07*patchy + 0.058*(1.0-bend),0.122,0.205);
	float across = abs(slot) - (0.775 + 0.06*patchy+0.036*slow);
	float rut = 1.0 - smoothstep(half_rut*0.44,half_rut+0.078+0.045*grit,abs(across));
	float lip = 1.0 - smoothstep(0.0,0.102,abs(abs(across)-half_rut-0.042));
	float traffic = 0.48 + 0.52*smoothstep(-0.25,0.2,0.51*slow+grit+0.58*patchy+mud*0.17);
	float wheel = rut * bend * driving * traffic;
	float grass = (1.0-smoothstep(0.105,0.50,abs(slot)+torn*0.53)) *
		smoothstep(-0.30,0.29,patchy+grit*0.62+farm*0.24-0.028-0.4*slow) * bend*driving;
	float flank = (1.0-smoothstep(1.06,1.91,abs(slot))) * driving;
	float ditch = fen * (1.0-driving) * (1.0-smoothstep(0.01,0.4,foot+torn*0.36));
	float beaten = smoothstep(0.10,0.52,foot+grit*0.14);
	float path_use = clamp(trail.a*(1.0-rock*0.36)+0.085*beaten,0.0,1.0);
	float coverage = mix(tread*path_use,lane,driving);
	coverage = max(coverage,ditch*smoothstep(-0.62,0.12,foot+torn)*0.84);
	if (coverage < 0.001) { return; }
	float gravel = clamp(0.27 + patchy*0.82 + grit*0.41 + 0.20*driving - slow*0.35 -
		0.27*driving*farm + rock*0.42 - 0.44*mud*driving - fen*0.25,0.03,0.84);
	float dark = driving*farm*0.14 + wheel*(0.21+0.13*mud)+ditch*0.47;
	vec3 earth = mix(vec3(0.126,0.080,0.047),vec3(0.193,0.157,0.120),gravel);
	earth *= 1.0 + grit*0.25 + patchy*0.35;
	vec3 green = vec3(0.044,0.065,0.018);
	vec3 normal_tex = vec3(0.5,0.5,1.0);
	float surface_rough = 0.87;
	float pressed = clamp(1.0-dark+lip*bend*driving*traffic*0.115,0.35,1.2);
	pressed *= 1.0 + (1.0-driving)*(beaten*0.14-0.065);
	if (detail > 0.0) {
		// 2.7 m gravel, 1.9 m soil aggregates. The asymmetric offset between
		// patches and aggregate breaks repetition without rotating the tyre tread.
		vec2 stones_uv = point.xz / 2.7;
		vec4 stones = textureGrad(_texture_array_albedo,vec3(stones_uv,8.0),dx/2.7,dy/2.7);
		vec4 st_n = textureGrad(_texture_array_normal,vec3(stones_uv,8.0),dx/2.7,dy/2.7);
		vec2 soil_uv = point.xz/1.9+0.37;
		vec4 soil = textureGrad(_texture_array_albedo,vec3(soil_uv,4.0),dx/1.9,dy/1.9);
		vec4 so_n = textureGrad(_texture_array_normal,vec3(soil_uv,4.0),dx/1.9,dy/1.9);
		// Pick out individual aggregate grains rather than tinting an entire strip.
		float stone_weight = smoothstep(0.13,0.91,gravel+(stones.g-0.225)*1.32+0.38*grit2);
		vec3 loose = max(vec3(0.009),soil.rgb*vec3(0.87,1.22,1.35));
		// Fine compacted soil on the crown and a broken band of coarse aggregate.
		vec3 fines = textureGrad(_texture_array_albedo,vec3(point.xz*0.59,3.0),dx*0.59,dy*0.59).rgb;
		float earth_fraction = clamp(0.32+0.27*beaten+0.18*wheel+grit*0.4+slow*0.42-ditch*0.38,0.05,0.76);
		loose = mix(loose,fines*vec3(0.237,0.18,0.135),earth_fraction);
		vec3 grains = stones.rgb*vec3(0.76,0.625,0.504);
		vec3 close_color = mix(loose,grains,stone_weight);
		close_color *= 1.04 + grit*0.29 + patchy*0.28;
		vec4 relief = mix(so_n,st_n,stone_weight);
		if (rock*(1.0-driving)>0.015) {
			vec3 outcrop = textureGrad(_texture_array_albedo,vec3(point.xz*0.22,6.0),dx*0.22,dy*0.22).rgb;
			close_color = mix(close_color,outcrop,rock*(1.0-driving)*0.84);
		}
		if (grass > 0.005) {
			vec3 blades = textureGrad(_texture_array_albedo,vec3(point.xz*0.36,2.0),dx*0.36,dy*0.36).rgb;
			green = mix(green,blades*vec3(0.94,0.74,0.82),detail);
		}
		vec2 nm = (relief.rg-0.5)*0.78;
		float wet_track = mud*wheel;
		if (driving*bend > 0.001 && abs(across)<0.40) {
			vec4 orientation = textureLod(road_atlas,uv+vec2(0.0,68.0*inv.y),0.0)*2.0-1.0;
			vec2 axis = normalize(orientation.xy+vec2(0.00001));
			vec2 lateral = vec2(-axis.y,axis.x);
			// Normal slopes on both lips and the rounded compacted channel.
			float groove = across / half_rut;
			float ramp = -groove*exp(-groove*groove*1.14)*0.26;
			nm += vec2(lateral.x,-lateral.y)*ramp*sign(side)*bend*driving;
			if (wet_track > 0.002) {
				float s = atan(orientation.w,orientation.z)/TAU;
				vec2 wheel_uv = vec2(s,side>0.0?0.258:0.484) + vec2(side>0.0?0.35:0.0,across*sign(side)/5.6);
				// Explicit derivatives stay continuous through the periodic arc-length wrap.
				vec2 ddx = vec2(dot(dx,axis),dot(dx,lateral))/5.6;
				vec2 ddy = vec2(dot(dy,axis),dot(dy,lateral))/5.6;
				vec3 wet = textureGrad(_texture_array_albedo,vec3(wheel_uv,9.0),ddx,ddy).rgb;
				vec4 relief_wet = textureGrad(_texture_array_normal,vec3(wheel_uv,9.0),ddx,ddy);
				vec2 stamps = (relief_wet.x-0.5)*axis-(relief_wet.y-0.5)*lateral;
				nm = mix(nm,vec2(stamps.x,-stamps.y)+nm*0.55,wet_track*0.78);
				close_color = mix(close_color,wet*vec3(1.56,1.38,1.20),wet_track*0.57);
				relief.a = mix(relief.a,relief_wet.a*0.78,wet_track);
			}
		}
		normal_tex = vec3(0.5+nm,sqrt(max(0.0,0.25-dot(nm,nm)))+0.5);
		surface_rough = clamp(relief.a+0.075,0.44,0.95);
		earth = mix(earth,close_color,detail);
	}
	float mix_w = fade*coverage;
	earth = mix(earth,green,grass*0.90);
	earth = mix(earth,albedo,rock*(1.0-driving)*0.64);
	earth *= pressed * (0.95 + 0.05*flank);
	albedo = mix(albedo,earth,mix_w);
	ao = mix(ao,0.96-wheel*0.19,mix_w);
	float wetness = clamp(wheel*mud + 0.71*ditch,0.0,1.0);
	rough = mix(rough,clamp(surface_rough-wetness*0.24,0.49,0.98),mix_w*detail);
	spec = mix(spec,0.12+0.11*wetness,mix_w*detail);
	normal_uv = mix(normal_uv,normal_tex,mix_w*detail);
	n_strength = mix(n_strength,1.0,mix_w*detail);
}

