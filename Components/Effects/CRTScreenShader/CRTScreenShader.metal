// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>

using namespace metal;

// The color of the view at a point, or nothing outside it, so the bleed at
// the edges does not drag the last color of the view along.
static half4 CRTScreenShaderSample(SwiftUI::Layer layer, float2 point, float2 bounds) {
    if (point.x < 0.0 || point.y < 0.0 || point.x > bounds.x || point.y > bounds.y) {
        return half4(0.0);
    }
    return layer.sample(point);
}

// For SwiftUI's `layerEffect`. Draws the view as an old cathode ray tube.
// `amount`, `curvature`, `scanlines` and `flicker` go from 0 to 1. With
// `sweeps` at 1 the effect covers the view from the top down as `amount`
// grows, behind a bright line, and at 0 it fades in everywhere at once.
// `bend` and `bleed` are the largest curvature and the color bleed in points,
// `softness` the height of the edge of the sweep, as a fraction of the view,
// and `bounds` the size of the view.
[[ stitchable ]] half4 CRTScreenShaderTube(
    float2 position,
    SwiftUI::Layer layer,
    float amount,
    float curvature,
    float scanlines,
    float flicker,
    float time,
    float sweeps,
    float bend,
    float bleed,
    float softness,
    float2 bounds
) {
    if (amount <= 0.0 || bounds.x <= 0.0 || bounds.y <= 0.0) {
        return layer.sample(position);
    }

    float2 uv = position / bounds;
    float front = amount * (1.0 + softness);
    float strength = sweeps > 0.5 ? clamp((front - uv.y) / softness, 0.0, 1.0) : amount;
    if (strength <= 0.0) {
        return layer.sample(position);
    }

    float k = bend * curvature * strength;
    float2 p = uv * 2.0 - 1.0;
    float2 warped = float2(p.x * (1.0 + k * p.y * p.y), p.y * (1.0 + k * p.x * p.x));
    float2 inset = (1.0 - abs(warped)) * bounds * 0.5;
    float inside = clamp(min(inset.x, inset.y), 0.0, 1.0);
    if (inside <= 0.0) {
        return half4(0.0);
    }

    float2 source = (warped + 1.0) * 0.5 * bounds;
    float2 spread = float2(bleed * strength, 0.0);
    half4 center = CRTScreenShaderSample(layer, source, bounds);
    half4 right = CRTScreenShaderSample(layer, source + spread, bounds);
    half4 left = CRTScreenShaderSample(layer, source - spread, bounds);
    half4 color = half4(mix(center.r, right.r, half(0.6)), center.g, mix(center.b, left.b, half(0.6)), center.a);

    float line = 0.5 + 0.5 * cos(source.y * 2.0 * M_PI_F / 3.0);
    float shade = 1.0 - 0.55 * scanlines * strength * (1.0 - line);

    int column = int(fmod(floor(position.x), 3.0));
    float3 grille = float3(0.72);
    grille[column] = 1.0;
    float3 mask = mix(float3(1.0), grille * 1.18, 0.4 * strength);

    float2 q = (warped + 1.0) * 0.5;
    float corner = pow(clamp(16.0 * q.x * q.y * (1.0 - q.x) * (1.0 - q.y), 0.0, 1.0), 0.3);
    float vignette = mix(1.0, corner, 0.75 * strength);

    float wave = flicker * strength;
    float noise = fract(sin(floor(time * 12.0) * 12.9898) * 43758.5453);
    float roll = fract(q.y - time * 0.16);
    float band = smoothstep(0.0, 0.08, roll) * (1.0 - smoothstep(0.08, 0.3, roll));
    float light = 1.0 - 0.05 * wave * noise + 0.1 * wave * band;

    color.rgb *= half3(mask * (shade * vignette * light));
    color.rgb += half(0.1 * wave * band * vignette) * color.a;

    if (sweeps > 0.5) {
        float edge = (uv.y - (front - softness * 0.5)) / 0.012;
        float glow = exp(-edge * edge) * 4.0 * amount * (1.0 - amount);
        color.rgb += half3(0.55, 1.0, 0.8) * half(glow * 0.7) * color.a;
    }

    return color * half(inside);
}
