// Plays sound plans through Web Audio: hits as rendered buffers, scrapes as filtered noise.

import type { ScrapePlan, SoundPlan } from './blend';
import { renderHit } from './render-sound';
import type { Rng } from './rng';

const VARIANTS = 3; // different takes kept per pair and strength
const STRENGTH_STEPS = 5; // a cached take serves hits of about the same strength
const CACHE_LIMIT = 64;
const NEAR = 2; // metres: full level inside this distance
const RAMP = 0.03; // seconds: a scrape follows its speed without clicks

export interface Place { x: number; y: number; z: number }
interface Voice { source: AudioBufferSourceNode; level: GainNode; panner: PannerNode }
interface ScrapeVoice { source: AudioBufferSourceNode; level: GainNode; panner: PannerNode; band: BiquadFilterNode; bodies: { filter: BiquadFilterNode; level: GainNode }[] }

/** The sound half of the impact system. Give it a context a user gesture has started. */
export class ImpactAudio {
  /** The samples of the last hit played, for a waveform display. */
  lastSamples: Float32Array | null = null;
  private readonly cache = new Map<string, AudioBuffer>();
  private readonly voices: Voice[] = [];
  private readonly scrapes = new Map<string, ScrapeVoice>();
  private noise: AudioBuffer | null = null;

  constructor(private readonly context: AudioContext, private readonly output: AudioNode, private readonly rng: Rng) {}

  get voiceCount(): number { return this.voices.length; }
  get scrapeCount(): number { return this.scrapes.size; }

  /** Forgets the rendered takes, after the library changes. */
  clearCache(): void { this.cache.clear(); }

  /** Plays a hit. `key` names the pair, so its takes can be reused. */
  playHit(key: string, plan: SoundPlan, at: Place, maxVoices: number): void {
    while (this.voices.length >= maxVoices) this.release(this.voices.shift()!);
    const buffer = this.take(key, plan);
    this.lastSamples = buffer.getChannelData(0);
    const source = this.context.createBufferSource(), level = this.context.createGain(), panner = this.panner(at);
    source.buffer = buffer;
    source.playbackRate.value = 0.96 + 0.08 * this.rng();
    level.gain.value = plan.gain;
    source.connect(level).connect(panner).connect(this.output);
    const voice: Voice = { source, level, panner };
    source.onended = () => {
      panner.disconnect();
      const i = this.voices.indexOf(voice);
      if (i >= 0) this.voices.splice(i, 1);
    };
    source.start();
    this.voices.push(voice);
  }

  /** Starts or updates the scrape called `key`. False when the cap leaves it silent. */
  setScrape(key: string, plan: ScrapePlan['sound'], at: Place, maxScrapes: number): boolean {
    let v = this.scrapes.get(key);
    if (!v) {
      if (this.scrapes.size >= maxScrapes) return false;
      v = this.startScrape(plan, at);
      this.scrapes.set(key, v);
    }
    const now = this.context.currentTime;
    v.level.gain.setTargetAtTime(plan.gain, now, RAMP);
    v.band.frequency.setTargetAtTime(plan.frequency, now, RAMP);
    this.place(v.panner, at);
    return true;
  }

  /** Lets a scrape fall silent. */
  stopScrape(key: string): void {
    const v = this.scrapes.get(key);
    if (!v) return;
    this.scrapes.delete(key);
    v.source.onended = () => v.panner.disconnect();
    this.release(v);
  }

  /** Puts the listener where the camera is, so distance and side are heard. */
  setListener(at: Place, forward: Place, up: Place): void {
    const l = this.context.listener;
    if (!l.positionX) { // older Firefox and Safari have only the methods
      l.setPosition(at.x, at.y, at.z);
      l.setOrientation(forward.x, forward.y, forward.z, up.x, up.y, up.z);
      return;
    }
    l.positionX.value = at.x; l.positionY.value = at.y; l.positionZ.value = at.z;
    l.forwardX.value = forward.x; l.forwardY.value = forward.y; l.forwardZ.value = forward.z;
    l.upX.value = up.x; l.upY.value = up.y; l.upZ.value = up.z;
  }

  private take(key: string, plan: SoundPlan): AudioBuffer {
    const id = `${key}|${Math.round(plan.gain * STRENGTH_STEPS)}|${Math.floor(this.rng() * VARIANTS)}`;
    let buffer = this.cache.get(id);
    if (buffer) this.cache.delete(id); // put back below, as the newest
    else {
      const samples = renderHit(plan, this.context.sampleRate, this.rng);
      buffer = this.context.createBuffer(1, samples.length, this.context.sampleRate);
      buffer.copyToChannel(samples, 0);
    }
    this.cache.set(id, buffer);
    if (this.cache.size > CACHE_LIMIT) this.cache.delete(this.cache.keys().next().value!);
    return buffer;
  }

  private startScrape(plan: ScrapePlan['sound'], at: Place): ScrapeVoice {
    const ac = this.context, source = ac.createBufferSource(), level = ac.createGain(), panner = this.panner(at), band = ac.createBiquadFilter();
    source.buffer = this.noise ??= this.gritNoise();
    source.loop = true;
    level.gain.value = 0;
    band.type = 'bandpass'; band.Q.value = 0.8; band.frequency.value = plan.frequency;
    source.connect(band).connect(level);
    const bodies = plan.bodies.map(b => { // each object rings along with the scrape
      const filter = ac.createBiquadFilter(), g = ac.createGain();
      filter.type = 'bandpass'; filter.Q.value = 25; filter.frequency.value = b.frequency * 2;
      g.gain.value = b.gain * 5; // a narrow band passes little of the noise
      source.connect(filter).connect(g).connect(level);
      return { filter, level: g };
    });
    level.connect(panner).connect(this.output);
    source.start(0, this.rng() * source.buffer.duration);
    return { source, level, panner, band, bodies };
  }

  /** Two seconds of noise whose level catches and slips, as a dragged edge does. */
  private gritNoise(): AudioBuffer {
    const rate = this.context.sampleRate, buffer = this.context.createBuffer(1, rate * 2, rate), out = buffer.getChannelData(0);
    let level = 0.5, target = 0.5;
    for (let n = 0; n < out.length; n++) {
      if (n % 400 === 0) target = 0.25 + 0.75 * this.rng();
      level += (target - level) * 0.01;
      out[n] = (this.rng() * 2 - 1) * level;
    }
    return buffer;
  }

  private panner(at: Place): PannerNode {
    const p = this.context.createPanner();
    p.panningModel = 'equalpower'; p.distanceModel = 'inverse'; p.refDistance = NEAR;
    this.place(p, at);
    return p;
  }

  private place(p: PannerNode, at: Place): void {
    p.positionX.value = at.x; p.positionY.value = at.y; p.positionZ.value = at.z;
  }

  private release(v: { source: AudioBufferSourceNode; level: GainNode }): void {
    const now = this.context.currentTime;
    v.level.gain.cancelScheduledValues(now);
    v.level.gain.setTargetAtTime(0, now, RAMP / 2);
    v.source.stop(now + RAMP * 4);
  }
}
