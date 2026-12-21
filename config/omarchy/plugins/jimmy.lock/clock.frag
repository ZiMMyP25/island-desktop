#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 region;
};
layout(binding=1) uniform sampler2D glyphs;
layout(binding=2) uniform sampler2D backdrop;
void main() {
    float a = texture(glyphs, qt_TexCoord0).a;
    // Pixels outside the glyphs need no wallpaper reads or colour math.
    if (a == 0.0) {
        fragColor = vec4(0.0);
        return;
    }
    vec2 p = region.xy + region.zw * qt_TexCoord0;
    vec2 d = 0.55 / vec2(64.0,36.0);
    vec3 c = (texture(backdrop,p+d).rgb + texture(backdrop,p-d).rgb
            + texture(backdrop,p+vec2(d.x,-d.y)).rgb
            + texture(backdrop,p+vec2(-d.x,d.y)).rgb) * 0.25;
    // Lift shadows and compress highlights while retaining local colour.
    vec3 tint = 0.38 + c * (1.53 - 0.94*c);
    float luma = dot(tint,vec3(0.213,0.715,0.072));
    tint = clamp(mix(vec3(luma),tint,1.18),0.32,1.0);
    fragColor = vec4(tint,1.0) * (qt_Opacity * a);
}
