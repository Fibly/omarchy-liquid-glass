#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;
    vec2 focusPoint;
    vec2 viewport;
};
layout(binding=1) uniform sampler2D source;

// A single traveling convex edge. The center stays outside the viewport so
// the normal never folds at the origin. Work in screen-height units. Keep
// the radius and dispersion in logical pixels across fractional scales.
void main() {
    vec2 uv=qt_TexCoord0;
    if (phase<=0.) { fragColor=vec4(0.); return; }
    if (phase>=1.) { fragColor=texture(source,uv)*qt_Opacity; return; }
    float h=max(1.,viewport.y);
    float aspect=viewport.x/h;
    float ax=min(aspect,2.45)*.66;
    vec2 q=(uv-focusPoint)*vec2(ax,1.);
    float d=length(q);
    float farX=max(focusPoint.x,1.-focusPoint.x)*ax;
    float reach=length(vec2(farX,focusPoint.y));
    float radius=mix(focusPoint.y-1.06,reach+.065,phase);
    float dist=d-radius;
    if (dist>.115) { fragColor=vec4(0.);return; }
    if (dist<-.175) { fragColor=texture(source,uv)*qt_Opacity;return; }

    float envelope=smoothstep(0.,.105,phase)*(1.-smoothstep(.88,1.,phase));
    float ripple=dot(q,vec2(4.2,-1.9))+phase*3.2;
    float wave=dot(q,vec2(10.1,3.5))-phase*2.1;
    float f=dist+envelope*(.021*sin(ripple)+.006*sin(wave));
    vec2 gradient=q/max(.001,d)+envelope*(vec2(.0882,-.0399)*cos(ripple)+vec2(.0606,.021)*cos(wave));
    vec2 normal=normalize(gradient*vec2(ax/max(.001,aspect),1.));
    vec2 pixel=1./max(viewport,vec2(1.));
    float scale=clamp(h/880.,.65,1.26);
    float z=f*h/scale;
    float bell=exp(-.00142*(z+9.)*(z+9.));
    float inner=exp(-.00118*(z+42.)*(z+42.));
    vec2 shift=normal*pixel*scale*(19.*bell-4.6*inner)*envelope;
    vec2 p=uv-shift;
    // Ease the refraction down at the texture limits instead of extruding
    // the last column of pixels along a curved corner.
    vec2 limit=min(uv,1.-uv)*viewport;
    p=mix(uv,p,smoothstep(vec2(1.),vec2(24.)*scale,limit));
    vec2 split=(p-uv)*.046;
    vec3 sampleColor=vec3(texture(source,p+split).r,texture(source,p).g,texture(source,p-split).b);
    vec3 reflection=texture(source,clamp(uv-normal*(20.+8.*sin(ripple))*pixel,0.,1.)).rgb;
    vec3 pearl=mix(vec3(.88,.939,1.),reflection,.38);
    float glint=.65+.35*cos(3.1*ripple+wave*.6);
    float line=exp(-abs(z)*.91)*(.36+.41*glint);
    float caustic=exp(-.019*(z+20.+4.*sin(wave))*(z+20.+4.*sin(wave)))*.18;
    float sheen=(line+caustic+.088*bell)*envelope;
    sampleColor*=1.-envelope*(.095*inner+.072*bell);
    sampleColor=mix(sampleColor,pearl,sheen);
    float coverage=1.-smoothstep(-7.,6.,z);
    float gleam=(1.-coverage)*envelope*(line+.13*exp(-abs(z)*.077));
    fragColor=vec4(coverage*sampleColor+gleam*pearl,coverage+gleam)*qt_Opacity;
}
