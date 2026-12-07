/*─────────────────────────────────────────────────────────────────────────
 *  manga_slash.glsl  —  Manga-style slash cursor effect
 *    • Sharp dynamic slash lines following cursor movement
 *    • Speed lines emanating from slash direction
 *    • Vivid color sampling from cursor background
 *────────────────────────────────────────────────────────────────────────*/

/* ───── Tunables ─────────────────────────────────────────────────────── */
const float DURATION = 0.25;           /* slash animation duration (s)    */
const float SLASH_WIDTH = 0.008;       /* main slash line thickness       */
const float SLASH_TAPER = 0.6;         /* 0=no taper, 1=full taper        */
const float SPEED_LINE_COUNT = 5.0;    /* number of speed lines           */
const float SPEED_LINE_WIDTH = 0.002;  /* speed line thickness            */
const float SPEED_LINE_LENGTH = 0.15;  /* how far speed lines extend      */
const float GLOW_INTENSITY = 0.8;      /* slash glow brightness           */
const float EDGE_SOFT = 0.001;         /* anti-aliasing width             */
/* ─────────────────────────────────────────────────────────────────────── */

/* pixel → NDC (−1‥+1 across short axis, keeps aspect) */
vec2 ndc(vec2 px, float isPos) {
    return (px * 2.0 - iResolution.xy * isPos) / iResolution.y;
}

/* fast coverage for AA */
float cover(float sd) {
    return clamp(0.5 - sd / EDGE_SOFT, 0.0, 1.0);
}

/* cubic ease-out */
float ease(float t) {
    return 1.0 - pow(1.0 - t, 3.0);
}

/* SDF of axis-aligned box */
float sdBox(vec2 p, vec2 c, vec2 b) {
    vec2 d = abs(p - c) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

/* hash function for randomness */
float hash(float n) {
    return fract(sin(n) * 43758.5453);
}

/* framebuffer fetch with clamped coords */
vec3 sampleFB(vec2 px) {
    return texture(iChannel0,
        clamp((px + 0.5) / iResolution.xy,
            vec2(0.0), vec2(1.0))).rgb;
}

/* vividness score for RGB */
float vividScore(vec3 c) {
    float vmax = max(max(c.r, c.g), c.b);
    float vmin = min(min(c.r, c.g), c.b);
    float sat = vmax > 0.0 ? (vmax - vmin) / vmax : 0.0;
    return sat * vmax;
}

/* colour representative for a cursor rect: pick most vivid corner */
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

/* distance to a line segment */
float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}

const float DURATION_FADE = 0.25; // Gentle fade

