#version 440

// Liquid Glass fragment shader supporting Regular (Dark/Light), Clear, Control,
// and Tinted/Subtle presets, continuous supercircle SDF, orientation-aware edge AA,
// quartic lens refraction and dispersion, tapered Regular edge bleed, self-lit
// meniscus lighting, 6-neighbor color coupling, and drop shadow.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;

    vec2  itemSize;        // ShaderEffect quad size in dp (glassSize + 2*pad)
    vec2  glassSize;       // Glass surface size in dp
    vec2  srcSize;         // Fallback: backdrop texture size in dp
    vec2  srcOffset;       // Fallback: quad origin offset in srcSize (dp)
    vec4  backdropRect;    // Preferred: xy = UV origin, zw = UV size
    vec4  radii;           // Per-corner radii TL, TR, BR, BL (dp); 0 falls back to scalar radius
    float pad;             // Exterior shadow/AA padding around glassSize (dp)
    float radius;          // Scalar corner radius fallback (dp)
    float dpr;             // Device pixel ratio (0 defaults to 1.0)
    float noBackdrop;      // 0 = live backdrop texture, 1 = self-lit meniscus mode

    float dark;            // 0 = light mode, 1 = dark mode
    float styleMode;       // 0 = Regular, 1 = Clear, 2 = Control, 3 = Tinted/Subtle
    float circularCorners; // 0 = continuous supercircle, 1 = circular arc
    float flatMode;        // 0 = Liquid Glass, 1 = flat frosted (strength = 0)
    float strength;        // 0..1 optical strength (used when hasStrength > 0.5)
    float hasStrength;     // 0 = derive from flatMode, 1 = use `strength` directly
    float dispersion;      // Chromatic dispersion (0..0.5)
    float blurPx;          // Interior blur radius (dp)
    float tintMix;         // Face tint mix (0..1)
    float saturation;      // Saturation multiplier (0 defaults to 1.22)
    float rim;             // Specular rim gain (0..2)
    float grain;           // Micro-grain amplitude (0..0.1)
    float shadowAmt;       // Exterior drop shadow opacity (0..1)
    float shadowSpread;    // Exterior drop shadow sigma in dp (0 = auto from pad)
    float shadowOffsetY;   // Exterior drop shadow Y offset in dp (0 = auto from pad)
    float bodyOpacity;     // Body alpha override (0 = auto from tintColor.a / style)
    float debug;           // 1 = backdrop UV debug view
    float backdropFlipY;   // 1 = flip V coordinate

    vec4  tintColor;       // rgb = tint color, a = body alpha (all 0 = default adaptive tint)
    vec2  lightDir;        // Normalized light dir (0 = auto)
    vec2  pointerPos;      // Pointer position in glass-local dp
    float pointerActive;   // 0/1 interactive pointer specular
    float hoverFactor;     // 0..1 hover lift
    float pressFactor;     // 0..1 press lift

    float neighborCount;   // 0..6 coupled sibling glass surfaces
    float bleedStrength;   // Neighbor bleed gain (0 = auto)
    vec4  neighborGeom0;   // xy = center (local dp), zw = halfSize (dp)
    vec4  neighborGeom1;
    vec4  neighborGeom2;
    vec4  neighborGeom3;
    vec4  neighborGeom4;
    vec4  neighborGeom5;
    vec4  neighborColor0;  // rgb = neighbor color, a = emission weight
    vec4  neighborColor1;
    vec4  neighborColor2;
    vec4  neighborColor3;
    vec4  neighborColor4;
    vec4  neighborColor5;
};

layout(binding = 1) uniform sampler2D src;

const vec2 kDefaultBackdropLight = vec2(0.0, -1.0);
const vec2 kDefaultSelfLitLight  = vec2(-0.70710678, -0.70710678);

struct GlassOpticalParams {
    float ovalization;
    float innerAmtDp;
    float innerHeightDp;
    float outerAmtDp;
    float outerHeightDp;
    float refDist0;
    float refDist1;
    float refOpacity;
    float blurFillDarken;
    float blurFillRadiusDp;
    float wallMinBlur;
    bool  isRegular;
    bool  isClear;
    bool  isControl;
    bool  isTinted;
    bool  isLightRegular;
};

// ── Math & Color Utilities ──

