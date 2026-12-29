shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bump : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(1.);
uniform float root_length = 0.8;
uniform sampler2D bark_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bark_relief : hint_normal, filter_linear_mipmap_anisotropic;
varying vec3 local;
varying float contact;
void vertex(){
	local=VERTEX;
	contact = smoothstep(-.04,root_length,VERTEX.y);
}
void fragment(){
	ALBEDO = texture(diffuse_map,UV).rgb*tint*COLOR.rgb*mix(.60,1.,contact);
	NORMAL_MAP = texture(bump,UV).rgb;
	NORMAL_MAP_DEPTH = .73;
	float amount=1.-smoothstep(3.,11.,length(VERTEX));
	if(amount>0.){
		vec2 uv=vec2(atan(local.z,local.x)*.71,-local.y*.8);
		vec4 detail=texture(bark_tex,uv);
		vec3 relief=texture(bark_relief,uv).rgb;
		ALBEDO*=mix(vec3(1.),clamp(.65+detail.rgb*2.7,vec3(.62),vec3(1.47)),amount*.69);
		NORMAL_MAP.xy=clamp(NORMAL_MAP.xy+(relief.xy-.5)*amount*.39,vec2(.02),vec2(.98));
	}
	SPECULAR = .21;
	ROUGHNESS = .91;
}
