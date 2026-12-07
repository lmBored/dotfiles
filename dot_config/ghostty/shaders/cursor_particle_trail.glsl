/*─────────────────────────────────────────────────────────────────────────
 *  cursor_particle_trail.glsl  —  LUMINOUS Particle Trail Shader
 *    • Magnificent anime/movie-style glowing particles
 *    • HDR bloom with multi-layered radiant glow
 *    • Vivid color gradients with rainbow shimmer
 *    • Smooth physics-based motion with ethereal trails
 *    • True cinematic particle effects
 *────────────────────────────────────────────────────────────────────────*/


/* ───── Configuration ───────────────────────────────────────────────── */
const int PARTICLE_COUNT = 10;          /* More particles for fuller trail */
const float PARTICLE_LIFETIME = 0.8;    /* Longer persistence for glory    */
const float PARTICLE_SIZE_MIN = 0.006;  /* Larger minimum size             */
const float PARTICLE_SIZE_MAX = 0.018;  /* Larger maximum size             */
const float GLOW_INTENSITY = 2.5;       /* Enhanced bloom strength         */
const float GLOW_RADIUS = 0.055;        /* Wider glow spread               */
const float OUTER_GLOW_RADIUS = 0.012;   /* Massive outer bloom layer       */
const float PARTICLE_SPREAD = 0.02;    /* higher = converges from everywhere           */
const float SPARKLE_SPEED = 12.0;       /* Faster, more dynamic sparkles   */
const float COLOR_SHIFT_SPEED = 1.5;    /* Smooth rainbow rotation         */
const float TRAIL_DELAY = 0.03;        /* Tighter particle spacing        */
const float HDR_BOOST = 2.8;            /* HDR intensity multiplier        */
const float SATURATION_BOOST = 1.35;    /* Vivid color saturation          */


/* Enhanced Color Palette - Vivid HDR Gradients */
const vec3 COLOR_START = vec3(0.3, 0.85, 1.5);     /* Brilliant cyan     */
const vec3 COLOR_MID = vec3(1.2, 0.4, 1.8);        /* Radiant magenta    */
const vec3 COLOR_END = vec3(1.6, 0.7, 0.3);        /* Blazing orange     */
const vec3 CORE_WHITE = vec3(2.5, 2.3, 2.0);       /* HDR white core     */
const vec3 ACCENT_GOLD = vec3(1.8, 1.5, 0.6);      /* Golden sparkle     */
/* ─────────────────────────────────────────────────────────────────────── */


const float PI = 3.14159265359;
const float TAU = 6.28318530718;


/* ───── Utility Functions ─────────────────────────────────────────────── */


// PCG hash for randomness
uint pcg(uint v) {
    uint state = v * 747796405u + 2891336453u;
    uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}


float hash11(float p) {
    return float(pcg(uint(p * 1000.0))) / 4294967296.0;
}


float hash21(vec2 p) {
    return hash11(p.x * 12.9898 + p.y * 78.233);
}


// Pixel to NDC conversion
vec2 ndc(vec2 px, float isPos) {
    return (px * 2.0 - iResolution.xy * isPos) / iResolution.y;
}


// Smooth hermite interpolation
float smootherstep(float edge0, float edge1, float x) {
    x = clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0);
    return x * x * x * (x * (x * 6.0 - 15.0) + 10.0);
}


// Smooth value noise for organic motion
float valueNoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}


// Fractal Brownian Motion for turbulence
float fbm(vec2 p, float time) {
    float value = 0.0;
    float amplitude = 0.5;
    float frequency = 1.0;
    
    for (int i = 0; i < 4; i++) {
        vec2 animated = p * frequency + vec2(time * 0.3, time * 0.2) * frequency * 0.5;
        value += valueNoise(animated) * amplitude;
        amplitude *= 0.5;
        frequency *= 2.0;
    }
    
    return value;
}


// SDF for rectangle (cursor)
float sdBox(vec2 p, vec2 c, vec2 b) {
    vec2 d = abs(p - c) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}


