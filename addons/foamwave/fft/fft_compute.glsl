#[compute]
#version 460
// Each lane computes both outputs of one Stockham butterfly from the same product.
#define MAX_MAP_SIZE 512u
#define NUM_SPECTRA 4u
layout(local_size_x=256) in;
layout(std430,set=0,binding=0) restrict readonly buffer Factors { vec4 butterfly[]; };
layout(std430,set=0,binding=1) restrict buffer FFTBuffer { vec2 data[]; };
layout(push_constant) uniform Batch { uint first_band; };
shared vec2 scratch[2*MAX_MAP_SIZE];

void main(){
    uint n=gl_NumWorkGroups.y;
    uint lane=gl_LocalInvocationID.x;
    // Every invocation must reach every workgroup barrier at either grid size.
    bool participates=lane<n/2u;
    uint plane=n*n;
    uint band=first_band+gl_WorkGroupID.z/NUM_SPECTRA;
    uint layer=gl_WorkGroupID.z%NUM_SPECTRA;
    uint input_base=(band*NUM_SPECTRA*2u+layer)*plane+gl_WorkGroupID.y*n;
    if(participates){
        scratch[lane]=data[input_base+lane];
        scratch[lane+n/2u]=data[input_base+lane+n/2u];
    }
    uint source=0u;
    for(uint stage=0u,stride=1u;stride<n;stage++,stride<<=1u){
        barrier();
        if(participates){
            uint first=(lane & ~(stride-1u))*2u + (lane & (stride-1u));
            vec2 twiddle=butterfly[stage*n+first].zw;
            vec2 upper=scratch[source+lane];
            vec2 lower=scratch[source+lane+n/2u];
            vec2 product=vec2(lower.x*twiddle.x-lower.y*twiddle.y,lower.x*twiddle.y+lower.y*twiddle.x);
            uint destination=MAX_MAP_SIZE-source;
            scratch[destination+first]=upper+product;
            scratch[destination+first+stride]=upper-product;
        }
        source=MAX_MAP_SIZE-source;
    }
    barrier();
    if(!participates)return;
    uint output_base=input_base+NUM_SPECTRA*plane;
    data[output_base+lane]=scratch[source+lane];
    data[output_base+lane+n/2u]=scratch[source+lane+n/2u];
}
