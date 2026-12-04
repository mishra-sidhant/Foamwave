uniform bool satta=false;
uniform sampler2D paper_fibre : repeat_enable,filter_linear_mipmap;
uniform vec4 indigo : source_color = vec4(.1255,.2431,.3725,1.);
uniform vec4 prussian : source_color = vec4(.1608,.3882,.5529,1.);
uniform vec4 pale : source_color = vec4(.8314,.8902,.8510,1.);
uniform vec4 reserve : source_color = vec4(.9804,.9569,.8824,1.);
uniform vec4 key_ink : source_color = vec4(.153,.255,.330,1.);
uniform float crest_spacing=1.;
uniform vec3 atlas_levels=vec3(.05,.38,.75);
uniform vec3 atlas_dark_delta=vec3(0.);
uniform vec3 atlas_wash_delta=vec3(0.);
uniform vec3 atlas_paper_delta=vec3(0.);

vec3 carved_ink(vec3 source){
	if(!satta)return source;
	float wash=clamp((source.g-atlas_levels.x)/(atlas_levels.y-atlas_levels.x),0.,1.);
	float paper=clamp((source.g-atlas_levels.y)/(atlas_levels.z-atlas_levels.y),0.,1.);
	return clamp(source+mix(mix(atlas_dark_delta,atlas_wash_delta,wash),atlas_paper_delta,paper),0.,1.);
}

float fibre(vec2 pixel){
	return texture(paper_fibre,pixel/512.).r-.50;
}
vec3 impression(vec3 ink, vec2 pixel){
	float grit=fibre(pixel);
	return clamp(ink*(1.+grit*.23)+grit*.013,vec3(0.),vec3(1.));
}
