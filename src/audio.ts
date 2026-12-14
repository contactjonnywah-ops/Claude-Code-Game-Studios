// Sound, made in Web Audio with no sample files: a quiet ambient drone, a sound for every
// scare, screams, barks and the witching-hour shift. Each recipe is a few oscillators and
// filtered noise bursts.

type Osc = OscillatorType;

export class Sound {
  private master: GainNode;
  private noiseBuf: AudioBuffer;
  private drone: { oscs: OscillatorNode[]; gain: GainNode } | null = null;
  muted = false;
  private ambientOn = true;

  constructor(private ctx: AudioContext, private volume = 0.8) {
    this.master = ctx.createGain();
    this.master.gain.value = volume;
    this.master.connect(ctx.destination);
    this.noiseBuf = ctx.createBuffer(1, ctx.sampleRate * 2, ctx.sampleRate);
    const d = this.noiseBuf.getChannelData(0);
    let seed = 1;
    for (let i = 0; i < d.length; i++) { seed = (seed * 16807) % 2147483647; d[i] = seed / 1073741823.5 - 1; }
  }

  get out(): AudioNode { return this.master; }

  setMuted(on: boolean): void {
    this.muted = on;
    this.master.gain.setTargetAtTime(on ? 0 : this.volume, this.ctx.currentTime, 0.05);
  }

  setVolume(v: number): void { this.volume = v; this.setMuted(this.muted); }

  /** Turns the ambient drone on or off (settings). */
  setAmbient(on: boolean, witching: boolean): void {
    this.ambientOn = on;
    this.ambient(witching);
  }

  /** A tone: frequency (and where it glides to), wave, start delay, length, volume. */
  tone(f: number, type: Osc, at: number, len: number, vol: number, to = f): void {
    const t0 = this.ctx.currentTime + at, o = this.ctx.createOscillator(), g = this.ctx.createGain();
    o.type = type; o.frequency.setValueAtTime(f, t0); o.frequency.exponentialRampToValueAtTime(Math.max(20, to), t0 + len);
    g.gain.setValueAtTime(0.0001, t0); g.gain.exponentialRampToValueAtTime(vol, t0 + Math.min(0.02, len / 4)); g.gain.exponentialRampToValueAtTime(0.0001, t0 + len);
    o.connect(g).connect(this.master); o.start(t0); o.stop(t0 + len + 0.05);
  }

  /** Filtered noise: a thud (lowpass), a hiss (bandpass), a whoosh (sweeping bandpass). */
  noise(at: number, len: number, vol: number, filter: BiquadFilterType, f: number, to = f, q = 1): void {
    const t0 = this.ctx.currentTime + at, src = this.ctx.createBufferSource(), bq = this.ctx.createBiquadFilter(), g = this.ctx.createGain();
    src.buffer = this.noiseBuf; src.loop = true;
    bq.type = filter; bq.Q.value = q; bq.frequency.setValueAtTime(f, t0); bq.frequency.exponentialRampToValueAtTime(Math.max(20, to), t0 + len);
    g.gain.setValueAtTime(0.0001, t0); g.gain.exponentialRampToValueAtTime(vol, t0 + Math.min(0.015, len / 4)); g.gain.exponentialRampToValueAtTime(0.0001, t0 + len);
    src.connect(bq).connect(g).connect(this.master); src.start(t0, Math.random()); src.stop(t0 + len + 0.05);
  }