/*─────────────────────────────────────────────────────────────────────────*/
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    /* 1. base terminal buffer */
    fragColor = texture(iChannel0, fragCoord / iResolution.xy);

    /* 2. cursor rects (pixels) */
    vec4 cur = iCurrentCursor;
    vec4 prv = iPreviousCursor;
    
    /* 3. calculate movement */
    vec2 curCenter = cur.xy + vec2(cur.z * 0.5, -cur.w * 0.5);
    vec2 prvCenter = prv.xy + vec2(prv.z * 0.5, -prv.w * 0.5);
    vec2 dirPx = curCenter - prvCenter;
    float moveDist = length(dirPx);
    
    /* convert to NDC */
    vec2 P = ndc(fragCoord, 1.0);
    vec2 curCenterN = ndc(curCenter, 1.0);
    vec2 prvCenterN = ndc(prvCenter, 1.0);
    vec2 dirN = curCenterN - prvCenterN;
    float moveDistN = length(dirN);
    
    /* 4. animation progress */
    float rawProg = clamp((iTime - iTimeCursorChange) / DURATION, 0.0, 1.0);
    float prog = ease(rawProg);
    
    /* 5. only draw slash if there's significant movement */
    if (moveDistN > 0.001 && rawProg < 1.0) {
        vec2 slashDir = normalize(dirN);
        vec2 slashPerp = vec2(-slashDir.y, slashDir.x);
        
        /* main slash line - starts at previous position, extends past current */
        float slashExtend = 0.05; // extend slash beyond cursor
        vec2 slashStart = prvCenterN - slashDir * slashExtend;
        vec2 slashEnd = curCenterN + slashDir * slashExtend;
        
        /* distance to main slash */
        float distToSlash = sdSegment(P, slashStart, slashEnd);
        
        /* calculate position along slash for tapering */
        vec2 slashVec = slashEnd - slashStart;
        float slashLen = length(slashVec);
        float tAlong = clamp(dot(P - slashStart, slashVec) / (slashLen * slashLen), 0.0, 1.0);
        
        /* taper the width based on position */
        float widthMult = mix(1.0, 1.0 - SLASH_TAPER * tAlong, tAlong);
        float effectiveWidth = SLASH_WIDTH * widthMult;
        
        /* main slash coverage */
        float slashCov = cover(distToSlash - effectiveWidth);
        
        /* glow around slash */
        float glowDist = distToSlash - effectiveWidth * 2.0;
        float glowCov = exp(-abs(glowDist) * 100.0) * GLOW_INTENSITY;
        
        /* fade based on animation progress */
        float fadeIn = smoothstep(0.0, 0.2, rawProg);
        float fadeOut = 1.0 - smoothstep(0.6, 1.0, rawProg);
        float visibility = fadeIn * fadeOut;
        
        slashCov *= visibility;
        glowCov *= visibility;
        
        /* speed lines */
        float speedLineIntensity = 0.0;
        float seed = iTimeCursorChange;
        
        for (float i = 0.0; i < SPEED_LINE_COUNT; i++) {
            /* random offset perpendicular to motion */
            float rnd = hash(seed + i);
            float perpOffset = (rnd - 0.5) * 0.08;
            vec2 lineOrigin = mix(prvCenterN, curCenterN, rnd * 0.7);
            lineOrigin += slashPerp * perpOffset;
            
            /* speed line extends backward from slash */
            float lineLen = SPEED_LINE_LENGTH * (0.5 + rnd * 0.5);
            vec2 lineStart = lineOrigin - slashDir * lineLen;
            vec2 lineEnd = lineOrigin;
            
            float distToLine = sdSegment(P, lineStart, lineEnd);
            float lineCov = cover(distToLine - SPEED_LINE_WIDTH);
            
            /* fade speed lines along their length */
            vec2 lineVec = lineEnd - lineStart;
            float lineLenSq = dot(lineVec, lineVec);
            float tLine = clamp(dot(P - lineStart, lineVec) / lineLenSq, 0.0, 1.0);
            lineCov *= (1.0 - tLine) * 0.6; // fade toward origin
            
            speedLineIntensity += lineCov;
        }
        
        speedLineIntensity *= visibility;
        
        /* sample colors */
        vec3 colStart = rectColor(prv);
        vec3 colEnd = rectColor(cur);
        vec3 slashColor = mix(colStart, colEnd, 0.5);
        
        /* enhance color for manga effect - make it pop */
        slashColor = pow(slashColor, vec3(0.8)) * 1.3;
        slashColor = clamp(slashColor, 0.0, 1.0);
        
        /* white core for manga slash */
        vec3 whiteCore = vec3(1.0);
        float coreIntensity = slashCov * smoothstep(0.5, 1.0, slashCov);
        
        /* composite */
        vec3 outRGB = fragColor.rgb;
        outRGB = mix(outRGB, slashColor, glowCov * 0.5);          /* glow */
        outRGB = mix(outRGB, slashColor, speedLineIntensity);     /* speed lines */
        outRGB = mix(outRGB, slashColor, slashCov * (1.0 - coreIntensity)); /* slash edge */
        outRGB = mix(outRGB, whiteCore, coreIntensity * 0.8);     /* white core */
        
        fragColor.rgb = outRGB;
    }
    
    /* 6. draw current cursor */
    vec2 halfPx = cur.zw * 0.5;
    vec2 centrePx = curCenter;
    vec2 centreN = ndc(centrePx, 1.0);
    vec2 halfN = ndc(halfPx, 0.0);
    float sdCursor = sdBox(P, centreN, halfN);
    
    float cursorCov = cover(sdCursor);
    vec3 cursorColor = rectColor(cur);
    
    fragColor.rgb = mix(fragColor.rgb, cursorColor, cursorCov);
}
