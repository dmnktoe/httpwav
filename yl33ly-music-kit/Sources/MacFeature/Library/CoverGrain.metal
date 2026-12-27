#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float speck(float2 cell) {
    uint2 seed = uint2(int2(cell)) * uint2(1597334673u, 3812015801u);
    uint value = (seed.x ^ seed.y) * 1597334673u;
    value ^= value >> 16;
    value *= 2246822519u;
    value ^= value >> 13;
    return float(value) / 4294967295.0;
}

static float2 turned(float2 point, float angle) {
    return float2(point.x * cos(angle) - point.y * sin(angle), point.x * sin(angle) + point.y * cos(angle));
}

static float outline(float2 point, int layer, int form, float shift) {
    float depth = float(layer);
    switch (form) {
        case 0: {
            float2 middle = float2(-2.5 + 0.56 * depth - shift * 0.5, 0.75 + 0.42 * sin(depth * 2.3 + shift * 5.0));
            return length(point - middle) - (0.62 + 0.09 * depth);
        }
        case 1: {
            float drop = 1.5 * smoothstep(-0.9 - 0.25 * depth, -3.6, point.x);
            float crest = 0.08 + 0.19 * depth + 0.15 * sin(point.x * (1.5 - 0.12 * depth) + depth * 1.7 + shift * 6.0);
            return (crest + drop - point.y) * 0.85;
        }
        case 2:
            return (-2.55 - shift * 0.6 + 0.5 * depth - point.x - 0.42 * (point.y - 0.5)) * 0.92;
        default: {
            float2 petal = turned(point - float2(-0.55 - shift, 1.15), 1.15 - 0.42 * depth);
            petal.y += 0.72;
            return (length(petal / float2(0.4, 0.86)) - 1.0) * 0.42;
        }
    }
}

[[ stitchable ]] half4 coverGrain(
    float2 position, half4 color, float2 size, float form, float shift, float light, half4 tint
) {
    float grain = speck(floor(position)) - 0.5;
    float2 place = float2(position.x - size.x, position.y) / size.y;
    float gray = dot(float3(tint.rgb), float3(0.2126, 0.7152, 0.0722));
    float3 full = saturate(mix(float3(gray), float3(tint.rgb), 1.55));
    float3 low = mix(full * full * 0.3, mix(full, float3(1.0), 0.3), light);
    float3 high = mix(full * 0.86, mix(full, float3(1.0), 0.84), light);
    float3 shade = mix(float3(0.25), mix(full, float3(1.0), 0.15), light);

    float3 result = mix(low, high, mix(0.12, 0.55, light));
    for (int layer = 0; layer < 5; layer++) {
        float distance = outline(place, layer, int(form), shift);
        float cast = outline(place - float2(0.05, 0.09), layer, int(form), shift);
        float shadow = 1.0 - smoothstep(-0.06, 0.2, cast + grain * 0.05);
        result *= mix(float3(1.0), shade, shadow * mix(0.75, 0.55, light));

        float inside = saturate(0.5 - distance * size.y);
        float rounding = exp(min(distance, 0.0) * 4.2);
        float tone = 0.1 + 0.05 * float(layer) + 0.75 * rounding + grain * 0.12;
        result = mix(result, mix(low, high, saturate(tone)), inside);
    }

    float3 page = mix(float3(0.118), float3(1.0), light);
    float presence = smoothstep(0.22, 0.9, position.x / size.x + grain * 0.12) * smoothstep(300.0, 760.0, position.x);
    result = mix(page, result, presence) + grain * 0.035;
    return half4(half3(saturate(result)), 1.0h) * color.a;
}
