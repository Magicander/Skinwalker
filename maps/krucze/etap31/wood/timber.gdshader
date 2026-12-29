shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D fibres : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D lichen : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D growth : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool boards;
varying vec3 world;
void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment(){
	// COLOR = exposure, damp from ground, peat, position across board (or pile).
	vec4 base=texture(grain,UV);
	vec4 detail=texture(fibres,UV);
	float shore=1.-smoothstep(6.08,6.42,world.y);
	float edge=boards?smoothstep(.57,.98,abs(2.*COLOR.a-1.)):1.;
	float seam=boards?smoothstep(.78,.97,abs(2.*UV2.y-1.)):0.;
	float damp=max(shore, COLOR.g * (.37+.63*edge));
	vec2 tile=UV2*.83+world.xz*.08;
	vec4 moss=texture(lichen,tile);
	float patches=smoothstep(.013,.18,moss.g-moss.r*.31);
	float amt=clamp((edge*.64+seam*.51)*(.1+COLOR.b*.88)+damp*.31,0.,1.)*patches*(.43+.57*smoothstep(-.65,.72,sin(world.x*3.1+world.z)+.68*sin(world.z*5.-world.x)));
	vec4 fibre=mix(detail,texture(growth,tile),amt);
	vec3 wood=mix(base.rgb,moss.rgb*vec3(.69,.75,.53),amt);
	ALBEDO=wood*COLOR.r*(boards?1.26:1.)*mix(vec3(1.),vec3(.62,.60,.53),COLOR.b)
		*mix(.36,1.,1.-damp)*mix(.77,1.,base.a)*(1.-seam*.13);
	NORMAL_MAP=fibre.rgb;
	NORMAL_MAP_DEPTH=.86;
	ROUGHNESS=clamp(.24+fibre.a*.74-damp*.16,.51,.97);
	SPECULAR=.21;
}