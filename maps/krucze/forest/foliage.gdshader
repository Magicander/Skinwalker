shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap;
uniform vec3 tint = vec3(1.);
uniform float cutoff = 0.39;
uniform float wind = 0.0;
uniform float root_length = 1.0;
varying float contact;

void vertex() {
	float h = max(0.0,VERTEX.y);
	contact = smoothstep(0., root_length, h);
	if (wind > 0.) {
		vec3 anchor = MODEL_MATRIX[3].xyz;
		float t = TIME*1.35 + dot(anchor.xz,vec2(.26,.17));
		float bend = smoothstep(.015,root_length*2.35,h);
		VERTEX.xz += wind*bend*vec2(sin(t)+.37*sin(2.44*t+VERTEX.z*2.),.52*cos(t*.81));
	}
}

void fragment() {
	vec4 tex = texture(diffuse_map,UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	float luminance = dot(tex.rgb,vec3(.27,.58,.15));
	ALBEDO = mix(tex.rgb,vec3(luminance),.16)*tint*COLOR.rgb*mix(.52,1.,contact);
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(mix(n,VIEW_MATRIX[1].xyz,.34));
	ROUGHNESS = .92;
}
