// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>

using namespace metal;

// For SwiftUI's `layerEffect`. Draws a round loupe of `radius` points at
// `center` that shows what lies around `focus`, `magnification` times bigger.
// `distortion` bulges the glass: the middle grows most and the rim least.
// A thin rim and a soft shadow make it glass, and `opacity` fades all of it.
// `bounds` is the frame of the layer. Colors come premultiplied by their alpha.
[[ stitchable ]] half4 MagnifierLoupeShaderLens(
    float2 position,
    SwiftUI::Layer layer,
    float4 bounds,
    float2 center,
    float2 focus,
    float radius,
    float magnification,
    float distortion,
    float opacity
) {
    half4 original = layer.sample(position);
    if (radius < 0.5 || opacity <= 0.0) {
        return original;
    }

    float2 offset = position - center;
    float distance = length(offset);

    // The shadow falls a little below the loupe and softens with its size.
    float blur = max(radius * 0.22, 4.0);
    float shadowDistance = length(offset - float2(0.0, radius * 0.08));
    float shadow = 0.28 * (1.0 - smoothstep(radius - blur * 0.5, radius + blur, shadowDistance));
    half4 outside = half4(0.0, 0.0, 0.0, shadow) + original * half(1.0 - shadow);

    // Toward the rim the glass reaches further for the same step, which
    // squeezes the edge of the picture and swells its middle.
    float edge = min(distance / radius, 1.0);
    float2 source = focus + offset / magnification * (1.0 + distortion * edge * edge);
    half4 lens = layer.sample(clamp(source, bounds.xy + 0.5, bounds.xy + bounds.zw - 0.5));

    // A faint light across the top of the glass, a bright rim and a dark hairline outside it.
    float sheen = 0.10 * (1.0 - smoothstep(-1.0, 0.1, offset.y / radius)) * (1.0 - edge * edge);
    lens = mix(lens, half4(1.0), half(sheen));
    float rim = smoothstep(radius - 3.5, radius - 2.0, distance);
    lens = mix(lens, half4(0.96, 0.97, 1.0, 1.0), half(0.85 * rim));
    float hairline = smoothstep(radius - 1.2, radius - 0.4, distance);
    lens = mix(lens, half4(0.0, 0.0, 0.0, 1.0), half(0.3 * hairline));

    float inside = 1.0 - smoothstep(radius - 0.5, radius + 0.5, distance);
    half4 loupe = mix(outside, lens, half(inside));
    return mix(original, loupe, half(opacity));
}
