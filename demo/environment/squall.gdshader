shader_type sky;
uniform sampler2D panorama : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D cloud_bank : source_color,filter_linear_mipmap,repeat_enable;
uniform float advection=0.;
void sky(){
	// The same unclipped radiance field supplies the visible sky and the water's reflections.
	float elevation=asin(clamp(EYEDIR.y,-1.,1.));
	float upper=clamp(.5-(elevation*1.48+.062)/PI,.006,.52);
	vec3 layer=textureLod(cloud_bank,vec2(SKY_COORDS.x+.32+advection*.000018,upper),0.).rgb;
	vec3 veil=textureLod(panorama,SKY_COORDS,0.).rgb;
	float l=dot(layer,vec3(.2126,.7152,.0722));
	float v=dot(veil,vec3(.2126,.7152,.0722));
	float storm=pow(max(l,.006),1.32)*.43/(1.+.10*l);
	vec3 clouds=storm*mix(vec3(.75,.85,.97),vec3(.99,1.,.97),smoothstep(.7,3.,l));
	clouds=mix(clouds,layer*.47,.063);
	vec3 haze=vec3(.35,.395,.435)*(.86+.16*min(v,2.));
	COLOR=mix(haze,clouds,smoothstep(-.052,.042,EYEDIR.y)*.94);
}