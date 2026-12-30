/**
 * A way to the speakers that rounds off what would clip when many impacts add up, and leaves the
 * rest alone. The same limiter as src/main.ts; not a compressor node, which swallows the first hit.
 */
export function softLimit(ac: AudioContext): AudioNode {
  const KNEE = 0.6, RANGE = 4; // levels up to KNEE pass unchanged; sums up to RANGE are rounded off
  const curve = Float32Array.from({ length: 8193 }, (_, i) => {
    const v = (i / 4096 - 1) * RANGE, over = Math.max(0, Math.abs(v) - KNEE);
    return Math.sign(v) * (Math.min(Math.abs(v), KNEE) + (1 - KNEE) * Math.tanh(over / (1 - KNEE)));
  });
  const shaper = new WaveShaperNode(ac, { curve }), into = new GainNode(ac, { gain: 1 / RANGE });
  into.connect(shaper).connect(ac.destination);
  return into;
}
