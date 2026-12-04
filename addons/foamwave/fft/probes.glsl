#[compute]
#version 450

layout(local_size_x=8, local_size_y=8) in;
layout(rgba16f,set=0,binding=0) readonly uniform image2DArray displacements;
layout(rgba16f,set=0,binding=1) readonly uniform image2DArray slopes;
layout(std430,set=0,binding=2) writeonly buffer Probes { vec4 result[]; };
layout(push_constant) uniform Field { vec2 origin; float spacing; uint size; vec4 spans; };

vec4 sample_field(vec2 position, int band, bool read_slopes) {
    ivec2 dims=imageSize(displacements).xy;
    vec2 texel=fract(position/spans[band])*vec2(dims)-.5;
    ivec2 i=ivec2(floor(texel)), wrap=dims-1;
    vec2 f=fract(texel);
    vec4 v[4];
    for(int j=0;j<4;j++) {
        ivec3 at=ivec3((i+ivec2(j%2,j/2)) & wrap,band);
        v[j]=read_slopes ? imageLoad(slopes,at) : imageLoad(displacements,at);
    }
    return mix(mix(v[0],v[1],f.x),mix(v[2],v[3],f.x),f.y);
}
vec3 displacement(vec2 q) {
    vec3 v=vec3(0);
    for(int i=0;i<4;i++) v+=sample_field(q,i,false).xyz;
    return v;
}
void main() {
    uvec2 id=gl_GlobalInvocationID.xy;
    if(any(greaterThanEqual(id,uvec2(size)))) return;
    vec2 world=origin+vec2(id)*spacing;
    vec2 q=world;
    for(int n=0;n<6;n++) q += (world-q-displacement(q).xz)*.78;
    vec3 d=displacement(q);
    vec4 s=vec4(0);
    for(int i=0;i<4;i++) s+=sample_field(q,i,true);
    result[id.y*size+id.x]=vec4(d.y,s.xy,clamp(s.w,0.,1.));
}
