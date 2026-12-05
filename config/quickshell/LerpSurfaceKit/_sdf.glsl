float sdRoundedBox(vec2 p, vec2 halfExtents, float r) {
    float cr = clamp(r, 0.0, min(halfExtents.x, halfExtents.y));
    vec2 q = abs(p) - halfExtents + vec2(cr);
    return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - cr;
}