// Enhanced multi-layer glow function
float glowMulti(float dist, float radius, float intensity) {
    // Sharp inner glow
    float innerGlow = pow(radius / (dist + radius * 0.5), intensity);
    // Soft outer bloom
    float outerGlow = pow(radius * 2.0 / (dist + radius * 2.0), intensity * 0.6);
    return innerGlow + outerGlow * 0.5;
}


// Anime-style star flare effect
float starFlare(vec2 dir, float time) {
    float angle = atan(dir.y, dir.x);
    float flare = 0.0;
    
    // 4-point cross flare
    for (int i = 0; i < 4; i++) {
        float a = float(i) * PI * 0.5 + time * 0.5;
        float line = abs(sin(angle * 2.0 - a));
        flare += pow(1.0 - line, 8.0) * 0.15;
    }
    
    return flare;
}


// Sample vivid color from cursor background
vec3 sampleFB(vec2 px) {
    return texture(iChannel0,
        clamp((px + 0.5) / iResolution.xy, vec2(0.0), vec2(1.0))).rgb;
}


float vividScore(vec3 c) {
    float vmax = max(max(c.r, c.g), c.b);
    float vmin = min(min(c.r, c.g), c.b);
    float sat = vmax > 0.0 ? (vmax - vmin) / vmax : 0.0;
    return sat * vmax;
}


vec3 rectColor(vec4 r) {
    vec2 TL = r.xy;
    vec2 TR = TL + vec2(r.z, 0.0);
    vec2 BL = TL - vec2(0.0, r.w);
    vec2 BR = TL + vec2(r.z, -r.w);


    vec3 c0 = sampleFB(TL + vec2(0.5, -0.5));
    vec3 c1 = sampleFB(TR + vec2(-0.5, -0.5));
    vec3 c2 = sampleFB(BL + vec2(0.5, 0.5));
    vec3 c3 = sampleFB(BR + vec2(-0.5, 0.5));


    vec3 best = c0;
    float scr = vividScore(c0);
    float s1 = vividScore(c1);
    if (s1 > scr) { best = c1; scr = s1; }
    float s2 = vividScore(c2);
    if (s2 > scr) { best = c2; scr = s2; }
    float s3 = vividScore(c3);
    if (s3 > scr) { best = c3; }
    
    return best;
}


// Enhanced saturation boost
vec3 boostSaturation(vec3 color, float boost) {
    float luminance = dot(color, vec3(0.299, 0.587, 0.114));
    return mix(vec3(luminance), color, boost);
}


/* ───── Particle System ──────────────────────────────────────────────── */


struct Particle {
    vec2 position;
    float size;
    float life;
    vec3 color;
    float sparkle;
    float energy;
};


