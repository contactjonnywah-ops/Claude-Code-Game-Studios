// Sound in Web Audio: a quiet ambient drone, a sound bed for each house (data/ambience.json),
// footsteps, a sting as fright climbs, a sound for every scare, screams, barks and the
// witching-hour shift. Recorded effects (data/sfx.json, CC0 from Freesound) play where one is
// loaded; everything else, and anything not decoded yet, is a recipe of oscillators and filtered
// noise bursts.

type Osc = OscillatorType;

/** A house's night-time bed: looping filtered noise layers and occasional events. */
export interface BedDef {
  layers: { filter: BiquadFilterType; f: number; q: number; vol: number; lfo?: number; depth?: number }[];
  events: { sound: string; every: number }[];
}

/** Picks a take at random (r in [0,1)), never the one played last when there is another. */
export function nextTake(takes: string[], last: string | undefined, r: number): string {
  const pool = takes.length > 1 ? takes.filter(t => t !== last) : takes;
  return pool[Math.min(pool.length - 1, Math.floor(r * pool.length))];
}

export class Sound {
  private master: GainNode;
  /** Mixer buses under the master: scares, footsteps and stings; the drone and the house's bed. */
  private fx: GainNode;
  private amb: GainNode;
  private ambLevel = 1;
  private ducked = false;
  private noiseBuf: AudioBuffer;
  private drone: { oscs: OscillatorNode[]; gain: GainNode } | null = null;
  muted = false;
  private ambientOn = true;
  private bed: { def: BedDef; gain: GainNode } | null = null;
  /** How many of each kind have played (footsteps by surface, events, stings), for tests. */
  readonly played: Record<string, number> = {};
  private count(k: string): void { this.played[k] = (this.played[k] ?? 0) + 1; }
  /** Decoded recordings by key (data/sfx.json), and each key's volume. */
  private samples = new Map<string, AudioBuffer>();
  private gains: Record<string, number> = {};

  /** Decodes the recordings (key -> url) in the background; until each is ready, its recipe plays. */
  loadSamples(urls: Record<string, string>, gains: Record<string, number>): void {
    this.gains = gains;
    for (const [key, url] of Object.entries(urls)) {
      void fetch(url).then(r => r.arrayBuffer()).then(b => this.ctx.decodeAudioData(b))
        .then(buf => { this.samples.set(key, buf); }).catch(() => { /* the recipe instead */ });
    }
  }
  /** The take each key played last, so the next one differs. */
  private lastTake = new Map<string, string>();
  /** How many recordings are ready (tests). */
  get samplesReady(): number { return this.samples.size; }

  /**
   * Plays the recording for key (or one of its -2 to -9 takes, at random, never the last one twice running) if one is decoded: after at seconds,
   * at vol (times its data gain), pitched by rate, on the effects or ambience bus. False if none.
   */
  sample(key: string, o: { at?: number; vol?: number; rate?: number; bus?: 'fx' | 'amb' } = {}): boolean {
    const takes = [key, ...Array.from({ length: 8 }, (_, i) => `${key}-${i + 2}`)].filter(k => this.samples.has(k));
    if (!takes.length) return false;
    const pick = nextTake(takes, this.lastTake.get(key), Math.random());
    this.lastTake.set(key, pick);
    this.count(`take:${pick}`);
    const src = this.ctx.createBufferSource(), g = this.ctx.createGain();
    src.buffer = this.samples.get(pick)!;
    src.playbackRate.value = (o.rate ?? 1) * (0.96 + Math.random() * 0.08); // a little variety each time
    g.gain.value = (o.vol ?? 1) * (this.gains[pick] ?? this.gains[key] ?? 1);
    src.connect(g).connect(o.bus === 'amb' ? this.amb : this.fx);
    src.start(this.ctx.currentTime + (o.at ?? 0));
    this.count(`sample:${key}`);
    return true;
  }

  constructor(private ctx: AudioContext, private volume = 0.8) {
    this.master = ctx.createGain();
    this.master.gain.value = volume;
    this.master.connect(ctx.destination);
    this.fx = ctx.createGain(); this.fx.connect(this.master);
    this.amb = ctx.createGain(); this.amb.connect(this.master);
    this.noiseBuf = ctx.createBuffer(1, ctx.sampleRate * 2, ctx.sampleRate);
    const d = this.noiseBuf.getChannelData(0);
    let seed = 1;
    for (let i = 0; i < d.length; i++) { seed = (seed * 16807) % 2147483647; d[i] = seed / 1073741823.5 - 1; }
  }

  /** Where one-off effects play (the effects bus). */
  get out(): AudioNode { return this.fx; }

