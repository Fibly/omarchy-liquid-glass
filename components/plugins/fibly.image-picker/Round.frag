#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    vec2 viewport;
};
layout(binding=1) uniform sampler2D source;
void main() {
    vec2 uv=qt_TexCoord0;
    vec2 q=abs(uv-.5)*viewport-viewport*.5+radius;
    float sd=length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-radius;
    float aa=max(.0001,.63*fwidth(sd));
    fragColor=texture(source,uv)*(1.-smoothstep(-aa,aa,sd))*qt_Opacity;
}
