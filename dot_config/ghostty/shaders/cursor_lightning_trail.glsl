// Lightning Cursor Trail Shader
// Creates 2-3 dynamic lightning bolt trails with branching electric rays
// Visual style: The Flash speed trail effect with jagged, organic lightning

// -- CONFIGURATION --
const int NUM_LIGHTNING_BOLTS = 3; // Number of parallel lightning rays
const float TRAIL_DURATION = 0.25; // Trail persistence in seconds (reduced for responsiveness)
const float FADE_START = 0.1; // When fade-out begins
const float MIN_VELOCITY = 0.5; // Minimum cursor movement to show trail (lowered threshold)
const float SHORT_TRAIL_THRESHOLD = 36; // Trail length below which we use flickering sparks instead

// Lightning visual properties
const float BOLT_THICKNESS = 0.004; // Core thickness (increased for density)
const float GLOW_RADIUS = 0.020; // Glow/bloom radius (increased for more glow)
const float BRANCH_FREQUENCY = 6.0; // How often branches appear (reduced for performance)
const float BRANCH_AMPLITUDE = 0.015; // Branch deviation strength (reduced)
const float JAGGED_FREQUENCY = 18.0; // Jaggedness of main bolt (reduced for performance)

// Flicker lightning properties (for short trails/typing)
const int NUM_FLICKER_BOLTS = 12; // Number of flickering lightning bolts
const float FLICKER_BOLT_LENGTH = 0.045; // Length of each flicker bolt
const float FLICKER_BOLT_THICKNESS = 0.003; // Thickness of flicker bolts
const float FLICKER_GLOW_RADIUS = 0.025; // Glow radius for flicker bolts
const float FLICKER_ANIMATION_SPEED = 150.0; // How fast bolts appear/disappear
const float FLICKER_ROTATION_SPEED = 2.0; // How fast the pattern rotates

// Continuous animation properties
const float FLICKER_SPEED = 12.0; // How fast lightning shifts and flickers
const float PATH_SHIFT_SPEED = 8.0; // Speed of path morphing
const float INTENSITY_FLICKER_SPEED = 15.0; // Speed of brightness flicker
const float TURBULENCE_SCALE = 3.5; // Scale of continuous turbulence

// Colors - Electric blue-white core with cyan glow
const vec3 CORE_COLOR = vec3(0.8, 0.95, 1.0); // Blue-white
const vec3 GLOW_COLOR = vec3(0.3, 0.6, 1.0); // Electric blue
const vec3 ACCENT_COLOR = vec3(0.5, 0.8, 1.0); // Cyan accent
const float TAU = 6.28318530718;

// -- UTILITY FUNCTIONS --

// PCG Random number generator for procedural variation
uint pcg(uint v) {
    uint state = v * 747796405u + 2891336453u;
    uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}

float hash11(float p) {
    return float(pcg(uint(p * 1000.0))) / 4294967296.0;
}

vec2 hash21(float p) {
    return vec2(pcg(uint(p * 1000.0)), pcg(uint(p * 1000.0 + 1.0))) / 4294967296.0;
}

float hash12(vec2 p) {
    return hash11(p.x * 12.9898 + p.y * 78.233);
}

// Smooth noise for continuous animation
float smoothNoise(float x) {
    float i = floor(x);
    float f = fract(x);
    float u = f * f * (3.0 - 2.0 * f);
    return mix(hash11(i), hash11(i + 1.0), u);
}

float smoothNoise2D(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    
    float a = hash12(i);
    float b = hash12(i + vec2(1.0, 0.0));
    float c = hash12(i + vec2(0.0, 1.0));
    float d = hash12(i + vec2(1.0, 1.0));
    
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Multi-octave noise for organic movement
float turbulence(vec2 p, float time) {
    float value = 0.0;
    float amplitude = 1.0;
    float frequency = 1.0;
    
    for (int i = 0; i < 3; i++) {
        vec2 animated = p * frequency + vec2(time * 0.5, time * 0.3) * frequency;
        value += smoothNoise2D(animated) * amplitude;
        amplitude *= 0.5;
        frequency *= 2.0;
    }
    
    return value;
}

// Normalize coordinates to -1 to 1 space
vec2 normalize_coords(vec2 value, float isPosition) {
    return (value * 2.0 - (iResolution.xy * isPosition)) / iResolution.y;
}

// Distance to line segment
float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}

