uniform int impact_count=0;
uniform vec4 impacts[8]; // world x,z, age in seconds, impact amplitude in metres

// A short, outward travelling group riding on the wind sea.
vec3 disturbance(vec2 p) {
	vec3 field=vec3(0.0);
	for(int i=0;i<impact_count;i++){
		vec2 v=p-impacts[i].xy;
		float r=max(.02,length(v)), t=impacts[i].z;
		float front=r-4.7*t, width=1.1+t*.40;
		float phase=2.1*r-8.6*t;
		float a=impacts[i].w*exp(-front*front/(width*width)-.46*t)/(1.0+.16*r);
		float slope=a*(2.1*cos(phase)+sin(phase)*(-2.*front/(width*width)-.16/(1.+.16*r)));
		field+=vec3(a*sin(phase),slope*v/r);
	}
	return field;
}