float liquidHash(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec3 liquidUnpremul(vec4 c) {
    return clamp(c.rgb / max(c.a, 1e-3), 0.0, 4.0);
}

// Quarter-circle displacement profile: amount at depth=0, smoothly 0 at depth=height.
float liquidQc(float depthDp, float amountDp, float heightDp) {
    if (heightDp <= 1e-4) return 0.0;
    float t = clamp(depthDp / heightDp, 0.0, 1.0);
    return amountDp * (1.0 - sqrt(clamp(t * (2.0 - t), 0.0, 1.0)));
}

// 4-stop piecewise-linear blur radius ramp driven by (disp + signedDist).
float liquidBlurRadius4Stop(float x, float blurRadius, vec4 dists, vec4 alphas) {
    vec3  d0 = dists.xyz;
    vec3  d1 = dists.yzw;
    vec3  w  = clamp((vec3(x) - d0) / max(d1 - d0, vec3(1e-4)), 0.0, 1.0);
    float ba = alphas.x - dot(alphas.yzw, w);
    return max(ba * blurRadius, 0.0);
}

// Degree-5 Gaussian CDF approximation for analytic inner ring shadow falloff.
float liquidGaussianCdf(float x) {
    float t  = clamp(0.25 * x + 0.5, 0.0, 1.0) * 4.0 - 2.0;
    float t2 = t * t;
    return (((0.00295448 * t2 - 0.0344543) * t2 + 0.168213) * t2 - 0.560546) * t + 0.5;
}

// BT.709 YCC tone & saturation composite: algebraic identity Y' + sat * (RGB - Y).
vec3 liquidYccComposite(vec3 rgb, float whitePt, float blackPt, float sat, vec4 fillCol) {
    float y      = dot(rgb, vec3(0.21260, 0.71520, 0.07220));
    float y2     = (whitePt - blackPt) * y + blackPt;
    vec3  outRgb = vec3(y2) + (rgb - vec3(y)) * sat;
    return outRgb * (1.0 - fillCol.a) + fillCol.rgb * fillCol.a;
}

// Saturation-preserving luminance headroom compression.
vec3 liquidMaxLumaCompress(vec3 rgb, float maxLumaComp) {
    if (maxLumaComp <= 1e-4) return rgb;
    float L = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
    float f = clamp(1.0 - L * maxLumaComp, 0.0, 1.0);
    return mix(vec3(f * L), f * rgb, 1.0 + 0.30 * (1.0 - f));
}

// Saturation-boosting rim color matrix.
vec3 liquidVibrantRim(vec3 bg) {
    vec3 v = vec3(
         2.6705 * bg.r - 1.1088 * bg.g - 0.1117 * bg.b + 0.05,
        -0.3295 * bg.r + 1.8914 * bg.g - 0.1119 * bg.b + 0.05,
        -0.3297 * bg.r - 1.1084 * bg.g + 2.8881 * bg.b + 0.05
    );
    return clamp(v, 0.0, 1.25);
}

vec3 liquidApplyGrain(vec3 col, float grainAmt) {
    if (grainAmt > 1e-4) {
        col += (liquidHash(gl_FragCoord.xy) + liquidHash(gl_FragCoord.xy * 1.7 + 17.0) - 1.0) * grainAmt;
    }
    return col;
}

// ── Continuous Supercircle SDF ──

// Rational degree-4 supercircle SDF (1.528665 lead ratio) with smooth circular arc blend.
void liquidSupercircleSdf(vec2 pAbs, vec2 halfSz, float rIn, vec2 arg2,
                          out float sdOut, out vec2 gAbsOut) {
    float r = abs(rIn);
    if (r <= 1e-4) {
        vec2  q    = pAbs - halfSz;
        vec2  posQ = max(q, vec2(0.0));
        float pLen = length(posQ);
        sdOut      = pLen + min(max(q.x, q.y), 0.0);
        vec2 gCor  = pLen > 1e-6 ? (posQ / pLen) : vec2(0.0);
        vec2 gEdg  = q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
        gAbsOut    = (gCor.x + gCor.y) > 0.0 ? gCor : gEdg;
        return;
    }

    vec2 qBox = pAbs - halfSz;
    if (abs(halfSz.x - halfSz.y) < 0.5 && r >= min(halfSz.x, halfSz.y) - 0.5) {
        float pLen = length(pAbs);
        sdOut      = pLen - r;
        gAbsOut    = pLen > 1e-5 ? (pAbs / pLen) : vec2(1.0, 0.0);
        return;
    }
    float rLead = r * 1.528665;
    vec2  qLead = qBox + vec2(rLead);

    if (qLead.x <= 0.0 && qLead.y <= 0.0) {
        sdOut   = max(qBox.x, qBox.y);
        gAbsOut = qBox.x > qBox.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
        return;
    }
    if (qLead.x <= 0.0 && qBox.y >= -r) {
        sdOut   = qBox.y;
        gAbsOut = vec2(0.0, 1.0);
        return;
    }
    if (qLead.y <= 0.0 && qBox.x >= -r) {
        sdOut   = qBox.x;
        gAbsOut = vec2(1.0, 0.0);
        return;
    }

    float rEff  = mix(rLead, r, max(arg2.x, arg2.y));
    vec2  qEff  = qBox + vec2(rEff);
    vec2  qNorm = max(qLead / max(rLead, 1e-5), vec2(0.0));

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

    sdOut = min(max(qEff.x, qEff.y), 0.0) + rLead * dBlend;

    vec2  posQ = max(qEff, vec2(0.0));
    float pLen = length(posQ);
    vec2  gCor = pLen > 1e-6 ? (posQ / pLen) : vec2(0.0);
    vec2  gEdg = qEff.x > qEff.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
    gAbsOut    = (gCor.x + gCor.y) > 0.0 ? gCor : gEdg;
}

// Evaluates signed distance (negative inside), pure outward normal gRaw, and ovalized normal gOval.
void liquidShapeSdf(vec2 ext, vec4 r4, vec2 pos, float continuousCurve, float ovalization,
                    out float sdOut, out vec2 gRaw, out vec2 gOval) {
    vec2  halfSz = 0.5 * ext;
    vec2  p      = pos - halfSz;
    vec2  row    = mix(r4.xy, r4.wz, step(0.0, p.y));
    float minH   = min(halfSz.x, halfSz.y);
    float r      = clamp(mix(row.x, row.y, step(0.0, p.x)), 0.0, minH);
    vec2  sgn    = vec2(p.x >= 0.0 ? 1.0 : -1.0, p.y >= 0.0 ? 1.0 : -1.0);
    vec2  arg2   = (continuousCurve > 0.5 && r > 1e-4)
        ? clamp(vec2(2.8915570) - 1.4457785 * (2.0 * halfSz) / (1.528665 * r), vec2(0.0), vec2(1.0))
        : vec2(1.0);

    vec2 gAbs;
    liquidSupercircleSdf(abs(p), halfSz, r, arg2, sdOut, gAbs);
    gRaw = gAbs * sgn;

    vec2  ovalV   = vec2(p.x, p.y * halfSz.x / max(halfSz.y, 1.0));
    float ovalL   = length(ovalV);
    vec2  ovalN   = ovalL > 1e-4 ? (ovalV / ovalL) : gRaw;
    vec2  blended = mix(gRaw, ovalN, clamp(ovalization, 0.0, 1.0));
    float bLen    = length(blended);
    gOval         = bLen > 1e-4 ? (blended / bLen) : gRaw;
}

// ── Backdrop Sampling & Material Stages ──

// 5-tap rotated diamond filter with hardware trilinear mip LOD.
vec4 sampleBackdropBase(vec2 uv, vec2 dx, vec2 dy, vec2 uvMin, vec2 uvMax, float blurRadPx) {
    if (blurRadPx <= 0.65) {
        return textureLod(src, clamp(uv, uvMin, uvMax), 0.0);
    }
    float lod = clamp(log2(max(blurRadPx * 0.42, 1.0)), 0.0, 4.5);
    vec2  rad = vec2(blurRadPx * 0.68);
    vec2  d0  = ( 0.92388 * rad.x) * dx + ( 0.38268 * rad.y) * dy;
    vec2  d1  = (-0.38268 * rad.x) * dx + ( 0.92388 * rad.y) * dy;

    vec4 acc = textureLod(src, clamp(uv, uvMin, uvMax), lod) * 0.28;
    acc += textureLod(src, clamp(uv + d0, uvMin, uvMax), lod) * 0.18;
    acc += textureLod(src, clamp(uv - d0, uvMin, uvMax), lod) * 0.18;
    acc += textureLod(src, clamp(uv + d1, uvMin, uvMax), lod) * 0.18;
    acc += textureLod(src, clamp(uv - d1, uvMin, uvMax), lod) * 0.18;
    return acc;
}

// Single-tap hardware trilinear mip LOD fetch for secondary optical layers.
vec4 sampleBackdropTap(vec2 uv, vec2 uvMin, vec2 uvMax, float blurRadPx) {
    float lod = blurRadPx <= 0.65 ? 0.0 : clamp(log2(max(blurRadPx * 0.62, 1.0)), 0.0, 5.0);
    return textureLod(src, clamp(uv, uvMin, uvMax), lod);
}

GlassOpticalParams glassResolveParams(float mode, float minDimDp, float str) {
    GlassOpticalParams p;
    p.isClear        = (mode > 0.5 && mode < 1.5);
    p.isControl      = (mode >= 1.5 && mode < 2.5);
    p.isTinted       = (mode >= 2.5);
    p.isRegular      = (!p.isClear && !p.isControl && !p.isTinted);
    p.isLightRegular = (p.isRegular && dark <= 0.5);

    float sizeFrac  = clamp(minDimDp / 200.0, 0.14, 1.0);
    float heightCap = clamp(minDimDp * 0.32 / 20.0, 0.28, 1.0);
    float tileFrac  = clamp(minDimDp / 180.0, 0.26, 1.0);

    if (p.isControl) {
        p.ovalization      = 0.28;
        p.innerAmtDp       = -mix(58.0, 80.0, tileFrac) * str;
        p.innerHeightDp    =  mix(18.0, 21.0, tileFrac);
        p.outerAmtDp       =  mix(18.0, 30.0, tileFrac) * str;
        p.outerHeightDp    =  mix(10.0, 16.0, tileFrac);
        p.refDist0         = -15.0 * clamp(minDimDp / 60.0, 0.65, 1.15);
        p.refDist1         = -1.0;
        p.refOpacity       = 0.36;
        p.blurFillDarken   = 0.0;
        p.blurFillRadiusDp = 0.0;
        p.wallMinBlur      = 0.62;
    } else if (p.isClear) {
        p.ovalization      = 0.34;
        p.innerAmtDp       = -mix(24.0, 64.0, tileFrac) * str;
        p.innerHeightDp    =  mix(12.5, 20.0, tileFrac);
        p.outerAmtDp       =  40.0 * sizeFrac * str;
        p.outerHeightDp    =  25.0 * sizeFrac;
        p.refDist0         = -8.0 * heightCap;
        p.refDist1         = -1.0;
        p.refOpacity       = 0.24;
        p.blurFillDarken   = 0.0;
        p.blurFillRadiusDp = 0.0;
        p.wallMinBlur      = 0.20;
    } else if (p.isTinted) {
        p.ovalization      = 0.30;
        p.innerAmtDp       = -38.0 * tileFrac * str;
        p.innerHeightDp    =  14.0 * heightCap;
        p.outerAmtDp       =  12.0 * tileFrac * str;
        p.outerHeightDp    =   8.0 * heightCap;
        p.refDist0         = -6.0 * heightCap;
        p.refDist1         = -1.0;
        p.refOpacity       = 0.20;
        p.blurFillDarken   = 0.0;
        p.blurFillRadiusDp = 0.0;
        p.wallMinBlur      = 0.58;
    } else {
        p.ovalization      = 0.30;
        p.innerAmtDp       = -mix(28.0, 64.0, tileFrac) * str;
        p.innerHeightDp    =  mix(13.0, 20.0, tileFrac);
        p.outerAmtDp       =  50.0 * sizeFrac * str;
        p.outerHeightDp    =  40.0 * sizeFrac;
        p.refDist0         = -8.0 * heightCap;
        p.refDist1         = -1.0;
        p.refOpacity       = 0.42;
        p.blurFillDarken   = dark > 0.5 ? 0.35 : 0.15;
        p.blurFillRadiusDp = 10.0;
        p.wallMinBlur      = p.isLightRegular ? 0.65 : 0.58;
    }
    return p;
}

vec3 liquidApplyFaceMatrix(vec3 refracted, vec3 effTintRgb, float tintAmt, float sat,
                           GlassOpticalParams p, out float luma) {
    luma       = dot(refracted, vec3(0.2126, 0.7152, 0.0722));
    float sdrL = clamp(luma, 0.0, 1.0);

    if (p.isControl) {
        vec3  comp    = liquidMaxLumaCompress(refracted, 0.12);
        float blackPt = mix(0.065, 0.085, smoothstep(0.35, 0.85, sdrL));
        float effSat  = clamp(max(sat, 1.28), 1.0, 1.42);
        return clamp(liquidYccComposite(comp, 0.84, blackPt, effSat, vec4(1.0, 1.0, 1.0, 0.035)), 0.0, 1.25);
    }

    if (p.isClear) {
        float brightBg = smoothstep(0.60, 0.94, sdrL);
        float whitePt  = mix(1.04, 0.96, brightBg);
        float blackPt  = mix(0.03, 0.08, brightBg);
        vec4  fillCol  = vec4(0.95, 0.96, 0.98, mix(0.02, 0.14, brightBg));
        return clamp(liquidYccComposite(refracted, whitePt, blackPt, clamp(sat, 1.0, 1.22), fillCol), 0.0, 1.25);
    }

    if (p.isTinted) {
        float whitePt = dark > 0.5 ? 0.70 : 0.98;
        float blackPt = dark > 0.5 ? 0.06 : 0.16;
        return clamp(liquidYccComposite(refracted, whitePt, blackPt, sat, vec4(effTintRgb, clamp(tintAmt, 0.0, 0.85))), 0.0, 1.25);
    }

    if (dark > 0.5) {
        vec3  comp  = liquidMaxLumaCompress(refracted, 0.25);
        float fillA = clamp(tintAmt * 0.68, 0.22, 0.54);
        return clamp(liquidYccComposite(comp, 0.68, 0.08, clamp(sat, 1.0, 1.26), vec4(effTintRgb, fillA)), 0.0, 1.20);
    }

    float fillA = clamp(tintAmt * 0.60 + 0.12 * (1.0 - sdrL), 0.22, 0.52);
    return clamp(liquidYccComposite(refracted, 1.03, 0.24, clamp(sat, 1.0, 1.30), vec4(effTintRgb, fillA)), 0.0, 1.15);
}

// Grazing-ray color coupling from sibling surfaces.
void glassAccumNeighbor(vec2 localDp, vec2 gRaw, float luma, float bleedGain,
                        vec4 nGeom, vec4 nColor, inout vec3 bleedRgb, inout float bleedW) {
    vec2  nc   = nGeom.xy;
    vec2  nh   = nGeom.zw;
    if (nh.x <= 0.0 || nh.y <= 0.0) return;
    float nr   = min(nh.x, nh.y);
    vec2  bN   = max(nh - vec2(nr), vec2(0.0));
    vec2  qN   = abs(localDp - nc) - bN;
    float dist = length(max(qN, vec2(0.0))) + min(max(qN.x, qN.y), 0.0) - nr;
    if (dist > 34.0) return;

    vec2  rel    = nc - localDp;
    float relLen = length(rel);
    if (relLen <= 1e-4) return;
    float align = dot(rel / relLen, gRaw);
    if (align <= 0.0) return;

    float angCone  = pow(align, 2.6);
    float prox     = exp(-max(dist, 0.0) / 11.0) * (1.0 - smoothstep(26.0, 34.0, dist));
    vec3  nCol     = nColor.rgb;
    float nEmit    = nColor.a;
    float nLuma    = dot(nCol, vec3(0.2126, 0.7152, 0.0722));
    float nChroma  = max(max(nCol.r, nCol.g), nCol.b) - min(min(nCol.r, nCol.g), nCol.b);
    float lumaDiff = max(nLuma - luma, 0.0);
    float w        = angCone * prox * nEmit * bleedGain * (nChroma * 2.50 + lumaDiff * 0.60 + nLuma * 0.08);
    bleedRgb += nCol * w;
    bleedW   += w;
}

void glassCollectNeighborBleed(vec2 localDp, vec2 gRaw, float depthDp, float luma, float str,
                               out vec3 bleedRgb, out float bleedW) {
    bleedRgb = vec3(0.0);
    bleedW   = 0.0;
    int nCount = int(neighborCount + 0.5);
    if (nCount <= 0 || str <= 1e-4 || depthDp >= 14.0) return;

    float bleedGain = bleedStrength > 1e-4 ? bleedStrength : (dark > 0.5 ? 1.15 : 0.85);
    if (nCount >= 1) glassAccumNeighbor(localDp, gRaw, luma, bleedGain, neighborGeom0, neighborColor0, bleedRgb, bleedW);
    if (nCount >= 2) glassAccumNeighbor(localDp, gRaw, luma, bleedGain, neighborGeom1, neighborColor1, bleedRgb, bleedW);
    if (nCount >= 3) glassAccumNeighbor(localDp, gRaw, luma, bleedGain, neighborGeom2, neighborColor2, bleedRgb, bleedW);
    if (nCount >= 4) glassAccumNeighbor(localDp, gRaw, luma, bleedGain, neighborGeom3, neighborColor3, bleedRgb, bleedW);
    if (nCount >= 5) glassAccumNeighbor(localDp, gRaw, luma, bleedGain, neighborGeom4, neighborColor4, bleedRgb, bleedW);
    if (nCount >= 6) glassAccumNeighbor(localDp, gRaw, luma, bleedGain, neighborGeom5, neighborColor5, bleedRgb, bleedW);
}

void glassApplyNeighborDroplet(inout vec3 col, inout vec3 rimCol, inout float rimMask,
                               vec3 neighborBleedRgb, float neighborBleedW,
                               float depthDp, float highKey, float bleedSat, float rimBoost) {
    if (neighborBleedW <= 1e-4) return;
    vec3  bleedHue  = neighborBleedRgb / max(neighborBleedW, 1e-4);
    float bw        = neighborBleedW / (0.85 + neighborBleedW);
    float dropShape = pow(bw, 1.15);
    float radTail   = 1.0 - smoothstep(10.0, 14.0, depthDp);
    float dropBody  = exp(-pow(depthDp / mix(1.20, 4.40, dropShape), 1.45)) * radTail;
    float dropLip   = exp(-pow(depthDp / mix(0.55, 1.65, dropShape), 1.50)) * radTail;

    float bLuma       = dot(bleedHue, vec3(0.2126, 0.7152, 0.0722));
    vec3  bVivid      = clamp(mix(vec3(bLuma), bleedHue, bleedSat), 0.0, 1.0);
    vec3  darkTarget  = mix(col, max(col * 0.70 + bVivid * 0.58, bVivid * 0.65), 0.85);
    vec3  lightTarget = mix(col, bVivid, 0.44);
    col = mix(col, mix(darkTarget, lightTarget, highKey), dropBody * dropShape * 0.58);

    vec3 bleedRim = clamp(bVivid * rimBoost + 0.06, 0.0, 1.0);
    rimCol  = mix(rimCol, bleedRim, clamp(dropShape * 1.10, 0.0, 0.92));
    rimMask = max(rimMask, dropLip * dropShape * 0.95);
}

// Self-lit meniscus rim lighting + neighbor coupling for glass controls without a backdrop.
vec3 glassApplySelfLitMeniscus(vec3 col, vec2 localDp, vec2 gRaw, vec2 light, float depthDp,
                               float minDimDp, float luma, float str, float effSat,
                               vec3 neighborBleedRgb, float neighborBleedW, out float rimAmt) {
    rimAmt = 0.0;
    if (str <= 1e-4 || depthDp > 14.0) return col;

    const vec3 kRimCol = vec3(0.95, 0.97, 1.0);
    float effRim = clamp(rim, 0.0, 2.0) * str * (1.0 + hoverFactor * 0.16 + pressFactor * 0.24);
    float lDot   = dot(gRaw, light);

    float litPos    = smoothstep(0.08, 0.78, max(lDot, 0.0));
    float litNeg    = smoothstep(0.08, 0.78, max(-lDot, 0.0)) * 0.94;
    float envSpec   = litPos + litNeg;
    float shadowArc = 1.0 - clamp(envSpec, 0.0, 1.0);

    float rimDepth = mix(0.50, 1.25, clamp(envSpec, 0.0, 1.0));
    float hairline = exp(-pow(depthDp / rimDepth, 1.45));
    float rimCore  = exp(-pow(depthDp * 1.25, 1.6));

    float highKey   = smoothstep(0.62, 0.92, luma);
    float outerLip  = exp(-pow(depthDp * 1.4285714, 1.8));
    float darkDip   = rimCore * shadowArc * mix(0.11, 0.14, dark);
    float lightEdge = outerLip * highKey * (1.0 - dark * 0.45) * mix(0.11, 0.17, shadowArc);
    col *= 1.0 - clamp(darkDip + lightEdge, 0.0, 0.28);

    float rimMask = hairline * envSpec;
    if (pointerActive > 0.5 && hairline > 1e-4) {
        vec2  pdDp = localDp - pointerPos;
        float prDp = max(62.0, minDimDp * 0.82);
        rimMask   += exp(-dot(pdDp, pdDp) / (prDp * prDp)) * hairline * 0.30;
    }

    vec3  vivid       = mix(vec3(luma), col, effSat);
    float rimHeadroom = mix(1.0, 0.72, smoothstep(0.74, 0.98, luma));
    float chroma      = max(max(col.r, col.g), col.b) - min(min(col.r, col.g), col.b);
    float spillMix    = mix(0.22, 0.78, smoothstep(0.08, 0.45, chroma));
    vec3  spillRim    = mix(kRimCol, clamp(vivid * 1.40 + 0.14, 0.0, 1.0), spillMix);

    glassApplyNeighborDroplet(col, spillRim, rimMask, neighborBleedRgb, neighborBleedW,
                              depthDp, highKey, 1.40, 1.24);

    float litRimMask = mix(rimMask, rimMask * smoothstep(0.0, 0.55, depthDp), highKey * (1.0 - dark));
    rimAmt = clamp(litRimMask * effRim * rimHeadroom, 0.0, 0.92);
    return mix(col, spillRim, rimAmt * 0.42)
         + spillRim * (rimAmt * 0.54) * (1.0 - clamp(col, 0.0, 1.0) * 0.34);
}

// Analytic Gaussian-ERF inner ring shadow masked inside the tile.
vec3 glassApplyRingShadow(vec3 col, vec2 gRaw, float depthDp, float str, GlassOpticalParams p) {
    if (str <= 1e-4 || p.isClear || depthDp > 21.5) return col;
    float dRingDp = -depthDp - 3.0 * gRaw.y;
    if (dRingDp <= -18.15) return col;
    float ringOpacity = p.isControl ? 0.065 : (p.isLightRegular ? 0.05 : 0.06);
    float ringRadius  = 5.0;
    float ringStroke  = 4.0;
    float invR        = 0.70710678 / ringRadius;
    float ringBand    = clamp(liquidGaussianCdf(dRingDp * invR) - liquidGaussianCdf((dRingDp + ringStroke) * invR), 0.0, 1.0);
    float ringA       = ringBand * ringOpacity * str * smoothstep(0.55, 1.45, depthDp);
    return col * (1.0 - ringA);
}

// Dual-lobe rational key-fill highlight, Hermite bevel wall bias, and specular rim.
vec3 glassApplyKeyFillRim(vec3 col, vec2 localDp, vec2 gRaw, vec2 light, float depthDp, float aaDp,
                          float minDimDp, float luma, float str, GlassOpticalParams p,
                          vec3 neighborBleedRgb, float neighborBleedW, out float rimAmt) {
    rimAmt = 0.0;
    if (str <= 1e-4 || (depthDp > 9.5 && neighborBleedW <= 1e-4)) return col;

    float effRim  = clamp(rim, 0.0, 2.0) * str * (1.0 + hoverFactor * 0.16 + pressFactor * 0.24);
    float highKey = smoothstep(0.62, 0.92, clamp(luma, 0.0, 1.0));

    float dp           = dot(light, gRaw);
    float spreadCos    = p.isClear ? 0.24817545 : 0.25881606;
    float invSpreadDen = p.isClear ? 1.3300974 : 1.3491927;
    vec2  rawLobes     = clamp((vec2(dp, -dp) - vec2(spreadCos)) * invSpreadDen, 0.0, 1.0);
    vec2  curvLobes    = rawLobes / (vec2(1.0) + vec2(0.40) * (vec2(1.0) - rawLobes));
    float dirLit       = clamp(curvLobes.x + curvLobes.y, 0.0, 1.0);

    float unlitRaw = clamp(1.0 - dirLit * 1.45, 0.0, 1.0);
    if (depthDp > 0.55 && depthDp < 8.5 && unlitRaw > 1e-4) {
        float unlitFlank  = unlitRaw * sqrt(sqrt(unlitRaw));
        float troughRise  = smoothstep(0.55, 1.15, depthDp);
        float troughDecay = exp(-pow(max(depthDp - 1.20, 0.0) * 0.6451613, 1.30));
        float negH        = troughRise * troughDecay * unlitFlank * str;
        float negBias     = p.isControl ? -0.115 : (p.isClear ? -0.065 : -0.055);
        col = max(col * (1.0 + (negBias * negH) * (3.0 - 2.0 * clamp(col, 0.0, 1.0))), vec3(0.0));
    }

    float fwDp      = max(aaDp, 0.40);
    float rimW      = max(mix(0.98, 1.48, dirLit), fwDp * 1.45);
    float tRim      = clamp(depthDp / rimW, 0.0, 1.0);
    float innerEdge = 1.0 - smoothstep(rimW - fwDp * 0.85, rimW + fwDp * 0.65, depthDp);
    float bandFall  = mix(innerEdge, 1.0 - smoothstep(0.0, 1.0, tRim), 0.72);
    float razorLip  = bandFall * innerEdge;
    float shoulder  = 0.0;
    if (dirLit > 1e-4 && depthDp > 0.02) {
        shoulder = smoothstep(0.02, 0.35, depthDp)
                 * exp(-pow(max(depthDp - 0.50, 0.0) * 0.5128205, 1.35))
                 * pow(dirLit, 1.35) * 0.24;
        col = col * (1.0 + (0.30 * shoulder * str) * (3.0 - 2.0 * clamp(col, 0.0, 1.0)));
    }

    float flankRim = p.isControl ? 0.22 : (p.isClear ? 0.18 : 0.14);
    float rimMask  = razorLip * (flankRim + dirLit * (1.0 - flankRim)) + shoulder * 0.52;

    if (pointerActive > 0.5 && razorLip > 1e-4) {
        vec2  pdDp = localDp - pointerPos;
        float prDp = max(62.0, minDimDp * 0.82);
        rimMask   += exp(-dot(pdDp, pdDp) / (prDp * prDp)) * razorLip * 0.28;
    }

    vec3 rimCol = mix(liquidVibrantRim(col), vec3(1.0), p.isControl ? 0.64 : (p.isLightRegular ? 0.70 : 0.52));

    glassApplyNeighborDroplet(col, rimCol, rimMask, neighborBleedRgb, neighborBleedW,
                              depthDp, highKey, 1.35, 1.22);

    if (rimMask <= 1e-4) return col;

    float rimGain = p.isControl ? 0.96 : (p.isLightRegular ? 1.02 : (p.isClear ? 0.96 : 0.84));
    rimAmt        = clamp(rimMask * effRim * rimGain, 0.0, 0.95);
    vec3 lifted   = max(col, rimCol);
    return mix(col, lifted, rimAmt * 0.52) + rimCol * (rimAmt * 0.48) * (1.0 - clamp(col, 0.0, 1.0) * 0.30);
}

void main() {
    vec2  safeItem  = max(itemSize, vec2(1.0));
    vec2  safeGlass = max(glassSize, vec2(1.0));
    float pxScale   = max(dpr, 1.0);
    vec2  ext       = safeGlass * pxScale;
    if (ext.x < 1.0 || ext.y < 1.0) {
        discard;
    }

    vec2  itemDp          = qt_TexCoord0 * safeItem;
    vec2  localDp         = itemDp - vec2(pad);
    vec2  pos             = localDp * pxScale;
    vec4  r4              = (dot(radii, radii) > 1e-4) ? radii : vec4(radius);
    vec4  rPx             = r4 * pxScale;
    float continuousCurve = circularCorners > 0.5 ? 0.0 : 1.0;
    float minDimDp        = min(safeGlass.x, safeGlass.y);
    float sizeFrac        = clamp(minDimDp / 200.0, 0.14, 1.0);
    float effStrength     = flatMode > 0.5 ? 0.0 : (hasStrength > 0.5 ? clamp(strength, 0.0, 1.0) : 1.0);
    float effSat          = saturation > 1e-4 ? saturation : 1.22;

    GlassOpticalParams p = glassResolveParams(styleMode, minDimDp, effStrength);

    float sd;
    vec2  gRaw, g;
    liquidShapeSdf(ext, rPx, pos, continuousCurve, p.ovalization, sd, gRaw, g);

    // Exterior continuous-supercircle drop shadow (smoothly fades before quad boundary).
    float shAlpha = 0.0;
    if (shadowAmt > 0.001 && flatMode <= 0.5 && pad > 0.5 && sd > -2.0 * pxScale) {
        float shOffY   = shadowOffsetY > 1e-4 ? shadowOffsetY : clamp(pad * 0.25, 2.0, 6.0);
        float shSigma  = shadowSpread > 1e-4 ? shadowSpread : max(4.0, pad * 0.45);
        float sdSh;
        vec2  gShRaw, gSh;
        liquidShapeSdf(ext, rPx, pos - vec2(0.0, shOffY * pxScale), continuousCurve, 0.0, sdSh, gShRaw, gSh);
        float falloff  = exp(-0.5 * pow(max(sdSh, 0.0) / max(shSigma * pxScale, 1.0), 2.0));
        vec2  quadEdge = min(itemDp, safeItem - itemDp);
        float edgeFade = smoothstep(0.0, max(2.0, pad * 0.25), min(quadEdge.x, quadEdge.y));
        shAlpha        = clamp(falloff * edgeFade * shadowAmt * 0.45, 0.0, 0.85);
    }

    float aa        = max(max(fwidth(sd) * 0.75, (abs(gRaw.x) + abs(gRaw.y)) * 0.72), 0.80);
    float edgeAlpha = 1.0 - smoothstep(-aa, aa, sd);
    if (edgeAlpha <= 1e-4) {
        if (shAlpha <= 1e-4) {
            discard;
        }
        fragColor = vec4(0.0, 0.0, 0.0, shAlpha * qt_Opacity);
        return;
    }

    // Resolve default tint color and body alpha.
    bool  hasCustomTint = (tintColor.a > 1e-4 || dot(tintColor.rgb, tintColor.rgb) > 1e-4);
    vec3  effTintRgb    = hasCustomTint ? tintColor.rgb
                                        : (dark > 0.5 ? vec3(0.0902, 0.0902, 0.1020) : vec3(0.9686, 0.9686, 0.9765));
    float effBodyAlpha  = bodyOpacity > 1e-4
        ? clamp(bodyOpacity, 0.0, 1.0)
        : (tintColor.a > 1e-4 ? clamp(tintColor.a, 0.0, 1.0)
                              : (p.isClear ? 0.24 : (p.isControl ? 0.36 : (dark > 0.5 ? 0.82 : 0.86))));

    float depthDp = max(-sd, 0.0) / pxScale;
    float dSigned = -depthDp;
    bool  useBg   = (noBackdrop <= 0.5);
    vec2  light   = dot(lightDir, lightDir) > 1e-4
        ? normalize(lightDir)
        : (useBg ? kDefaultBackdropLight : kDefaultSelfLitLight);

    vec3  col;
    float luma;
    float bodyAlpha = effBodyAlpha;
    float rimAmt    = 0.0;

    if (useBg) {
        vec2 localUv  = localDp / safeGlass;
        vec2 uvSample = backdropFlipY > 0.5 ? vec2(localUv.x, 1.0 - localUv.y) : localUv;
        vec2 baseUV;
        if (backdropRect.z > 1e-4 && backdropRect.w > 1e-4) {
            baseUV = backdropRect.xy + uvSample * backdropRect.zw;
        } else {
            vec2 invSrc = 1.0 / max(srcSize, vec2(1.0));
            vec2 rawUv  = (itemDp + srcOffset) * invSrc;
            baseUV      = backdropFlipY > 0.5 ? vec2(rawUv.x, 1.0 - rawUv.y) : rawUv;
        }

        if (debug > 0.5) {
            vec4 dbgSample = textureLod(src, clamp(baseUV, 0.001, 0.999), 0.0);
            vec3 dbgRgb    = dbgSample.a < 0.01 ? vec3(1.0, 0.0, 1.0) : liquidUnpremul(dbgSample);
            float outA     = edgeAlpha * qt_Opacity;
            fragColor      = vec4(dbgRgb * outA, outA);
            return;
        }

        // Align screen-space UV derivatives to localDp axes (+x right, +y down) across OpenGL & Vulkan.
        vec2 dx    = dFdx(baseUV) * (dFdx(localDp.x) < 0.0 ? -1.0 : 1.0);
        vec2 dy    = dFdy(baseUV) * (dFdy(localDp.y) < 0.0 ? -1.0 : 1.0);
        vec2 uvPad = max(1.5 * (abs(dx) + abs(dy)), vec2(0.001));
        vec2 uvMin = uvPad;
        vec2 uvMax = vec2(1.0) - uvPad;

        float baseBlurPx = max(blurPx, 0.0) * pxScale;
        float earlyDp    = p.isRegular ? max(55.0 * sizeFrac + 1.0, 21.5)
                                       : max(max(p.innerHeightDp, p.outerHeightDp + 2.5), 21.5);

        if (effStrength <= 1e-4 || depthDp > earlyDp) {
            vec4 c = sampleBackdropBase(baseUV, dx, dy, uvMin, uvMax, baseBlurPx);
            col    = liquidApplyFaceMatrix(liquidUnpremul(c), effTintRgb, tintMix, effSat, p, luma);
            bodyAlpha = max(c.a, effBodyAlpha);
            float stateLift = hoverFactor * mix(0.03, 0.06, dark) + pressFactor * mix(0.05, 0.09, dark);
            col = clamp(col + vec3(stateLift), 0.0, 1.2);
            col = liquidApplyGrain(col, grain);
            float fgA  = clamp(bodyAlpha, 0.0, 1.0) * edgeAlpha;
            float outA = (fgA + shAlpha * (1.0 - fgA)) * qt_Opacity;
            fragColor  = vec4(max(col, vec3(0.0)) * (fgA * qt_Opacity), outA);
            return;
        }

        float sInDp       = liquidQc(depthDp, p.innerAmtDp, p.innerHeightDp);
        float sOutDp      = liquidQc(depthDp, p.outerAmtDp, p.outerHeightDp);
        vec4  blurDists   = vec4(p.innerAmtDp * 0.85, -p.innerHeightDp * 0.90, 0.0, 0.0);
        vec4  blurAlphas  = vec4(p.wallMinBlur, -(1.0 - p.wallMinBlur), 0.0, 0.0);
        float innerBlurPx = liquidBlurRadius4Stop(sInDp + dSigned, baseBlurPx, blurDists, blurAlphas);

        vec2  dispInPx = g * (sInDp * pxScale);
        float lensWall = clamp(1.0 - depthDp / max(p.innerHeightDp, 1.0), 0.0, 1.0);
        float effDisp  = p.isControl ? 0.0 : clamp(dispersion, 0.0, 0.5);
        float disperse = (effDisp > 1e-4 && lensWall > 1e-4) ? (effDisp * effStrength * pow(lensWall, 1.6)) : 0.0;
        vec3  innerRgb;
        float bgAlpha;
        bool  sampledBaseUV = false;

        if (abs(sInDp) < 0.05) {
            vec4 c        = sampleBackdropBase(baseUV, dx, dy, uvMin, uvMax, baseBlurPx);
            innerRgb      = liquidUnpremul(c);
            bgAlpha       = c.a;
            sampledBaseUV = true;
        } else if (disperse <= 1e-3 || dot(dispInPx, dispInPx) < 0.25) {
            vec2 uv  = baseUV + dispInPx.x * dx + dispInPx.y * dy;
            vec4 c   = sampleBackdropBase(uv, dx, dy, uvMin, uvMax, innerBlurPx);
            innerRgb = liquidUnpremul(c);
            bgAlpha  = c.a;
        } else {
            vec2  uvG    = baseUV + dispInPx.x * dx + dispInPx.y * dy;
            vec2  uvR    = baseUV + dispInPx.x * (1.0 - disperse) * dx + dispInPx.y * (1.0 - disperse) * dy;
            vec2  uvB    = baseUV + dispInPx.x * (1.0 + disperse) * dx + dispInPx.y * (1.0 + disperse) * dy;
            float chBlur = innerBlurPx * 0.78;
            vec4  s2     = sampleBackdropBase(uvG, dx, dy, uvMin, uvMax, innerBlurPx);
            vec4  s0     = sampleBackdropTap(uvR, uvMin, uvMax, chBlur);
            vec4  s4     = sampleBackdropTap(uvB, uvMin, uvMax, chBlur);
            innerRgb     = vec3(liquidUnpremul(s0).r, liquidUnpremul(s2).g, liquidUnpremul(s4).b);
            bgAlpha      = s2.a;
        }

        if (p.blurFillDarken > 1e-4 && !sampledBaseUV) {
            vec3 bfRgb = liquidUnpremul(sampleBackdropTap(baseUV, uvMin, uvMax, p.blurFillRadiusDp * pxScale));
            innerRgb   = mix(innerRgb, min(innerRgb, bfRgb), p.blurFillDarken * effStrength);
        }

        vec3 refracted = innerRgb;
        if (p.refOpacity > 1e-4 && depthDp < p.outerHeightDp + 2.5) {
            float refMix = clamp((dSigned - p.refDist0) / max(p.refDist1 - p.refDist0, 1e-4), 0.0, 1.0) * p.refOpacity * effStrength;
            if (refMix > 1e-3) {
                vec2  dispOutPx   = g * (sOutDp * pxScale);
                vec2  uvOut       = baseUV + dispOutPx.x * dx + dispOutPx.y * dy;
                float outerBlurPx = liquidBlurRadius4Stop(sOutDp + dSigned, baseBlurPx, blurDists, blurAlphas);
                vec4  cOut        = sampleBackdropTap(uvOut, uvMin, uvMax, outerBlurPx);
                refracted         = mix(innerRgb, liquidUnpremul(cOut), refMix);
            }
        }

        col = liquidApplyFaceMatrix(refracted, effTintRgb, tintMix, effSat, p, luma);

        if (p.isRegular) {
            float bleedH   = 55.0 * sizeFrac;
            float bleedAmt = liquidQc(depthDp, bleedH, bleedH);
            if (bleedAmt > 1e-3) {
                float bleedEnv  = bleedAmt / max(bleedH, 1.0);
                vec2  bleedPx   = g * (bleedAmt * pxScale);
                vec2  uvBleed   = baseUV + bleedPx.x * dx + bleedPx.y * dy;
                vec4  cBleed    = sampleBackdropTap(uvBleed, uvMin, uvMax, max(baseBlurPx * 1.8, 20.0 * pxScale));
                vec3  bleedRgb  = liquidYccComposite(liquidUnpremul(cBleed), 0.75, 0.125, 1.10, vec4(0.0));
                float faceLuma  = clamp(dot(col, vec3(0.2125, 0.7154, 0.0721)), 0.0, 1.0);
                float bleedTerm = dark > 0.5 ? (1.0 - faceLuma) : faceLuma;
                float bt2       = bleedTerm * bleedTerm;
                float bleedW    = (bt2 * bt2) * 0.24 * bleedEnv * effStrength;
                col             = mix(col, bleedRgb, clamp(bleedW, 0.0, 0.45));
            }
        }

        bodyAlpha = max(bgAlpha, effBodyAlpha);
        float stateLift = hoverFactor * mix(0.03, 0.06, dark) + pressFactor * mix(0.05, 0.09, dark);
        col = clamp(col + vec3(stateLift), 0.0, 1.2);

        vec3  neighborBleedRgb;
        float neighborBleedW;
        glassCollectNeighborBleed(localDp, gRaw, depthDp, luma, effStrength, neighborBleedRgb, neighborBleedW);

        col = glassApplyRingShadow(col, gRaw, depthDp, effStrength, p);
        col = glassApplyKeyFillRim(col, localDp, gRaw, light, depthDp, aa / pxScale, minDimDp, luma,
                                   effStrength, p, neighborBleedRgb, neighborBleedW, rimAmt);
    } else {
        col  = effTintRgb;
        luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
        float stateLift = hoverFactor * mix(0.04, 0.07, dark) + pressFactor * mix(0.06, 0.11, dark);
        float ptrGlow   = 0.0;
        if (pointerActive > 0.5 && hoverFactor > 1e-4) {
            vec2  pdDp = localDp - pointerPos;
            float prDp = max(minDimDp * 0.72, 28.0);
            ptrGlow    = exp(-dot(pdDp, pdDp) / (prDp * prDp)) * hoverFactor * mix(0.04, 0.065, dark);
        }
        col = clamp(col + vec3(stateLift + ptrGlow), 0.0, 1.0);

        if (effStrength > 1e-4 && depthDp <= 14.0) {
            vec3  neighborBleedRgb;
            float neighborBleedW;
            glassCollectNeighborBleed(localDp, gRaw, depthDp, luma, effStrength, neighborBleedRgb, neighborBleedW);
            col = glassApplySelfLitMeniscus(col, localDp, gRaw, light, depthDp, minDimDp, luma,
                                            effStrength, effSat, neighborBleedRgb, neighborBleedW, rimAmt);
        }
    }

    col = liquidApplyGrain(col, grain);

    float fgA  = clamp(max(bodyAlpha, rimAmt * 0.88), 0.0, 1.0) * edgeAlpha;
    float outA = (fgA + shAlpha * (1.0 - fgA)) * qt_Opacity;
    fragColor  = vec4(max(col, vec3(0.0)) * (fgA * qt_Opacity), outA);
}
