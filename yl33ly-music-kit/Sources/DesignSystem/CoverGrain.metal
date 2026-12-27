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

[[ stitchable ]] half4 coverGrain(
    float2 position, half4 color, float2 size, float scale, float drift, float light, float fromTop, half4 near, half4 far
) {
    float2 pixel = floor(position * scale);
    float grain = speck(pixel) - 0.5;
    float2 spot = fromTop > 0.5 ? float2(size.y - position.y, position.x) : position;
    float2 extent = fromTop > 0.5 ? size.yx : size;
    float unit = min(extent.x, extent.y);
    float2 place = float2(spot.x - extent.x, spot.y) / unit;
    float across = spot.x / extent.x;

    float bend = 0.34 * sin(place.y * 2.1 + place.x * 0.55 + drift) + 0.16 * sin(place.y * 3.4 - place.x * 1.1 + drift * 1.7);
    float flow = place.x + bend + grain * 0.22;
    float swell = 0.5 + 0.5 * sin(flow * 1.75 + drift * 2.3);
    float ripple = 0.5 + 0.5 * sin(flow * 3.1 - place.y * 1.3 + drift);

    float mingle = (speck(pixel + 713.0) - 0.5) * 0.45;
    float blend = smoothstep(0.22, 0.78, swell * 0.65 + smoothstep(0.35, 1.0, across) * 0.45 + mingle);
    float3 tint = mix(float3(far.rgb), float3(near.rgb), blend);
    float gray = dot(tint, float3(0.2126, 0.7152, 0.0722));
    float3 rich = saturate(mix(float3(gray), tint, 1.45));

    float glow = smoothstep(0.35, 1.0, swell * 0.6 + ripple * 0.4);
    float3 dark = mix(rich * 0.45, rich, glow);
    float headroom = 1.0 / max(max(rich.r, max(rich.g, rich.b)), 0.001);
    float3 bright = rich * min(mix(1.15, 1.75, glow), headroom);
    tint = mix(dark, bright, light);

    float fade = smoothstep(0.22, mix(0.95, 0.86, light), across + bend * 0.12);
    float strength = saturate(fade + grain * 0.5 * fade * (1.2 - fade));
    float dust = pow(speck(pixel + 311.0), 1.6) * light * 0.72;
    float3 paint = saturate(tint + grain * 0.07);
    paint = mix(paint, paint * paint * 0.7, dust);
    return half4(half3(paint), 1.0h) * half(strength) * color.a;
}
