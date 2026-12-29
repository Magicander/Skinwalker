shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D silhouettes : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 light_tint=vec3(1.);
varying float shade;

void vertex() {
	// Both projections and the crown cap are fixed in the tree's local frame.
	float index = INSTANCE_CUSTOM.x;
	vec2 origin = vec2(mod(index,8.)*.125, floor(index/8.)*.20);
	float tip = INSTANCE_CUSTOM.w;
	float diameter = INSTANCE_CUSTOM.z;
	float elevation = normalize(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz).y;
	bool cap = UV2.x > .5;
	shade = INSTANCE_CUSTOM.y * .87;
	if (cap) {
		VERTEX.xz *= diameter;
		VERTEX.y = (.73 + (VERTEX.y-.73) * smoothstep(.10,.59,elevation))*tip;
		UV = origin + vec2(.125 * UV.x, (2.+UV.y)/15.);
		shade *= mix(.74,1.08,smoothstep(.57,.98,VERTEX.y/tip));
		if (elevation<.14) VERTEX = vec3(0.);
	} else {
		VERTEX.y *= tip;
		UV = origin + vec2(.125*UV.x,(1.-VERTEX.y)/7.5);
		shade *= mix(.64,1.,VERTEX.y/tip);
		if (elevation>.87) VERTEX = vec3(0.);
	}
}

void fragment() {
	vec4 tex = texture(silhouettes,UV);
	ALBEDO = tex.rgb * shade * light_tint;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = .31;
}
