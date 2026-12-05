#version 440
#extension GL_GOOGLE_include_directive : require
#include "../LerpSurfaceKit/_sdf.glsl"

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    vec2 itemSize;
    float radius;
    float seed;
};

layout(binding = 1) uniform sampler2D oldTex;
layout(binding = 2) uniform sampler2D newTex;

float hash21(vec2 p, float s) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031 + s * 0.1731);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float valueNoise(vec2 p, float s) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);

    float a = hash21(i, s);
    float b = hash21(i + vec2(1.0, 0.0), s);
    float c = hash21(i + vec2(0.0, 1.0), s);
    float d = hash21(i + vec2(1.0, 1.0), s);

    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p, float s) {
    float sum = 0.0;
    float amp = 0.5;
    for (int i = 0; i < 4; ++i) {
        sum += amp * valueNoise(p, s + float(i) * 19.37);
        p = p * 2.03 + vec2(17.1, 31.7);
        amp *= 0.5;
    }
    return sum / 0.9375;
}

void main() {
    vec2 px = qt_TexCoord0 * itemSize;
    vec2 halfSize = itemSize * 0.5;
    float d = sdRoundedBox(px - halfSize, halfSize, radius);
    float coverage = 1.0 - smoothstep(-0.5, 0.5, d);

    float minDim = max(min(itemSize.x, itemSize.y), 1.0);
    vec2 aspectUv = px / minDim;

    float coarse = fbm(aspectUv * 3.5, seed);
    float fine = valueNoise(aspectUv * 24.0, seed + 7.13);
    float noiseVal = coarse * 0.78 + fine * 0.22;

    float edge = 0.08;
    float threshold = mix(-edge, 1.0 + edge, clamp(progress, 0.0, 1.0));
    float mask = smoothstep(noiseVal - edge, noiseVal + edge, threshold);

    vec4 oldCol = texture(oldTex, qt_TexCoord0);
    vec4 newCol = texture(newTex, qt_TexCoord0);
    vec4 blended = mix(oldCol, newCol, mask);

    fragColor = blended * coverage * qt_Opacity;
}
