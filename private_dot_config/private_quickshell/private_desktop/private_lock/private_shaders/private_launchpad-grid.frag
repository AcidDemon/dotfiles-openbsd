#version 440

layout(location = 0) in vec2 qt_TexCoord0;

layout(location = 0) out vec4 fragColor;

// the launcher's app grid over the lock: one rounded cell per pitch, unfolding from the dock, three ripples
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pitch;
    float cell;
    float reveal;
    float lit;
    float spread;
    float fill;
    float line;
    vec2 size;
    vec2 center;
    // x, y, radius, amplitude
    vec4 r1;
    vec4 r2;
    vec4 r3;
    vec4 reach;
    vec4 c1;
    vec4 c2;
    vec4 c3;
    vec4 ink;
    vec4 accent;
    // x, y, width, height: cells fade out over these
    vec4 hole1;
    vec4 hole2;
    // the left zone, mirrored for the right one
    vec4 hole3;
};

float wave(vec2 c, vec4 r, float far) {
    if (r.w <= 0.0 || r.z <= 0.0) return 0.0;
    float d = distance(c, r.xy);
    return r.w * max(0.0, 1.0 - abs(d - r.z) / spread) * max(0.0, 1.0 - r.z / far);
}

float box(vec2 p, vec4 h) {
    vec2 q = abs(p - h.xy - h.zw * 0.5) - h.zw * 0.5;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 c = center + floor((p - center) / pitch + 0.5) * pitch;
    float d0 = distance(c, center);
    float shown = clamp((reveal - d0) / (cell * 3.0), 0.0, 1.0);
    // thins out toward the ends of the screen and around the dock and the power tiles
    float ends = 1.0 - smoothstep(0.3, 1.0, abs(c.x - size.x * 0.5) / (size.x * 0.5));
    float clear = smoothstep(0.0, pitch * 0.9, min(min(box(c, hole1), box(c, hole2)), min(box(c, hole3), box(vec2(size.x - c.x, c.y), hole3))));
    float keep = shown * ends * clear;
    if (keep <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    float w1 = wave(c, r1, reach.x);
    float w2 = wave(c, r2, reach.y);
    float w3 = wave(c, r3, reach.z);
    float front = lit * max(0.0, 1.0 - abs(reveal - cell * 1.5 - d0) / (cell * 2.5));
    float w = max(max(w1, w2), max(w3, front));
    vec4 hit = front >= max(w1, max(w2, w3)) ? accent : w1 >= w2 && w1 >= w3 ? c1 : w2 >= w3 ? c2 : c3;
    vec3 col = w > 0.02 ? hit.rgb : ink.rgb;

    float s = cell * (0.6 + 0.4 * shown + 0.16 * w);
    float rad = s * 0.28;
    vec2 q = abs(p - c) - s * 0.5 + rad;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rad;
    float outer = 1.0 - smoothstep(-0.6, 0.6, d);
    float inner = 1.0 - smoothstep(-1.6, -0.4, d);
    float a = (inner * (fill + 0.32 * w) + (outer - inner) * (line + 0.6 * w)) * keep;
    fragColor = vec4(col * a, a) * qt_Opacity;
}
