#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 tone;
    vec4 bounce;
    vec2 size;
    float gloss;
    float depth;
    float radius;
    float cut;
};

// room around the solid for its soft edge, as in Solid.qml
const float pad = 1.0;

// What a reflection sees, by its angle: 0 is the viewer, 90 straight up, 180 behind.
// x is a softbox above and a bit in front, y the dim ceiling around it.
vec2 studio(vec3 r) {
    float a = degrees(atan(-r.y, r.z));
    float box = smoothstep(46.0, 52.0, a) * (1.0 - smoothstep(84.0, 96.0, a));
    box *= mix(0.55, 1.0, smoothstep(46.0, 84.0, a));
    float side = 1.0 - smoothstep(0.35, 0.85, abs(r.x));
    float ceiling = smoothstep(5.0, 60.0, a) * (1.0 - smoothstep(110.0, 170.0, a));
    return vec2(box * side, ceiling);
}

// how steeply the surface falls away, d from the spine or the flat face at 0 to the edge at 1
float slope(float d) {
    return 0.72 * d + 3.0 * pow(smoothstep(0.88, 1.0, d), 1.5);
}

// linear light, and whether the solid covers p
vec4 shade(vec2 p) {
    vec2 s = size - 2.0 * pad;
    float r = min(radius, min(s.x, s.y) * 0.5);
    if (r <= 0.0 || (cut > 0.5 && p.y < 0.0)) return vec4(0.0);
    vec2 q = (p - clamp(p, vec2(r), max(vec2(r), s - r))) / r;
    if (cut > 0.5) q.y = max(q.y, 0.0);
    float d = length(q);
    if (d >= 1.0) return vec4(0.0);
    d = min(d, 0.995);

    // the flat face is not quite flat: it bends a little over its whole height
    float bend = 0.2 * (2.0 * p.y / s.y - 1.0) * (1.0 - min(1.0, 2.0 * r / s.y)) * (1.0 - d);
    vec3 n = normalize(vec3((d > 0.0 ? normalize(q) * slope(d) : vec2(0.0)) + vec2(0.0, bend), 1.0));
    vec3 ref = vec3(2.0 * n.z * n.xy, 2.0 * n.z * n.z - 1.0);
    vec3 base = pow(tone.rgb, vec3(2.2));
    vec3 tint = pow(bounce.rgb, vec3(2.2));
    vec3 lamp = mix(vec3(1.0), tint, 0.34);
    float wrap = clamp((dot(n, normalize(vec3(-0.12, -0.80, 0.70))) + 0.30) / 1.30, 0.0, 1.0);
    float fresnel = 0.04 + 0.96 * pow(1.0 - n.z, 5.0);
    vec2 light = studio(ref);

    vec3 c = base * mix(0.92, 0.12 + 1.50 * wrap * wrap, depth);
    // slightly clear, so it gathers light at the edge away from the lamp
    c += mix(base, tint, 0.35) * 0.5 * smoothstep(0.25, 1.0, n.y * 1.5) * (1.0 - smoothstep(0.90, 1.0, d));
    c += lamp * light.x * (0.34 + 0.6 * fresnel) * gloss;
    c += lamp * light.y * (0.010 + 0.30 * fresnel) * gloss;
    // the accent, thrown back from below
    c += tint * smoothstep(0.30, 0.90, ref.y) * (0.02 + 0.45 * fresnel) * 0.6 * gloss;
    return vec4(c, 1.0);
}

void main() {
    vec2 p = qt_TexCoord0 * size - pad;
    vec2 px = fwidth(p);
    vec2 s = size - 2.0 * pad;
    vec2 inside = min(p, s - p) - min(radius, min(s.x, s.y) * 0.5) - 1.0;
    vec4 sum = vec4(0.0);
    // the gloss at the rim is thinner than a pixel; the face and the straight stretches need fewer samples
    if (min(inside.x, inside.y) > 0.0) {
        sum = 32.0 * shade(p);
    } else if (inside.x > 0.0) {
        for (int y = 0; y < 8; y++) sum += 4.0 * shade(p + vec2(0.0, (float(y) + 0.5) / 8.0 - 0.5) * px);
    } else {
        for (int y = 0; y < 8; y++)
            for (int x = 0; x < 4; x++)
                sum += shade(p + (vec2((float(x) + 0.5) / 4.0, (float(y) + 0.5) / 8.0) - 0.5) * px);
    }
    if (sum.a <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }
    vec3 c = pow(sum.rgb / sum.a, vec3(1.0 / 2.2));
    // noise against banding
    c += (fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0;
    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * (sum.a / 32.0) * qt_Opacity;
}