  /** The sound of an ability, by id (data/abilities.json). */
  scare(id: string): void {
    const r: Record<string, () => void> = {
      flicker: () => { for (let i = 0; i < 6; i++) this.tone(120, 'square', i * 0.11, 0.06, 0.05); this.noise(0, 0.6, 0.04, 'bandpass', 3000); },
      knock: () => { for (const at of [0, 0.32, 0.64]) { this.noise(at, 0.14, 0.6, 'lowpass', 400, 120); this.tone(90, 'sine', at, 0.15, 0.4, 60); } },
      coldspot: () => { this.noise(0, 2.4, 0.18, 'bandpass', 600, 1400, 4); this.tone(1400, 'sine', 0.2, 2, 0.03, 1100); },
      nudge: () => this.noise(0, 0.5, 0.25, 'bandpass', 900, 500, 3),
      whisper: () => { this.noise(0, 0.9, 0.2, 'bandpass', 2400, 3200, 6); this.noise(1.0, 0.8, 0.15, 'bandpass', 2800, 2000, 6); },
      slam: () => { this.noise(0, 0.35, 0.9, 'lowpass', 900, 100); this.tone(70, 'sine', 0, 0.4, 0.6, 40); },
      appliance: () => { this.tone(60, 'sawtooth', 0, 2.5, 0.07); this.noise(0, 2.5, 0.08, 'highpass', 4000); },
      smell: () => { for (let i = 0; i < 5; i++) this.tone(110 - i * 8, 'sine', i * 0.3, 0.25, 0.15, 60); },
      throw: () => { this.noise(0, 0.5, 0.3, 'bandpass', 400, 2500, 2); this.noise(0.55, 0.3, 0.7, 'highpass', 1500); this.tone(1800, 'triangle', 0.55, 0.3, 0.1, 900); },
      telekinesis: () => { this.tone(110, 'sine', 0, 3.5, 0.15, 330); this.tone(113, 'sine', 0, 3.5, 0.12, 336); },
      telekinesis_power: () => { this.tone(55, 'sine', 0, 4, 0.25, 165); this.tone(57, 'sine', 0, 4, 0.2, 170); this.noise(0, 3, 0.06, 'bandpass', 300, 900, 2); },
      writing: () => { for (let i = 0; i < 7; i++) this.noise(i * 0.2, 0.15, 0.2, 'bandpass', 3500, 2500, 5); },
      touch: () => { this.tone(1800, 'sine', 0, 0.8, 0.06, 2400); this.noise(0, 0.6, 0.08, 'bandpass', 5000, 7000, 3); },
      apparition: () => { this.tone(330, 'sine', 0, 2.5, 0.22, 220); this.tone(495, 'triangle', 0.1, 2.3, 0.08, 330); this.noise(0, 2.5, 0.08, 'bandpass', 800, 400, 2); },
      illusion: () => { for (const f of [233, 247, 349, 370]) this.tone(f, 'triangle', 0, 2.5, 0.07, f * 0.9); },
      possess: () => { for (let i = 0; i < 8; i++) this.noise(i * 0.45, 0.35, 0.18, 'bandpass', 300 + (i % 3) * 120, 200, 8); },
      haunted: () => { this.scare('knock'); this.scare('slam'); this.scare('apparition'); this.scare('flicker'); this.scream(0.5); this.tone(55, 'sawtooth', 0, 4, 0.12, 40); },
      nightmare: () => { this.tone(65, 'sawtooth', 0, 3, 0.12, 45); for (const f of [311, 330]) this.tone(f, 'sine', 0.3, 2.5, 0.06, f * 0.8); },
    };
    r[id]?.();
  }

  /** A scream: high and falling, with a breathy edge. */
  scream(at = 0, high = 1): void {
    this.tone(900 * high, 'sawtooth', at, 0.9, 0.08, 500 * high);
    this.tone(1300 * high, 'sine', at, 0.9, 0.06, 700 * high);
    this.noise(at, 0.9, 0.1, 'bandpass', 2000, 1200, 2);
  }

  /** A gasp: a short intake of breath. */
  gasp(): void { this.noise(0, 0.35, 0.15, 'bandpass', 1200, 2600, 3); }

  bark(): void { for (const at of [0, 0.22]) { this.tone(420, 'sawtooth', at, 0.12, 0.12, 250); this.noise(at, 0.12, 0.2, 'bandpass', 900, 500, 2); } }

  /** The house at night: two detuned low tones that breathe; in the witching hour, lower and sourer. */
  ambient(witching: boolean): void {
    const t = this.ctx.currentTime;
    if (!this.drone) {
      const gain = this.ctx.createGain();
      gain.gain.value = 0;
      gain.connect(this.master);
      const lfo = this.ctx.createOscillator(), depth = this.ctx.createGain();
      lfo.frequency.value = 0.08; depth.gain.value = 0.02;
      lfo.connect(depth).connect(gain.gain); lfo.start();
      const oscs = [55, 55.7, 82.4].map(f => { const o = this.ctx.createOscillator(); o.type = 'sine'; o.frequency.value = f; o.connect(gain); o.start(); return o; });
      this.drone = { oscs, gain };
    }
    this.drone.gain.gain.setTargetAtTime(this.ambientOn ? 0.045 : 0, t, 1);
    const [a, b, c] = this.drone.oscs;
    a.frequency.setTargetAtTime(witching ? 49 : 55, t, 1.5);
    b.frequency.setTargetAtTime(witching ? 51.9 : 55.7, t, 1.5);
    c.frequency.setTargetAtTime(witching ? 69.3 : 82.4, t, 1.5);
  }
}
