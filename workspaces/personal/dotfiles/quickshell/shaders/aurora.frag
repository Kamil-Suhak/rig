#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uTime;
    float uAspect;
    vec4 uBgTop;
    vec4 uBgBot;
    vec4 uViolet;
    vec4 uBlue;
    vec4 uCyan;
    vec4 uMint;
};

// Interleaved gradient noise for banding-free 8-bit output
float ign(vec2 p) {
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

void main() {
    vec2 uv = qt_TexCoord0;
    float t = uTime;

    // Deep midnight base (driven live from Theme.lockBgTop / Theme.lockBgBot)
    vec3 bgTop = uBgTop.rgb;
    vec3 bgBot = uBgBot.rgb;
    vec3 col = mix(bgTop, bgBot, uv.y);

    // Organic flowing wave bounds (traveling left -> right)
    float x = uv.x * uAspect * 0.7;
    float topWave = 0.16
        + 0.065 * sin(x * 2.4 - t * 0.85 + 0.4)
        + 0.032 * sin(x * 4.5 - t * 1.40 - 0.8);
    float botWave = 0.84
        + 0.062 * sin(x * 2.6 - t * 0.78 + 2.2)
        + 0.030 * sin(x * 4.8 - t * 1.30 + 0.9);

    // Crisp anti-aliased curtain edge
    float bandMask = smoothstep(topWave - 0.012, topWave + 0.012, uv.y)
                   * (1.0 - smoothstep(botWave - 0.012, botWave + 0.012, uv.y));

    // Flowing gradient inside the curtain (driven live from Theme.lock* uniforms)
    float flow = uv.x * 1.15 - t * 0.12 + 0.14 * sin(uv.y * 3.2 + t * 0.45);
    float p = fract(flow);

    vec3 cViolet = uViolet.rgb;
    vec3 cBlue   = uBlue.rgb;
    vec3 cCyan   = uCyan.rgb;
    vec3 cMint   = uMint.rgb;

    vec3 waveCol;
    if (p < 0.25) {
        waveCol = mix(cViolet, cBlue, smoothstep(0.0, 0.25, p));
    } else if (p < 0.50) {
        waveCol = mix(cBlue, cCyan, smoothstep(0.25, 0.50, p));
    } else if (p < 0.75) {
        waveCol = mix(cCyan, cMint, smoothstep(0.50, 0.75, p));
    } else {
        waveCol = mix(cMint, cViolet, smoothstep(0.75, 1.0, p));
    }

    // Subtle secondary dark veil along top & bottom
    float topVeil = 1.0 - 0.36 * (1.0 - smoothstep(topWave, topWave + 0.08, uv.y));
    float botVeil = 1.0 - 0.42 * smoothstep(botWave - 0.08, botWave, uv.y);

    // Soft center luminance lift behind the Arch emblem
    vec2 centered = (uv - 0.5) * vec2(uAspect, 1.0);
    float centerGlow = exp(-dot(centered, centered) * 3.8) * 0.12;

    col = mix(col, waveCol * topVeil * botVeil + centerGlow * cCyan, bandMask);

    // Sub-LSB dither to eliminate 8-bit banding completely
    col += (ign(gl_FragCoord.xy) - 0.5) / 255.0;

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * qt_Opacity;
}
