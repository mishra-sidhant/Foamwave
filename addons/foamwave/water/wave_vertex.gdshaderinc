#include "res://addons/foamwave/water/impact.gdshaderinc"
uniform sampler2DArray displacement_field : repeat_enable,filter_linear;
uniform sampler2DArray slope_field : repeat_enable,filter_linear;
uniform vec4 spans;
uniform vec2 wind;
uniform float ocean_time;
varying vec2 parcel;
varying vec2 world_xz;
varying float height;

void vertex(){
	parcel = VERTEX.xz;
	float range_m = distance(parcel,CAMERA_POSITION_WORLD.xz);
	for(int i=0;i<4;i++){
		float cutoff=spans[i]*8.;
		VERTEX+=textureLod(displacement_field,vec3(parcel/spans[i],float(i)),0.).xyz*(1.-smoothstep(cutoff,cutoff*2.,range_m));
	}
	world_xz=VERTEX.xz;
	VERTEX.y+=disturbance(world_xz).x;
	height=VERTEX.y;
}
