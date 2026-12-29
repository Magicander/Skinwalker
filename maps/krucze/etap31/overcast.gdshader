shader_type sky;
render_mode use_quarter_res_pass;

// Stationary stratiform cloud cover. Computed on the reduced sky pass, not over the foliage.
float hash(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float value_noise(vec2 p){
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void sky(){
	if (AT_QUARTER_RES_PASS || AT_CUBEMAP_PASS){
		vec3 d=EYEDIR;
		vec2 q=(d.xz/(max(0.,d.y)+.076))*vec2(1.7,2.4)+vec2(17.,8.);
		float v=0.;
		float gain=.54;
		for(int i=0;i<5;i++){
			v+=value_noise(q)*gain;
			q=mat2(vec2(1.83,.78),vec2(-.78,1.83))*q+5.25;
			gain*=.485;
		}
		float cloud=smoothstep(.22,.82,v);
		vec3 high=mix(vec3(.091,.126,.159),vec3(.35,.404,.44),cloud);
		vec3 horizon=vec3(.434,.486,.508);
		vec3 light=mix(horizon,high,smoothstep(.002,.56,d.y));
		if (LIGHT0_ENABLED) {
			float dot_sun=max(dot(d,LIGHT0_DIRECTION),0.);
			light+=vec3(.39,.34,.28)*pow(dot_sun,7.)*(.42+.58*cloud);
		}
		COLOR=mix(vec3(.097,.119,.133),light,smoothstep(-.47,.009,d.y));
	} else {
		COLOR=QUARTER_RES_COLOR.rgb;
	}
}