Particle getParticle(int idx, vec2 curCenter, vec2 prvCenter, vec2 moveDir, float elapsed) {
    Particle p;
    
    float particleIdx = float(idx);
    float seed = float(idx) * 7.919 + iTimeCursorChange;
    
    // Time offset for trailing effect
    float timeOffset = particleIdx * TRAIL_DELAY;
    float particleAge = elapsed - timeOffset;
    
    // Life calculation with softer falloff
    p.life = 1.0 - smootherstep(0.0, PARTICLE_LIFETIME, particleAge);
    
    if (particleAge < 0.0 || p.life <= 0.0) {
        p.life = 0.0;
        p.position = vec2(0.0);
        p.size = 0.0;
        p.color = vec3(0.0);
        p.sparkle = 0.0;
        p.energy = 0.0;
        return p;
    }
    
    // Smooth position interpolation with slight lag
    float positionProgress = smootherstep(0.0, 1.0, min(particleAge / PARTICLE_LIFETIME, 1.0));
    vec2 spawnPos = mix(prvCenter, curCenter, positionProgress);
    
    // Enhanced organic motion with gentle sway
    float swayX = sin(iTime * 2.0 + particleIdx * 2.5) * PARTICLE_SPREAD;
    float swayY = cos(iTime * 1.8 + particleIdx * 3.1) * PARTICLE_SPREAD;
    float swayIntensity = p.life * p.life; // Stronger at birth
    
    // Add slight perpendicular drift
    vec2 perpDir = vec2(-moveDir.y, moveDir.x);
    float drift = (hash11(seed) - 0.5) * PARTICLE_SPREAD * 2.0;
    
    p.position = spawnPos + vec2(swayX, swayY) * swayIntensity + perpDir * drift * p.life;
    
    // Dynamic size with smooth pulsing
    float sizePulse = sin(p.life * PI) * 0.8 + 0.2;
    float sizeVariation = 0.7 + hash11(seed + 1.0) * 0.6;
    float breathe = sin(iTime * 3.0 + particleIdx) * 0.1 + 1.0;
    p.size = mix(PARTICLE_SIZE_MIN, PARTICLE_SIZE_MAX, sizePulse * sizeVariation) * breathe;
    
    // Vivid color gradient with HDR values
    float colorProgress = 1.0 - p.life;
    vec3 gradientColor;
    if (colorProgress < 0.33) {
        gradientColor = mix(COLOR_START, COLOR_MID, colorProgress * 3.0);
    } else if (colorProgress < 0.67) {
        gradientColor = mix(COLOR_MID, COLOR_END, (colorProgress - 0.33) * 3.0);
    } else {
        gradientColor = mix(COLOR_END, ACCENT_GOLD, (colorProgress - 0.67) * 3.0);
    }
    
    // Rainbow shimmer overlay
    float colorShift = iTime * COLOR_SHIFT_SPEED + particleIdx * 0.5;
    vec3 rainbow = vec3(
        sin(colorShift) * 0.5 + 0.5,
        sin(colorShift + TAU / 3.0) * 0.5 + 0.5,
        sin(colorShift + TAU * 2.0 / 3.0) * 0.5 + 0.5
    ) * 1.5; // HDR rainbow
    
    p.color = mix(gradientColor, rainbow, 0.25) * HDR_BOOST;
    p.color = boostSaturation(p.color, SATURATION_BOOST);
    
    // Enhanced sparkle with sharp peaks
    float sparklePhase = iTime * SPARKLE_SPEED + particleIdx * 3.7;
    p.sparkle = sin(sparklePhase) * 0.5 + 0.5;
    p.sparkle = pow(p.sparkle, 5.0); // Very sharp sparkle peaks
    
    // Energy field for extra glow bursts
    p.energy = sin(sparklePhase * 0.5) * 0.5 + 0.5;
    p.energy = smoothstep(0.3, 0.7, p.energy);
    
    return p;
}


/* ───── Main Shader ──────────────────────────────────────────────────── */


