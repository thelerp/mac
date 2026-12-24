#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec2 boxSize;
    vec2 offset;
    float radius;
    float spread;
    vec4 shadowColor;
};

// Rational degree-4 continuous supercircle SDF (1.528665 lead ratio, matching hyprlerp blurShapes.glsl).
float continuousRectSdf(vec2 p, vec2 halfBox, float radiusIn) {
    float r    = clamp(radiusIn, 0.0, min(halfBox.x, halfBox.y));
    vec2  pAbs = abs(p);
    if (r <= 1e-4) {
        vec2 q = pAbs - halfBox;
        return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
    }

    vec2  arg2  = clamp(vec2(2.8915570) - 1.4457785 * (2.0 * halfBox) / (1.528665 * r), vec2(0.0), vec2(1.0));
    float rLead = r * 1.528665;
    float rEff  = mix(rLead, r, max(arg2.x, arg2.y));
    vec2  qEff  = pAbs - halfBox + vec2(rEff);
    vec2  qNorm = max((pAbs - halfBox + vec2(rLead)) / max(rLead, 1e-5), vec2(0.0));

    float L  = length(qNorm);
    float mx = max(qNorm.x, qNorm.y);
    float mn = min(qNorm.x, qNorm.y);
    float t  = mx > 0.0 ? clamp(mn / mx, 0.0, 1.0) : 0.0;

    float poly   = (((-0.926054 * t + 3.15601) * t - 3.64122) * t + 1.26803) * t + 0.268531;
    float dSuper = (L + 1.0) - 1.0 / max(1.0 - t * t * clamp(L, 0.0, 1.0) * poly, 1e-4);

    vec2  qCirc = max(qNorm * 1.528665 - vec2(0.528665), vec2(0.0));
    float dCirc = length(qCirc) * 0.65416556 + 0.34583443;
    float dBlend;
    if (mx <= 0.0) {
        dBlend = mix(dSuper, dCirc, max(arg2.x, arg2.y)) - 1.0;
    } else {
        float mX = mix(dSuper, dCirc, arg2.x);
        float mY = mix(dSuper, dCirc, arg2.y);
        float s  = qNorm.y > qNorm.x ? 1.0 : -1.0;
        dBlend   = mix(mX, mY, clamp(0.5 - s + s * t, 0.0, 1.0)) - 1.0;
    }
    return min(max(qEff.x, qEff.y), 0.0) + rLead * dBlend;
}

void main() {
    vec2  halfBox = 0.5 * boxSize;
    vec2  pBody   = (qt_TexCoord0 - 0.5) * itemSize;
    float dBody   = continuousRectSdf(pBody, halfBox, radius);

    // Strictly exterior shadow starting outside the AA edge so no shadow bleeds onto the rim.
    float outerMask = smoothstep(0.0, 1.5, dBody);
    if (outerMask <= 1e-4) {
        fragColor = vec4(0.0);
        return;
    }

    vec2  shadowHalf = max(halfBox - vec2(3.0), vec2(1.0));
    float dShadow    = continuousRectSdf(pBody - offset, shadowHalf, max(radius - 3.0, 0.0));
    float t          = max(dShadow, 0.0) / max(spread, 1.0);
    float falloff    = exp(-4.2 * t * t) * (1.0 - smoothstep(0.62, 1.0, t));
    float alpha      = shadowColor.a * falloff * outerMask * qt_Opacity;
    fragColor = vec4(shadowColor.rgb * alpha, alpha);
}