  setMuted(on: boolean): void {
    this.muted = on;
    this.master.gain.setTargetAtTime(on ? 0 : this.volume, this.ctx.currentTime, 0.05);
  }

  setVolume(v: number): void { this.volume = v; this.setMuted(this.muted); }

  /** Mixer levels (0-1) for effects and ambience, and how far ambience dips under a voice. */
  setLevels(effects: number, ambience: number, duck = this.duckTo): void {
    this.duckTo = duck;
    this.fx.gain.setTargetAtTime(effects, this.ctx.currentTime, 0.05);
    this.ambLevel = ambience;
    this.applyDuck();
  }
  private duckTo = 0.35;
  /** Dips the ambience while a recorded voice speaks (call every frame; only changes on a switch). */
  duck(on: boolean): void { if (on !== this.ducked) { this.ducked = on; this.applyDuck(); } }
  get isDucked(): boolean { return this.ducked; }
  private applyDuck(): void { this.amb.gain.setTargetAtTime(this.ambLevel * (this.ducked ? this.duckTo : 1), this.ctx.currentTime, this.ducked ? 0.15 : 0.6); }

  /** Turns the ambient drone and the house's bed on or off (settings). */
  setAmbient(on: boolean, witching: boolean): void {
    this.ambientOn = on;
    this.ambient(witching);
    this.bed?.gain.gain.setTargetAtTime(on ? 1 : 0, this.ctx.currentTime, 0.5);
  }

  /** Starts the house's sound bed (once): its layers loop under everything else. */
  setBed(def: BedDef): void {
    if (this.bed) return;
    const gain = this.ctx.createGain();
    gain.gain.value = this.ambientOn ? 1 : 0;
    gain.connect(this.amb);
    for (const l of def.layers) {
      const src = this.ctx.createBufferSource(), bq = this.ctx.createBiquadFilter(), g = this.ctx.createGain();
      src.buffer = this.noiseBuf; src.loop = true;
      bq.type = l.filter; bq.frequency.value = l.f; bq.Q.value = l.q;
      g.gain.value = l.vol;
      if (l.lfo) { // a slow swell: waves, gusts, traffic
        const lfo = this.ctx.createOscillator(), depth = this.ctx.createGain();
        lfo.frequency.value = l.lfo; depth.gain.value = l.depth ?? l.vol / 2;
        lfo.connect(depth).connect(g.gain); lfo.start();
      }
      src.connect(bq).connect(g).connect(gain); src.start(0, Math.random() * 2);
    }
    this.bed = { def, gain };
    this.count(`bed:${def.layers.length}`);
  }

  /** Each game step: now and then, one of the bed's events (a gull, a passing car, a creak). */
  tick(dt: number): void {
    if (!this.bed || !this.ambientOn || this.muted) return;
    for (const e of this.bed.def.events) if (Math.random() < dt / e.every) this.event(e.sound);
  }

  /** A distant background event, quieter than any scare. */
  event(id: string): void {
    if (this.sample(`event/${id}`, { bus: 'amb' })) { this.count(`event:${id}`); return; }
    const r: Record<string, () => void> = {
      car: () => this.noise(0, 3.5, 0.05, 'lowpass', 200, 900, 1),
      creak: () => { const f = 90 + Math.random() * 60; this.tone(f, 'sawtooth', 0, 0.7, 0.012, f * 1.4); this.noise(0, 0.6, 0.02, 'bandpass', 700, 1100, 6); },
      dog: () => { for (const at of [0, 0.3]) this.tone(380, 'sawtooth', at, 0.1, 0.015, 260); },
      owl: () => { this.tone(392, 'sine', 0, 0.35, 0.03, 370); this.tone(370, 'sine', 0.55, 0.6, 0.03, 330); },
      gust: () => this.noise(0, 3, 0.05, 'bandpass', 300, 1200, 2),
      gull: () => { for (const at of [0, 0.25, 0.5]) this.tone(1400, 'triangle', at, 0.2, 0.02, 900); },
      drip: () => this.tone(1800 + Math.random() * 600, 'sine', 0, 0.08, 0.03, 900),
      lap: () => this.noise(0, 1.2, 0.04, 'lowpass', 400, 200, 1),
      duck: () => { for (const at of [0, 0.18, 0.36]) this.noise(at, 0.12, 0.03, 'bandpass', 1100, 800, 8); },
      siren: () => { for (let i = 0; i < 4; i++) this.tone(i % 2 ? 660 : 880, 'sine', i * 0.6, 0.6, 0.008); },
      hum: () => this.tone(50, 'sawtooth', 0, 4, 0.01, 50),
      chain: () => { for (let i = 0; i < 5; i++) this.noise(i * 0.12, 0.1, 0.03, 'bandpass', 3000 + i * 300, 2500, 12); },
    };
    if (r[id]) { r[id](); this.count(`event:${id}`); }
  }

