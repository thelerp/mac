#version 440
#extension GL_GOOGLE_include_directive : require
#include "_sdf.glsl"

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec2 mouse;
    float pad;
    float cornerR;
    float amount;
    float spread;
    vec4 tint;
};

void main() {
    vec2 px = qt_TexCoord0 * itemSize;
    vec2 center = itemSize * 0.5;
    vec2 halfSize = max(center - vec2(pad), vec2(0.0));
    float d = sdRoundedBox(px - center, halfSize, cornerR);

    float innerMask = 1.0 - smoothstep(-1.0, 0.0, d);
    float rim = innerMask * smoothstep(-3.5, -0.8, d);
    float halo = innerMask * exp(min(d, 0.0) * 0.14);
    float contour = rim * 0.75 + halo * 0.25;

    float distToMouse = length(px - (mouse + vec2(pad)));
    float proximity = exp(-distToMouse / max(spread, 1.0));
    float focus = mix(0.12, 1.0, proximity);

    float a = clamp(contour * focus * amount * tint.a, 0.0, 1.0);
    fragColor = vec4(tint.rgb * a, a) * qt_Opacity;
}
