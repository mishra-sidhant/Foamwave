shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,skip_vertex_transform;
uniform int treatment=0;
uniform vec4 hoku : source_color=vec4(.98,.957,.882,1.);
uniform vec4 hiro : source_color=vec4(.92,.88,.76,1.);
uniform vec4 shadow : source_color=vec4(.53,.65,.64,1.);
varying float seed;
void vertex(){
	seed=INSTANCE_CUSTOM.z;
	float angle=6.2831*seed;
	vec2 dir=vec2(cos(angle),sin(angle));
	float size=(treatment==0?.018:.031)+pow(INSTANCE_CUSTOM.y,2.8)*(treatment==0?.086:.112);
	float aspect=.67+.45*fract(seed*19.13);
	vec2 shape=dir*VERTEX.x+vec2(-dir.y,dir.x)*VERTEX.y*aspect;
	VERTEX=(VIEW_MATRIX*MODEL_MATRIX[3]).xyz+vec3(size*shape,0.);
	POSITION=PROJECTION_MATRIX*vec4(VERTEX,1.);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float r=mix(length(p),abs(p.x)*.8+abs(p.y)*.86,.52+.27*seed);
	float aa=max(.045,fwidth(r));
	float edge=1.-smoothstep(.78-aa,.78+aa,r);
	vec3 paper=treatment==1?hoku.rgb:hiro.rgb;
	ALBEDO=treatment==0?mix(vec3(.43,.54,.56),vec3(.77,.83,.82),seed):mix(paper,shadow.rgb,smoothstep(.42,.85,r)*.49);
	ALPHA=edge*COLOR.a*(treatment==0?.76:.94);
}