  /** A footstep: wood thuds, tile clicks, carpet pads; running is harder. vol is already scaled by distance. */
  step(surface: string, vol: number, running: boolean): void {
    this.count(`step:${surface}${running ? ':run' : ''}`);
    const v = vol * (running ? 1.5 : 1);
    if (surface === 'tile') { this.noise(0, 0.07, v, 'bandpass', 2600, 1800, 3); this.tone(180, 'sine', 0, 0.05, v * 0.4, 120); }
    else if (surface === 'carpet') this.noise(0, 0.12, v * 0.6, 'lowpass', 350, 150, 1);
    else { this.noise(0, 0.1, v, 'lowpass', 700, 200, 1); this.tone(110, 'sine', 0, 0.09, v * 0.5, 70); }
  }

  /** A short chord as a victim's fright reaches a new state: darker and fuller the deeper it goes. */
  sting(freqs: readonly number[]): void {
    this.count(`sting:${freqs.length}`);
    freqs.forEach((f, i) => { this.tone(f, 'triangle', i * 0.04, 1.6, 0.05, f * 0.98); this.tone(f / 2, 'sine', i * 0.04, 1.8, 0.03); });
  }

  /** A tone: frequency (and where it glides to), wave, start delay, length, volume. */
  tone(f: number, type: Osc, at: number, len: number, vol: number, to = f): void {
    const t0 = this.ctx.currentTime + at, o = this.ctx.createOscillator(), g = this.ctx.createGain();
    o.type = type; o.frequency.setValueAtTime(f, t0); o.frequency.exponentialRampToValueAtTime(Math.max(20, to), t0 + len);
    g.gain.setValueAtTime(0.0001, t0); g.gain.exponentialRampToValueAtTime(vol, t0 + Math.min(0.02, len / 4)); g.gain.exponentialRampToValueAtTime(0.0001, t0 + len);
    o.connect(g).connect(this.fx); o.start(t0); o.stop(t0 + len + 0.05);
  }

  /** Filtered noise: a thud (lowpass), a hiss (bandpass), a whoosh (sweeping bandpass). */
  noise(at: number, len: number, vol: number, filter: BiquadFilterType, f: number, to = f, q = 1): void {
    const t0 = this.ctx.currentTime + at, src = this.ctx.createBufferSource(), bq = this.ctx.createBiquadFilter(), g = this.ctx.createGain();
    src.buffer = this.noiseBuf; src.loop = true;
    bq.type = filter; bq.Q.value = q; bq.frequency.setValueAtTime(f, t0); bq.frequency.exponentialRampToValueAtTime(Math.max(20, to), t0 + len);
    g.gain.setValueAtTime(0.0001, t0); g.gain.exponentialRampToValueAtTime(vol, t0 + Math.min(0.015, len / 4)); g.gain.exponentialRampToValueAtTime(0.0001, t0 + len);
    src.connect(bq).connect(g).connect(this.fx); src.start(t0, Math.random()); src.stop(t0 + len + 0.05);
  }

  /** The sound of an ability, by id (data/abilities.json). */
  scare(id: string): void {
    if (this.sample(`scare/${id}`)) return;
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
  scream(at = 0, high = 1, voice?: 'low' | 'high'): void {
    // A recorded scream in the victim's register (their scream field), pitched a little by age.
    if (this.sample(`voice/scream-${voice ?? (high > 1 ? 'high' : 'low')}`, { at, rate: high < 1 ? 0.9 : 1 })) return;
    this.tone(900 * high, 'sawtooth', at, 0.9, 0.08, 500 * high);
    this.tone(1300 * high, 'sine', at, 0.9, 0.06, 700 * high);
    this.noise(at, 0.9, 0.1, 'bandpass', 2000, 1200, 2);
  }

  /** A gasp: a short intake of breath. */
  gasp(): void { if (!this.sample('voice/gasp')) this.noise(0, 0.35, 0.15, 'bandpass', 1200, 2600, 3); }

  bark(): void { if (this.sample('voice/bark')) return; for (const at of [0, 0.22]) { this.tone(420, 'sawtooth', at, 0.12, 0.12, 250); this.noise(at, 0.12, 0.2, 'bandpass', 900, 500, 2); } }

  /** The house at night: two detuned low tones that breathe; in the witching hour, lower and sourer. */
  ambient(witching: boolean): void {
    const t = this.ctx.currentTime;
    if (!this.drone) {
      const gain = this.ctx.createGain();
      gain.gain.value = 0;
      gain.connect(this.amb);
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
