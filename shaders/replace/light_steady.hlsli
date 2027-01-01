#ifndef LARP_LIGHT_STEADY_INCLUDED
#define LARP_LIGHT_STEADY_INCLUDED

// Squeegeeta's own (LARP_STEADY_LIGHT), for the program that gathers the indirect light over the frames (34fb51b8a0312e82).
//
// The gathering before it gives each point a number of frames its light may be kept for (the low four bits of `gbufRoughTex`, whatever the name
// says). Near what moves, and all over the screen at speed, that is one or two: then a point shows this frame's few rays as they are, which are
// specks. In four frames saved in the game 10 to 50 % of the points of each kind of surface had two frames or fewer, the road round the tyres one.
// Keeping more frames there leaves the shadow of what moves behind it (simulated: 0.2 to 0.3 of the light against 0.08). So the frames stay the
// title's, and a point with few of them takes the mean of this frame's light round it instead: the grain falls to about a seventh in that
// simulation, with no trail.
//
// What is left comes in lumps wider than those 5 x 5 texels, and changes each frame (seen in the game: the edge of the shade under a ridden bike
// crawled). The shade of what the camera follows stays where it is on the screen while the ground runs by under it, so the last frame's light of the
// same place on the screen, not of the same ground, is right there. It is mixed in (`steady_still`) where the ground moves on the screen, where it is
// of the same kind and as far away, and as far as it agrees with this frame's: simulated, the flicker falls to a quarter and what does not stay
// with the camera (a car going by) leaves little.

/// From so many frames on a point's own light is used as it is.
static const float STEADY_FRAMES = 8.0f;

/// How much of the light round a point it takes, by the frames it has.
float steady_share(int frames) { return saturate((STEADY_FRAMES - (float)frames) / (STEADY_FRAMES - 2.0f)); }

/// The means of this frame's light (pressed) in the 5 x 5 texels round `pix`, of what is of its kind, in its plane and turned as it is:
/// the diffuse light, and that of reflections from the probes if `mirrored`.
void light_steady(int2 pix, int2 last, uint kind, float3 N, float depth, float far, bool mirrored, float exposure, float3 ownDiff, float3 ownSpec,
    out float3 diffMean, out float3 specMean, out float3 diffSpread, out float3 specSpread)
{
    // `far` less the depth is one over the distance but for a factor, and that runs evenly over a plane on the screen. Its slope each way: of the
    // two neighbours' the lesser, for the other may be across an edge.
    const float here = far - depth;
    const float right = (far - depthTex.Load(int3(min(pix + int2(1, 0), last), 0)).x) - here;
    const float left = here - (far - depthTex.Load(int3(max(pix - int2(1, 0), 0), 0)).x);
    const float below = (far - depthTex.Load(int3(min(pix + int2(0, 1), last), 0)).x) - here;
    const float above = here - (far - depthTex.Load(int3(max(pix - int2(0, 1), 0), 0)).x);
    const float2 slope = float2(abs(right) < abs(left) ? right : left, abs(below) < abs(above) ? below : above);
    const float scale = 30.0f / max(abs(here), 1.0e-12f);

    float4 diff = float4(ownDiff, 1.0f);
    float4 spec = float4(ownSpec, 1.0f);
    float3 diffSquares = ownDiff * ownDiff;
    float3 specSquares = ownSpec * ownSpec;
    for (int i = 0; i < 25; ++i)
    {
        const int2 off = int2(i % 5, i / 5) - 2;
        const int2 at = pix + off;
        if (i == 12 || any(at < 0) || any(at > last))
        {
            continue;
        }
        const float its = depthTex.Load(int3(at, 0)).x;
        float w = its != 0.0f ? 1.0f - saturate(scale * abs((far - its) - here - dot(slope, float2(off)))) : 0.0f;
        if (!(w > 0.0f))
        {
            continue;
        }
        const uint flags = gbufMatTex.Load(int3(at, 0)).y;
        const uint low = flags & 7u;
        const uint itsKind = (low & 3u) == 1u ? 1u : low == 2u ? 2u : (low == 3u || (flags & 64u) != 0u) ? 3u : 0u;
        if (itsKind != kind)
        {
            continue;
        }
        const uint3 n8 = uint3(255.0f * gbufNormTex.Load(int3(at, 0)).xyz);
        const uint n24 = n8.x | (n8.y << 8u) | (n8.z << 16u);
        const float3 itsN = decode_oct(mad(0.000488400517f, float2(n24 & 4095u, (n24 >> 12u) & 4095u), -1.0f));
        w *= saturate(4.0f * (dot(itsN, N) - 0.6f)) / (1.0f + 0.125f * (float)dot(off, off));
        if (!(w > 0.0f))
        {
            continue;
        }
        const float3 d = light_pressed(max(curDiffTex.Load(int3(at, 0)).xyz * exposure, 0.0f));
        diff += w * float4(d, 1.0f);
        diffSquares += w * d * d;
        if (mirrored && (giFlagsTex.Load(int3(at, 0)).y & 4u) != 0u)
        {
            const float3 s = light_pressed(max(curSpecTex.Load(int3(at, 0)).xyz * exposure, 0.0f));
            spec += w * float4(s, 1.0f);
            specSquares += w * s * s;
        }
    }
    diffMean = diff.xyz / diff.w;
    specMean = spec.xyz / spec.w;
    diffSpread = sqrt(max(diffSquares / diff.w - diffMean * diffMean, 0.0f));
    specSpread = sqrt(max(specSquares / spec.w - specMean * specMean, 0.0f));
}

