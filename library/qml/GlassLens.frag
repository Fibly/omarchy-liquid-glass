#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 extent;
    float curve;
    float alert;
    vec4 highlight;
};
layout(binding=1) uniform sampler2D source;

// Matches the public size tokens. library/build.py checks both renderers.
const float lensCrop = 40.;
const float lensBand = 15.;
const float lensBend = 14.;
const float lensSplit = .78;
const float lensEdge = 1.24;

// The image in this crop has no clock, controls, tint or text in it.
// Diffuse the view slightly while keeping large details recognizable.
vec3 diffuse(vec2 p, vec2 px) {
    vec2 a = vec2(2.65, 1.12) * px;
    vec2 b = vec2(-1.12, 2.65) * px;
    vec3 c = texture(source, p).rgb * .24;
    c += (texture(source, p + a).rgb + texture(source, p - a).rgb
        + texture(source, p + b).rgb + texture(source, p - b).rgb) * .13;
    c += (texture(source, p + a + b).rgb + texture(source, p - a - b).rgb
        + texture(source, p + a - b).rgb + texture(source, p - a + b).rgb) * .06;
    return c;
}

void main() {
    vec2 p = (qt_TexCoord0 - .5) * extent;
    vec2 q = abs(p) - extent * .5 + curve;
    vec2 outside = max(q, vec2(0.));
    float radial = length(outside);
    float depth = curve - radial - min(max(q.x, q.y), 0.);
    float aa = clamp(fwidth(depth), .35, 1.5);
    float mask = smoothstep(0., aa, depth);
    if (mask < .001) { fragColor = vec4(0.); return; }
    // One continuous contour drives refraction, the bevel and the pearl rim.
    vec2 n = sign(p) * (radial > .001 ? outside / radial
        : (q.y > q.x ? vec2(0.,1.) : vec2(1.,0.)));
    vec2 px = 1. / (extent + vec2(2. * lensCrop));
    float roll = 1. - smoothstep(.0, lensBand, depth);
    float bend = lensBend * roll * roll;
    vec2 hit = .5 + px * (p * .976 + n * bend);
    vec3 scene = diffuse(hit, px);
    if (roll > .001) {
        // Keep dispersion below one logical pixel and out of the center.
        vec2 split = n * px * (lensSplit * roll);
        vec3 direct = texture(source, hit).rgb;
        scene.r += .42 * (texture(source, hit + split).r - direct.r);
        scene.b += .42 * (texture(source, hit - split).b - direct.b);
    }
    scene = clamp(scene, 0., 1.);
    // A monotone shoulder keeps bright photos readable without replacing
    // their midtones with the same dark fill as the surrounding wallpaper.
    float light = dot(scene, vec3(.2126, .7152, .0722));
    vec3 field = vec3(.057,.069,.103) + scene * (.59 / (1. + 1.38 * light));
    vec3 pearl = vec3(.908,.956,1.);
    vec3 tone = mix(highlight.rgb, vec3(1.,.51,.62), alert);
    vec2 uv = qt_TexCoord0;
    float sweep = 1. - smoothstep(.0, .9, length((uv-vec2(.12,-.22))*vec2(1.2,.88)));
    field = mix(field, tone, .028 + .039 * uv.x + .035 * alert);
    field = mix(field, pearl, .066 * sweep + .029 * (1. - uv.y));
    if (depth < lensBand) {
        vec3 reflection = texture(source, .5 + px * (p + n * (29. - 2. * depth))).rgb;
        float key = dot(n, vec2(-.58,-.815));
        float glint = key * key;
        float diagonal = abs(uv.x - uv.y);
        float gloss = (1. - .85 * diagonal) * (.22 + .78 * glint);
        float rim = 1. - smoothstep(lensEdge-aa*.5, lensEdge+aa*.5, depth);
        float bevel = exp(-.50 * (depth-2.1) * (depth-2.1));
        float sink = exp(-.102 * (depth-5.4) * (depth-5.4));
        field *= 1. - sink * (.075 + .12 * (1. - gloss));
        vec3 edge = mix(pearl, tone, .12 + .32 * alert + .18 * uv.x);
        field = mix(field, mix(edge,reflection,.42), .16 * roll + bevel * (.075 + .32 * gloss));
        field = mix(field, edge, rim * (.27 + .66 * gloss + .08 * alert));
    }
    fragColor = vec4(field * mask, mask) * qt_Opacity;
}
