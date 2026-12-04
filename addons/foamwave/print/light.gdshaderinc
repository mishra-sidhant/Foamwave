// Linear-light ink modulation. The cut's paper and its key line share this exposure.
uniform bool use_daylight=false;
uniform vec3 to_light=vec3(0.,1.,0.);
uniform vec4 shade_paper : source_color=vec4(1.);
uniform vec4 lit_paper : source_color=vec4(1.);
uniform vec4 glint_pigment : source_color=vec4(1.);
uniform float glint_strength=.6;

vec3 exposed_ink(vec3 ink,float facing){
	float light=smoothstep(-.19,.58,facing);
	return ink*mix(shade_paper.rgb,lit_paper.rgb,light);
}
