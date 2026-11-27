// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>

using namespace metal;

// How much of each of the three colors a value of the field takes: three bumps
// a third of a turn apart, so the field passes from one color to the next.
static float3 PlasmaShaderBackgroundWeights(float value) {
    float3 bumps = 0.5 + 0.5 * cos(value - float3(0.0, 2.0943951, 4.1887902));
    bumps *= bumps * bumps;
    return bumps / (bumps.x + bumps.y + bumps.z);
}

// For SwiftUI's `colorEffect`. Paints a plasma of three colors whose swirls are
// about `blob` points wide. `phase` is an angle from 0 to 2π: every term moves
// with a whole multiple of it, so the flow loops without a seam.
[[ stitchable ]] half4 PlasmaShaderBackgroundField(
    float2 position,
    half4 color,
    float blob,
    float phase,
    half4 first,
    half4 second,
    half4 third
) {
    float2 point = position * 2.4 / max(blob, 1.0);
    float t = phase;

    // Two rounds of domain warping bend straight waves into slow, curling swirls.
    float2 warped = point + 0.7 * float2(sin(point.y * 0.9 + t + 1.3), sin(point.x * 0.8 - 2.0 * t + 0.4));
    warped += 0.5 * float2(cos(warped.y * 1.2 - t + 2.1), cos(warped.x * 1.1 + t));

    float2 orbit = float2(cos(t), sin(2.0 * t)) * 1.6;
    float value = sin(warped.x + t)
        + sin(warped.y * 0.9 - 2.0 * t)
        + sin((warped.x + warped.y) * 0.7 + t)
        + sin(length(warped * float2(0.6, 0.8) + orbit) * 1.3 - t);

    float3 weights = PlasmaShaderBackgroundWeights(value * 1.3 + t);
    float3 mixed = weights.x * float3(first.rgb) + weights.y * float3(second.rgb) + weights.z * float3(third.rgb);
    float shade = 0.88 + 0.12 * sin(value * 1.7 - t);

    return half4(half3(mixed * shade), 1.0h) * color.a;
}