/// How much of a place's light on the screen in the last frame is kept at most.
static const float STILL_KEPT = 5.0f / 6.0f;

/// `mean`, with the last frame's light `before` (pressed) of the same place on the screen as far as it agrees.
float3 steady_still(float3 mean, float3 spread, float3 before, float share)
{
    const float3 weights = float3(0.212500006f, 0.715399981f, 0.0720999986f);
    const float far = dot(abs(before - mean), weights) / max(dot(spread + 0.02f * mean, weights), 1.0e-9f);
    return mean + (clamp(before, mean - 1.5f * spread, mean + 1.5f * spread) - mean) * (share * STILL_KEPT * saturate(2.0f - far));
}

/// This frame's light at a point, `share` of it that round the point. `z`: how far the point is; `moved`: how many texels it moved on the screen.
void steady_mix(float share, float z, float moved, int2 pix, int2 last, uint kind, float3 N, float depth, float far, bool mirrored, float exposure, inout float3 diff,
    inout float3 spec)
{
    if (!(share > 0.0f))
    {
        return;
    }
    const float3 ownDiff = light_pressed(max(diff, 0.0f));
    const float3 ownSpec = light_pressed(max(spec, 0.0f));
    float3 diffMean, specMean, diffSpread, specSpread;
    light_steady(pix, last, kind, N, depth, far, mirrored, exposure, ownDiff, ownSpec, diffMean, specMean, diffSpread, specSpread);
    const float still = saturate((moved - 1.0f) / 3.0f);
    if (still > 0.0f)
    {
        // (Below zero: the reflections there are the probes', as the program notes it.)
        const float before = prevDepthTex.Load(int3(pix, 0)).x;
        if (before != 0.0f && abs(abs(before) - z) < 0.05f * z && (asuint(prevMetaTex.Load(int3(pix, 0)).x) >> 6u) == kind)
        {
            const float lit = asfloat(prevExpBuf.Load(srv_bias(2u)));
            diffMean = steady_still(diffMean, diffSpread, light_pressed(max(prevDiffTex.Load(int3(pix, 0)).xyz * lit, 0.0f)), still);
            if (mirrored && before < 0.0f)
            {
                specMean = steady_still(specMean, specSpread, light_pressed(max(prevSpecTex.Load(int3(pix, 0)).xyz * lit, 0.0f)), still);
            }
        }
    }
    diff = light_released(lerp(ownDiff, diffMean, share));
    spec = light_released(lerp(ownSpec, specMean, share));
}

#endif
