// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>

using namespace metal;

constant float DitherShaderEffectBayer[16] = {
    0.0, 8.0, 2.0, 10.0,
    12.0, 4.0, 14.0, 6.0,
    3.0, 11.0, 1.0, 9.0,
    15.0, 7.0, 13.0, 5.0
};

// The threshold of the Bayer matrix for a cell, between 0 and 1, with the
// matrix slid by `offset` cells, which changes which dots are lit but not how many.
static float DitherShaderEffectThreshold(float2 cell, float2 offset) {
    float2 index = fmod(fmod(cell + offset, 4.0) + 4.0, 4.0);
    float rank = DitherShaderEffectBayer[int(index.y) * 4 + int(index.x)];
    return (rank + 0.5) / 16.0;
}

// For SwiftUI's `layerEffect`. Draws the view in square dots of `pixel` points
// through an ordered dither. With `oneBit` at 1, every dot is `dark` or
// `light` by its brightness; at 0, each of red, green and blue keeps `levels`
// steps. `amount` blends from the view as it is, at 0, to the dither, at 1.
// `offset` slides the matrix by whole dots, and `bounds` is the size of the view:
// a position outside it, in the margin `maxSampleOffset` adds, is left as it is.
[[ stitchable ]] half4 DitherShaderEffectQuantize(
    float2 position,
    SwiftUI::Layer layer,
    float amount,
    float pixel,
    float levels,
    float oneBit,
    half4 dark,
    half4 light,
    float2 offset,
    float2 bounds
) {
    half4 original = layer.sample(position);
    if (amount <= 0.0 || any(position < 0.0) || any(position >= bounds)) {
        return original;
    }

    float2 cell = floor(position / pixel);
    half4 source = layer.sample(min((cell + 0.5) * pixel, bounds - 0.5));
    float alpha = float(source.a);
    float3 color = alpha > 0.0 ? clamp(float3(source.rgb) / alpha, 0.0, 1.0) : float3(0.0);
    float threshold = DitherShaderEffectThreshold(cell, offset);

    half4 dithered;
    if (oneBit > 0.5) {
        float brightness = dot(color, float3(0.2126, 0.7152, 0.0722));
        dithered = (brightness >= threshold ? light : dark) * half(alpha);
    } else {
        float steps = levels - 1.0;
        float3 quantized = min(floor(color * steps + threshold) / steps, 1.0);
        dithered = half4(half3(quantized * alpha), half(alpha));
    }
    return mix(original, dithered, half(amount));
}
