#version 440
#extension GL_GOOGLE_include_directive : require
#include "_sdf.glsl"

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec2 glassSize;
    vec2 srcSize;
    vec2 srcOffset;
    float pad;
    float radius;
    float bezel;
    float thickness;
    float dispersion;
    float blurPx;
    float tintMix;
    float saturation;
    float dark;
    float rim;
    float grain;
    float magnify;
    float shadowAmt;
    float splay;
};

layout(binding = 1) uniform sampler2D src;

const float PI = 3.14159265359;
const float GOLDEN_ANGLE = 2.39996322973;
const vec3  rimCol = vec3(0.98, 0.99, 1.0);
const vec2  defaultLight = vec2(-0.70710678, -0.70710678);
const float glassEta = 1.0 / 1.52;
const float opticalScale = 1.35;

float liquidHash(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec4 sampleBackdrop(vec2 uv, float lod) {
    vec2 invSrc = 0.5 / max(srcSize, vec2(1.0));
    return textureLod(src, clamp(uv, invSrc, vec2(1.0) - invSrc), lod);
}

void main() {
    vec2 safeItem = max(itemSize, vec2(1.0));
    vec2 safeGlass = max(glassSize, vec2(1.0));
    vec2 safeSrc = max(srcSize, vec2(1.0));

    vec2 itemPx = qt_TexCoord0 * safeItem;
    vec2 slabPx = itemPx - vec2(pad);
    vec2 halfExtents = 0.5 * safeGlass;
    vec2 p = slabPx - halfExtents;

    float r = clamp(radius, 0.0, min(halfExtents.x, halfExtents.y));
    float d = sdRoundedBox(p, halfExtents, r);
    float cov = 1.0 - smoothstep(-0.5, 0.5, d);

    float shAlpha = 0.0;
    if (shadowAmt > 0.001) {
        float shOffY = clamp(pad * 0.25, 2.0, 10.0);
        float shSigma = max(4.0, pad * 0.45);
        float sdSh = sdRoundedBox(p - vec2(0.0, shOffY), halfExtents, r);
        float falloff = exp(-0.5 * pow(max(sdSh, 0.0) / shSigma, 2.0));
        vec2 quadEdge = min(itemPx, safeItem - itemPx);
        float edgeFade = smoothstep(0.0, max(2.0, pad * 0.25), min(quadEdge.x, quadEdge.y));
        shAlpha = clamp(falloff * edgeFade * shadowAmt * 0.45, 0.0, 0.85);
    }

    if (cov <= 0.0005) {
        fragColor = vec4(0.0, 0.0, 0.0, shAlpha) * qt_Opacity;
        return;
    }

    float edgeDist = max(-d, 0.0);
    float bw = max(bezel, 1.0);
    float u = clamp(edgeDist / bw, 0.0, 1.0);

    float eps = 0.75;
    vec2 grad = vec2(
        sdRoundedBox(p + vec2(eps, 0.0), halfExtents, r) - sdRoundedBox(p - vec2(eps, 0.0), halfExtents, r),
        sdRoundedBox(p + vec2(0.0, eps), halfExtents, r) - sdRoundedBox(p - vec2(0.0, eps), halfExtents, r)
    );
    float gradLen = length(grad);
    vec2 outDir = (gradLen > 1e-5) ? (grad / gradLen) : vec2(0.0, -1.0);

    // C2-continuous circular lens dome slope + crown glass IOR 1.52.
    float om = 1.0 - u;
    float bevelSlope = min((om * sqrt(om)) / sqrt(max(u * (2.0 - u), 1e-4)), 4.0);
    vec3 N = normalize(vec3(outDir * bevelSlope, 1.0));
    vec3 R = refract(vec3(0.0, 0.0, -1.0), N, glassEta);
    vec2 refractPx = (R.xy / max(-R.z, 0.30)) * thickness * opticalScale;

    float magFactor = 1.0 + max(magnify, 0.0);
    vec2 magShift = vec2(0.0, p.y * (1.0 / magFactor - 1.0));

    vec2 invSrc = 1.0 / safeSrc;
    vec2 baseUv = (srcOffset + slabPx + magShift) * invSrc;
    vec2 refrUv = refractPx * invSrc;
    float disperse = clamp(dispersion, 0.0, 0.5);
    bool splitChroma = disperse > 1e-3 && dot(refractPx, refractPx) >= 0.25;

    vec3 refracted;
    if (blurPx <= 0.01) {
        if (!splitChroma) {
            refracted = sampleBackdrop(baseUv + refrUv, 0.0).rgb;
        } else {
            vec3 s0 = sampleBackdrop(baseUv + refrUv * (1.0 - disperse), 0.0).rgb;
            vec3 s1 = sampleBackdrop(baseUv + refrUv * (1.0 - 0.5 * disperse), 0.0).rgb;
            vec3 s2 = sampleBackdrop(baseUv + refrUv, 0.0).rgb;
            vec3 s3 = sampleBackdrop(baseUv + refrUv * (1.0 + 0.5 * disperse), 0.0).rgb;
            vec3 s4 = sampleBackdrop(baseUv + refrUv * (1.0 + disperse), 0.0).rgb;
            refracted = vec3(
                0.50 * (s0.r + s1.r),
                0.25 * s1.g + 0.50 * s2.g + 0.25 * s3.g,
                0.50 * (s3.b + s4.b)
            );
        }
    } else {
        float effBlur = max(blurPx, 0.0);
        float ign = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
        float baseAngle = ign * 2.0 * PI;
        float lod = clamp(log2(max(effBlur * 0.48, 1.0)), 0.0, 6.0);
        vec2 centerUv = baseUv + refrUv;
        vec2 dispUv = refrUv * disperse;

        vec3 acc = vec3(0.0);
        const int TAPS = 16;
        for (int i = 0; i < TAPS; ++i) {
            float rad = sqrt((float(i) + 0.5) / float(TAPS)) * effBlur;
            float ang = float(i) * GOLDEN_ANGLE + baseAngle;
            vec2 tapUv = centerUv + vec2(cos(ang), sin(ang)) * rad * invSrc;
            if (splitChroma) {
                acc.r += sampleBackdrop(tapUv - dispUv, lod).r;
                acc.g += sampleBackdrop(tapUv, lod).g;
                acc.b += sampleBackdrop(tapUv + dispUv, lod).b;
            } else {
                acc += sampleBackdrop(tapUv, lod).rgb;
            }
        }
        refracted = acc / float(TAPS);
    }

    float darkAmt = clamp(dark, 0.0, 1.0);
    float luma = dot(refracted, vec3(0.2126, 0.7152, 0.0722));
    vec3 vivid = max(mix(vec3(luma), refracted, saturation), vec3(0.0));
    vec3 tintColor = mix(vec3(0.969, 0.969, 0.976), vec3(0.090, 0.090, 0.102), darkAmt);
    float contrast = mix(1.0 - luma, luma, darkAmt);
    float tintGate = smoothstep(0.0, 0.05, tintMix);
    float effTint = clamp(tintMix + 0.06 * contrast * tintGate, 0.0, 0.90);
    vec3 col = mix(vivid, tintColor, effTint);
    col += mix(0.025, 0.0, darkAmt) * tintGate;

    // Dual-lobe specular + 360-degree Fresnel rim.
    float sp = clamp(splay, 0.0, 1.0);
    float lDot = dot(outDir, defaultLight);
    float primary = pow(max(lDot, 0.0), mix(4.2, 1.3, sp));
    float opposed = pow(max(-lDot, 0.0), mix(4.8, 1.6, sp)) * mix(0.55, 0.78, sp);
    float dirSpec = primary + opposed;

    float outerEdge = 1.0 - smoothstep(0.0, 1.1, edgeDist);
    float sideDark = outerEdge * (1.0 - clamp(dirSpec, 0.0, 1.0) * 0.75) * mix(0.22, 0.38, darkAmt);
    col *= 1.0 - sideDark;

    float fresnel = pow(1.0 - clamp(N.z, 0.0, 1.0), mix(2.6, 1.7, sp));
    float hairline = smoothstep(0.0, 0.55, edgeDist) * (1.0 - smoothstep(0.85, 2.15, edgeDist));
    float splayDecay = mix(2.2, max(bw * 0.42, 6.0), sp);
    float bevelSplay = exp(-max(edgeDist - 0.5, 0.0) / splayDecay) * fresnel;
    float rimMask = hairline * (mix(0.10, 0.22, sp) + dirSpec * 0.68) + bevelSplay * (0.06 + dirSpec * mix(0.08, 0.55, sp));

    float rimHeadroom = mix(1.0, 0.65, smoothstep(0.72, 0.98, luma));
    vec3 spillRim = mix(rimCol, clamp(vivid * 1.45 + 0.22, 0.0, 1.0), 0.34);
    float rimAmt = clamp(rimMask * clamp(rim, 0.0, 2.0) * rimHeadroom, 0.0, 0.90);
    col = mix(col, spillRim, rimAmt * 0.40) + spillRim * (rimAmt * 0.60) * (1.0 - col * 0.40);

    col += (liquidHash(gl_FragCoord.xy) + liquidHash(gl_FragCoord.xy * 1.7 + 17.0) - 1.0) * grain;
    col = clamp(col, vec3(0.0), vec3(1.0));
    float alpha = cov + shAlpha * (1.0 - cov);
    fragColor = vec4(col * cov, alpha) * qt_Opacity;
}