// SDF for rectangle (cursor shape)
float getSdfRectangle(in vec2 p, in vec2 xy, in vec2 b) {
    vec2 d = abs(p - xy) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// Generate jagged lightning path using noise (optimized with continuous animation)
vec2 getLightningOffset(float t, float seed, float time) {
    // Continuous time-based animation phase
    float animPhase = time * FLICKER_SPEED + seed * 2.0;
    float pathMorph = time * PATH_SHIFT_SPEED;
    
    float base = t * JAGGED_FREQUENCY + seed * 1.37 + pathMorph;
    float sin1 = sin(base * TAU);
    float sin2 = sin((base + seed * 0.41) * TAU * 1.7);
    float saw = fract(base) * 2.0 - 1.0;
    float triangle = (abs(fract(base * 0.5 + 0.25) * 2.0 - 1.0) * 2.0) - 1.0;
    float jitter = hash11(floor(base * 7.0)) - 0.5;
    
    // Continuous turbulence for organic motion
    vec2 turbCoord = vec2(t * TURBULENCE_SCALE, seed);
    float turbulenceX = turbulence(turbCoord, time) - 0.5;
    float turbulenceY = turbulence(turbCoord + vec2(10.0, 20.0), time) - 0.5;
    
    // Branch animation with continuous flicker
    float branchPhase = t * BRANCH_FREQUENCY + seed * 2.3 + animPhase * 0.5;
    float branchPulse = sin(floor(branchPhase) * TAU * 0.5 + seed + animPhase);
    float branchBlend = smoothstep(0.15, 0.85, fract(branchPhase));
    float branchBurst = branchPulse * branchBlend;
    
    // Add continuous flicker to the jagged pattern
    float flicker = sin(t * 20.0 + animPhase) * 0.3 + sin(t * 35.0 + animPhase * 1.7) * 0.2;
    
    float lateral = (sin1 * 0.8 + sin2 * 0.55 + saw * 0.6 + triangle * 0.5 + jitter * 0.9 + branchBurst * 1.6 + turbulenceX * 1.2 + flicker);
    float along = (sin1 * 0.35 - sin2 * 0.18 + saw * 0.25 + jitter * 0.4 + turbulenceY * 0.6);
    
    // CRITICAL: Keep jitter strong throughout, only converge very close to cursor
    float converge = pow(1.0 - smoothstep(0.85, 1.0, t), 2.5); // Converge only in last 15%
    float taper = mix(0.85, 1.0, smoothstep(0.0, 0.2, t));
    lateral *= converge * taper;
    along *= converge * taper;
    
    vec2 offset;
    offset.x = lateral * BRANCH_AMPLITUDE * 1.9;
    offset.y = along * BRANCH_AMPLITUDE * 0.9;
    
    return offset;
}

// Draw a single lightning bolt with glow (optimized with continuous animation)
float drawLightningBolt(vec2 uv, vec2 start, vec2 end, float seed, float fadeStrength, float time) {
    vec2 dir = end - start;
    float totalLength = length(dir);
    
    if (totalLength < 0.001) return 0.0;
    
    vec2 dirNorm = dir / totalLength;
    vec2 perpDir = vec2(-dirNorm.y, dirNorm.x);
    
    float minDist = 1000.0;
    
    // Reduced segments for better performance (32 -> 16)
    const int SEGMENTS = 16;
    for (int i = 0; i < SEGMENTS; i++) {
        float t1 = float(i) / float(SEGMENTS);
        float t2 = float(i + 1) / float(SEGMENTS);
        
        // Get positions with lightning offset (now animated)
        vec2 offset1 = getLightningOffset(t1, seed, time);
        vec2 offset2 = getLightningOffset(t2, seed, time);
        
        vec2 p1 = start + dir * t1 + perpDir * offset1.x + dirNorm * offset1.y;
        vec2 p2 = start + dir * t2 + perpDir * offset2.x + dirNorm * offset2.y;
        
        float dist = sdSegment(uv, p1, p2);
        minDist = min(minDist, dist);
    }
    
    // Core lightning bolt with intensity flicker
    float intensityFlicker = sin(time * INTENSITY_FLICKER_SPEED + seed) * 0.15 + 
                             sin(time * INTENSITY_FLICKER_SPEED * 2.3 + seed * 1.5) * 0.1 + 0.85;
    intensityFlicker = clamp(intensityFlicker, 0.6, 1.0);
    
    float core = 1.0 - smoothstep(0.0, BOLT_THICKNESS, minDist);
    core *= intensityFlicker;
    
    // Enhanced glow for denser, brighter effect
    float glow = 1.0 - smoothstep(0.0, GLOW_RADIUS, minDist);
    glow = glow * glow * 0.8 * intensityFlicker; // Increased glow strength
    
    // Add inner glow layer for extra density
    float innerGlow = 1.0 - smoothstep(0.0, GLOW_RADIUS * 0.5, minDist);
    innerGlow = innerGlow * innerGlow * innerGlow * 0.6;
    
    // Combine with fade
    float result = (core + glow + innerGlow) * fadeStrength;
    return result;
}

// Draw flickering lightning bolts at cursor position (for short trails)
vec3 drawFlickeringLightning(vec2 uv, vec2 center, float fadeStrength, float time) {
    vec3 totalColor = vec3(0.0);
    
    for (int i = 0; i < NUM_FLICKER_BOLTS; i++) {
        float seed = float(i) * 234.567;
        
        // Calculate angle for this bolt
        float baseAngle = (float(i) / float(NUM_FLICKER_BOLTS)) * TAU;
        float rotationOffset = time * FLICKER_ROTATION_SPEED;
        float angleJitter = hash11(seed + floor(time * FLICKER_ANIMATION_SPEED)) * 0.4 - 0.2;
        float angle = baseAngle + rotationOffset + angleJitter;
        
        // Calculate bolt direction
        vec2 boltDir = vec2(cos(angle), sin(angle));
        
        // Flicker intensity - bolts appear and disappear
        float flickerPhase = time * FLICKER_ANIMATION_SPEED + seed;
        float flickerCycle = fract(flickerPhase);
        float intensity = smoothstep(0.0, 0.2, flickerCycle) * (1.0 - smoothstep(0.6, 1.0, flickerCycle));
        intensity *= 0.6 + hash11(floor(flickerPhase) + seed) * 0.4;
        
        if (intensity < 0.01) continue;
        
        // Calculate bolt length with variation
        float lengthVariation = 0.7 + hash11(seed + 100.0) * 0.6;
        float boltLength = FLICKER_BOLT_LENGTH * lengthVariation;
        
        // Start and end positions
        vec2 startPos = center;
        vec2 endPos = center + boltDir * boltLength;
        
        // Draw jagged lightning bolt
        vec2 perpDir = vec2(-boltDir.y, boltDir.x);
        float minDist = 1000.0;
        
        const int FLICKER_SEGMENTS = 8;
        for (int j = 0; j < FLICKER_SEGMENTS; j++) {
            float t1 = float(j) / float(FLICKER_SEGMENTS);
            float t2 = float(j + 1) / float(FLICKER_SEGMENTS);
            
            // Add jaggedness
            float jag1 = (hash11(seed + t1 * 10.0) - 0.5) * 0.02;
            float jag2 = (hash11(seed + t2 * 10.0) - 0.5) * 0.02;
            
            vec2 p1 = mix(startPos, endPos, t1) + perpDir * jag1;
            vec2 p2 = mix(startPos, endPos, t2) + perpDir * jag2;
            
            float dist = sdSegment(uv, p1, p2);
            minDist = min(minDist, dist);
        }
        
        // Calculate bolt intensity with flicker
        float timeFlicker = sin(time * INTENSITY_FLICKER_SPEED + seed * 5.0) * 0.2 + 0.8;
        
        // Core bolt
        float core = 1.0 - smoothstep(0.0, FLICKER_BOLT_THICKNESS, minDist);
        core *= intensity * timeFlicker;
        
        // Glow
        float glow = 1.0 - smoothstep(0.0, FLICKER_GLOW_RADIUS, minDist);
        glow = glow * glow * 0.7 * intensity * timeFlicker;
        
        // Inner glow
        float innerGlow = 1.0 - smoothstep(0.0, FLICKER_GLOW_RADIUS * 0.5, minDist);
        innerGlow = innerGlow * innerGlow * innerGlow * 0.5 * intensity;
        
        float boltIntensity = (core + glow + innerGlow) * fadeStrength;
        
        // Color mixing
        vec3 boltColor = mix(GLOW_COLOR, CORE_COLOR, boltIntensity * 1.5);
        boltColor = mix(boltColor, ACCENT_COLOR, boltIntensity * boltIntensity * 0.7);
        
        totalColor += boltColor * boltIntensity;
    }
    
    return totalColor;
}

// -- MAIN SHADER --
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    #if !defined(WEB)
    fragColor = texture(iChannel0, fragCoord.xy / iResolution.xy);
    #endif
    
    // Normalize coordinates
    vec2 uv = normalize_coords(fragCoord, 1.0);
    vec4 currentCursor = vec4(normalize_coords(iCurrentCursor.xy, 1.0), normalize_coords(iCurrentCursor.zw, 0.0));
    vec4 previousCursor = vec4(normalize_coords(iPreviousCursor.xy, 1.0), normalize_coords(iPreviousCursor.zw, 0.0));
    
    // Calculate cursor center for SDF, positioning, and hole punching
    vec2 offsetFactor = vec2(-0.5, 0.5);
    vec2 centerCC = currentCursor.xy - (currentCursor.zw * offsetFactor);
    vec2 centerCP = previousCursor.xy - (previousCursor.zw * offsetFactor);
    
    // Calculate cursor velocity and movement
    vec2 delta = centerCC - centerCP;
    float velocity = length(delta);
    float minVelocity = MIN_VELOCITY * normalize_coords(vec2(1.0, 1.0), 0.0).x;
    if (velocity < minVelocity) {
        return;
    }
    
    // Check if trail is too short (typing scenario)
    float normalizedTrailLength = velocity / normalize_coords(vec2(1.0, 1.0), 0.0).x;
    bool isShortTrail = normalizedTrailLength < SHORT_TRAIL_THRESHOLD;
    
    vec2 movementDir = velocity > 0.0 ? delta / velocity : vec2(1.0, 0.0);
    vec2 sideDir = vec2(-movementDir.y, movementDir.x);
    
    // Animation progress - NO DELAY, instant start
    float elapsed = iTime - iTimeCursorChange;
    
    // Skip if fully faded
    if (elapsed > TRAIL_DURATION) {
        return;
    }
    
    // Fade-out curve
    float fadeStrength = 1.0;
    if (elapsed > FADE_START) {
        fadeStrength = 1.0 - smoothstep(FADE_START, TRAIL_DURATION, elapsed);
    }
    fadeStrength = fadeStrength * fadeStrength; // Quadratic fade
    
    // Early exit if fade is negligible (performance optimization)
    if (fadeStrength < 0.01) {
        return;
    }
    
    // If trail is too short, use flickering lightning instead
    if (isShortTrail) {
        vec3 lightningColor = drawFlickeringLightning(uv, centerCC, fadeStrength, iTime);
        
        // Add lightning with additive blending
        float lightningAlpha = clamp(length(lightningColor) * 0.4, 0.0, 1.0);
        vec4 lightningEffect = vec4(lightningColor * 0.85, lightningAlpha);
        
        vec4 newColor = fragColor;
        newColor = mix(newColor, vec4(fragColor.rgb + lightningEffect.rgb, 1.0), lightningEffect.a);
        
        // Punch hole where cursor is
        float sdfCurrentCursor = getSdfRectangle(uv, centerCC, currentCursor.zw * 0.5);
        newColor = mix(newColor, fragColor, step(sdfCurrentCursor, 0.0));
        
        fragColor = newColor;
        return;
    }
    
    // Calculate bounding box for early rejection (only compute near cursor trail)
    float halfWidth = max(currentCursor.z, previousCursor.z) * 0.5;
    float halfHeight = max(currentCursor.w, previousCursor.w) * 0.5;
    vec2 margin = vec2(halfWidth, halfHeight) + vec2(GLOW_RADIUS + BRANCH_AMPLITUDE + 0.06);
    vec2 trailMin = min(centerCC, centerCP) - margin;
    vec2 trailMax = max(centerCC, centerCP) + margin;
    
    // Early exit if pixel is far from trail
    if (uv.x < trailMin.x || uv.x > trailMax.x || uv.y < trailMin.y || uv.y > trailMax.y) {
        return;
    }
    
    // Draw multiple lightning bolts
    vec3 lightningColor = vec3(0.0);
    float baseHalfWidth = max(currentCursor.z, previousCursor.z) * 0.5;
    float baseHalfHeight = max(currentCursor.w, previousCursor.w) * 0.5;
    baseHalfWidth = max(baseHalfWidth, 0.003);
    float backstepBase = clamp(velocity * 0.6, 0.06, 0.32);
    
    for (int i = 0; i < NUM_LIGHTNING_BOLTS; i++) {
        float seed = float(i) * 123.456;
        
        // Distribute bolts along the cursor's trailing edge (perpendicular to movement)
        float boltIndex = float(i) - (float(NUM_LIGHTNING_BOLTS) - 1.0) * 0.5;
        float normalizedPosition = boltIndex / max(1.0, float(NUM_LIGHTNING_BOLTS) - 1.0);
        
        // Start position: tighter spread for denser effect
        float startSpread = normalizedPosition * baseHalfHeight * 0.9; // Reduced from 1.8
        float startJitter = (hash11(seed + 0.5) - 0.5) * baseHalfHeight * 0.4;
        vec2 startPos = centerCP - movementDir * backstepBase;
        startPos += sideDir * (startSpread + startJitter);
        
        // End position: much tighter convergence at cursor
        float endSpread = normalizedPosition * baseHalfHeight * 0.5; // Reduced from 1.5
        float endJitter = (hash11(seed + 27.0) - 0.5) * baseHalfHeight * 0.15;
        vec2 endPos = centerCC + sideDir * (endSpread + endJitter);
        
        // Pass continuous time for animation
        float boltIntensity = drawLightningBolt(uv, startPos, endPos, seed, fadeStrength, iTime);
        
        // Add time-based intensity variation for each bolt
        float timeFlicker = sin(iTime * INTENSITY_FLICKER_SPEED * 0.7 + seed * 10.0) * 0.1 + 0.9;
        float intensityVariation = (0.85 + hash11(seed) * 0.15) * timeFlicker;
        boltIntensity *= intensityVariation;
        
        vec3 boltColor = mix(GLOW_COLOR, CORE_COLOR, boltIntensity * 1.8);
        boltColor = mix(boltColor, ACCENT_COLOR, boltIntensity * boltIntensity * boltIntensity);
        
        lightningColor += boltColor * boltIntensity;
    }
    
    // Calculate SDF for current cursor to punch hole
    float sdfCurrentCursor = getSdfRectangle(uv, centerCC, currentCursor.zw * 0.5);
    
    // Create lightning trail with proper alpha
    float lightningAlpha = clamp(length(lightningColor) * 0.5, 0.0, 1.0);
    vec4 lightningTrail = vec4(lightningColor * 0.8, lightningAlpha);
    
    // Blend lightning trail with scene
    vec4 newColor = fragColor;
    newColor = mix(newColor, vec4(fragColor.rgb + lightningTrail.rgb, 1.0), lightningTrail.a);
    
    // Punch hole where cursor is (cursor always on top)
    newColor = mix(newColor, fragColor, step(sdfCurrentCursor, 0.0));
    
    fragColor = newColor;
}