void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    // Base terminal buffer
    fragColor = texture(iChannel0, fragCoord / iResolution.xy);
    
    // Cursor data
    vec4 cur = iCurrentCursor;
    vec4 prv = iPreviousCursor;
    
    vec2 curCenter = cur.xy + vec2(cur.z * 0.5, -cur.w * 0.5);
    vec2 prvCenter = prv.xy + vec2(prv.z * 0.5, -prv.w * 0.5);
    
    vec2 curCenterN = ndc(curCenter, 1.0);
    vec2 prvCenterN = ndc(prvCenter, 1.0);
    
    vec2 P = ndc(fragCoord, 1.0);
    
    // Movement calculation
    vec2 dirN = curCenterN - prvCenterN;
    float moveDistN = length(dirN);
    vec2 moveDir = moveDistN > 0.001 ? normalize(dirN) : vec2(1.0, 0.0);
    
    float elapsed = iTime - iTimeCursorChange;
    
    // Sample cursor color
    vec3 cursorColor = rectColor(cur);
    
    // Accumulate particle effects with multiple layers
    vec3 particleCore = vec3(0.0);
    vec3 particleGlow = vec3(0.0);
    vec3 particleBloom = vec3(0.0);
    float totalAlpha = 0.0;
    
    // Show particles during movement or while alive
    if (moveDistN > 0.0005 || elapsed < PARTICLE_LIFETIME + TRAIL_DELAY * float(PARTICLE_COUNT)) {
        
        for (int i = 0; i < PARTICLE_COUNT; i++) {
            Particle particle = getParticle(i, curCenterN, prvCenterN, moveDir, elapsed);
            
            if (particle.life <= 0.0) continue;
            
            vec2 toParticle = P - particle.position;
            float dist = length(toParticle);
            vec2 dirToParticle = dist > 0.001 ? toParticle / dist : vec2(0.0);
            
            // Sharp particle core
            float particleCoreIntensity = smoothstep(particle.size * 1.5, particle.size * 0.2, dist);
            particleCoreIntensity = pow(particleCoreIntensity, 0.8);
            
            // Multi-layer glow system
            float innerGlow = glowMulti(dist, particle.size * 2.0, GLOW_INTENSITY);
            innerGlow *= smoothstep(GLOW_RADIUS, 0.0, dist);
            
            float outerBloom = pow(OUTER_GLOW_RADIUS / (dist + OUTER_GLOW_RADIUS), 2.5);
            outerBloom *= smoothstep(OUTER_GLOW_RADIUS, 0.0, dist);
            
            // Anime-style star flare
            float flare = starFlare(dirToParticle, iTime + float(i) * 0.5);
            flare *= smoothstep(particle.size * 8.0, particle.size, dist);
            flare *= particle.sparkle;
            
            // Dynamic brightness with sparkles and energy
            float brightness = 1.0 + particle.sparkle * 0.8 + particle.energy * 0.6;
            
            // Life-based fade with smooth falloff
            float alpha = pow(particle.life, 0.8); // Gentler fade
            
            // Color composition
            vec3 particleColor = particle.color * brightness;
            
            // Brilliant white-hot core
            float coreHeat = pow(particleCoreIntensity, 2.0);
            particleColor = mix(particleColor, CORE_WHITE, coreHeat * 0.9);
            
            // Add golden sparkle accent
            particleColor = mix(particleColor, ACCENT_GOLD * 2.0, particle.sparkle * coreHeat * 0.7);
            
            // Subtle cursor color tint
            particleColor = mix(particleColor, cursorColor * HDR_BOOST, 0.15);
            
            // Accumulate layers separately for better blending
            particleCore += particleColor * particleCoreIntensity * alpha * 1.5;
            particleGlow += particleColor * innerGlow * alpha * 1.2;
            particleBloom += particleColor * outerBloom * alpha * 0.8;
            particleGlow += particleColor * flare * alpha * 2.0; // Flares in glow layer
            
            totalAlpha += (particleCoreIntensity + innerGlow * 0.4 + outerBloom * 0.2) * alpha;
        }
    }
    
    // Composite with HDR additive blending
    vec3 outRGB = fragColor.rgb;
    
    // Add bloom layer first (soft, diffuse)
    outRGB += particleBloom * 0.7;
    
    // Add glow layer (medium intensity)
    outRGB += particleGlow * 1.1;
    
    // Add core layer last (sharp, bright)
    outRGB += particleCore * 1.4;
    
    // Blend with original using alpha
    outRGB = mix(fragColor.rgb, outRGB, clamp(totalAlpha * 0.8, 0.0, 1.0));
    
    // Enhanced saturation for vivid colors
    outRGB = boostSaturation(outRGB, 1.08);
    
    // Subtle contrast boost for pop
    outRGB = pow(outRGB, vec3(0.95));
    
    // Draw cursor on top
    vec2 halfPx = cur.zw * 0.5;
    vec2 centreN = curCenterN;
    vec2 halfN = ndc(halfPx, 0.0);
    float sdCursor = sdBox(P, centreN, halfN);
    
    float cursorCov = smoothstep(0.002, -0.001, sdCursor);
    outRGB = mix(outRGB, cursorColor, cursorCov);
    
    fragColor.rgb = outRGB;
}
