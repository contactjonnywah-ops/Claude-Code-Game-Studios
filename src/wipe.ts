// Screen transitions: an ink-blot wipe drawn on a canvas over everything. Blots of ink spread
// to cover the screen (before a contract or menu loads), then shrink away to show the next one.
// Players who ask their system for reduced motion get a plain fade. Timed by the page's own
// clock (requestAnimationFrame), so it never touches the game's step.

/** One blot: where it sits (0-1 of the screen), how big it grows (x the screen diagonal), when it starts (0-1). */
interface Blot { x: number; y: number; r: number; at: number }

/** Tuning (data/config.json transition*). */
export interface WipeTuning { cover: number; reveal: number; quick: number; blots: number; ink: string; rim: string }

const ease = (p: number): number => p < 0.5 ? 2 * p * p : 1 - (-2 * p + 2) ** 2 / 2;

export class Wipe {
  readonly el: HTMLCanvasElement;
  private ctx: CanvasRenderingContext2D;
  private blots: Blot[] = [];
  private from = 0;
  private len = 0;
  private dir: 'cover' | 'reveal' | null = null;
  private covered = false;
  private done: (() => void) | null = null;
  private reduced: boolean;
  private seed = 7;

  /** enabled false: every wipe finishes at once and nothing is drawn (tests under ?manual=1). */
  constructor(parent: HTMLElement, private tune: WipeTuning, private enabled = true) {
    this.el = document.createElement('canvas');
    this.el.id = 'wipe';
    this.el.style.cssText = 'position:fixed;inset:0;width:100%;height:100%;z-index:50;pointer-events:none;display:none';
    parent.appendChild(this.el);
    this.ctx = this.el.getContext('2d')!;
    this.reduced = typeof matchMedia === 'function' && matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (!enabled) return;
    // A page starts under the ink (it hides the load); the first draw reveals it. If that never
    // comes (an error), the ink lifts by itself so any message underneath can be read.
    this.covered = true;
    this.el.style.display = 'block';
    this.el.width = 4; this.el.height = 4;
    this.draw(1);
    setTimeout(() => { if (this.covered && !this.dir) this.reveal(); }, 8000);
  }

  /** True while a wipe is drawing or the screen is covered. */
  get busy(): boolean { return this.dir !== null || this.covered; }

  /** Ink spreads until the screen is covered; resolves then (the caller loads what comes next). */
  cover(seconds = this.tune.cover): Promise<void> {
    if (!this.enabled) return Promise.resolve();
    return new Promise(res => this.start('cover', seconds, res));
  }

  /** From covered, the ink draws back to show the screen. Covers at once first if it was not. */
  reveal(seconds = this.tune.reveal): void {
    if (!this.enabled) return;
    this.start('reveal', seconds, null);
  }

  private rand(): number { this.seed = (this.seed * 16807) % 2147483647; return this.seed / 2147483647; }

  private start(dir: 'cover' | 'reveal', seconds: number, done: (() => void) | null): void {
    this.done?.();
    this.dir = dir; this.len = Math.max(0.05, seconds); this.from = performance.now() / 1000; this.done = done;
    this.seed = Math.floor(Math.random() * 1e6) + 1;
    // A big blot near the middle, the rest scattered (some off the edges) to soak up the corners.
    this.blots = [{ x: 0.4 + this.rand() * 0.2, y: 0.4 + this.rand() * 0.2, r: 0.62, at: 0 }];
    for (let i = 1; i < this.tune.blots; i++) this.blots.push({ x: this.rand() * 1.2 - 0.1, y: this.rand() * 1.2 - 0.1, r: 0.25 + this.rand() * 0.3, at: this.rand() * 0.45 });
    this.el.style.display = 'block';
    this.el.style.pointerEvents = 'auto';
    const dpr = Math.min(devicePixelRatio || 1, 1.5);
    this.el.width = Math.round(innerWidth * dpr); this.el.height = Math.round(innerHeight * dpr);
    requestAnimationFrame(this.frame);
  }

  private frame = (): void => {
    if (!this.dir) return;
    const p = Math.min(1, (performance.now() / 1000 - this.from) / this.len);
    this.draw(this.dir === 'cover' ? p : 1 - p);
    if (p < 1) { requestAnimationFrame(this.frame); return; }
    const was = this.dir, done = this.done;
    this.dir = null; this.done = null;
    this.covered = was === 'cover';
    if (!this.covered) { this.el.style.display = 'none'; this.el.style.pointerEvents = 'none'; }
    done?.();
  };

  /** Draws the ink with each blot grown to amount k (0 none, 1 the whole screen). */
  private draw(k: number): void {
    const { ctx } = this, w = this.el.width, h = this.el.height, d = Math.hypot(w, h);
    ctx.clearRect(0, 0, w, h);
    if (this.reduced) { ctx.globalAlpha = k; ctx.fillStyle = this.tune.ink; ctx.fillRect(0, 0, w, h); ctx.globalAlpha = 1; return; }
    if (k >= 1) { ctx.fillStyle = this.tune.ink; ctx.fillRect(0, 0, w, h); return; }
    const size = (b: Blot): number => Math.max(0, ease(Math.min(1, Math.max(0, (k - b.at) / (1 - b.at)))) * b.r * d);
    // A faint ghostly rim, then the ink over it.
    ctx.fillStyle = this.tune.rim;
    for (const b of this.blots) { const r = size(b); if (r > 0) { ctx.beginPath(); ctx.arc(b.x * w, b.y * h, r + d * 0.012, 0, Math.PI * 2); ctx.fill(); } }
    ctx.fillStyle = this.tune.ink;
    for (const b of this.blots) {
      const r = size(b);
      if (r <= 0) continue;
      ctx.beginPath(); ctx.arc(b.x * w, b.y * h, r, 0, Math.PI * 2); ctx.fill();
      // Splashes round the edge of each blot.
      for (let i = 0; i < 6; i++) {
        const a = (i / 6) * Math.PI * 2 + b.x * 9, s = r * (0.06 + 0.05 * ((i * 7 + Math.round(b.y * 10)) % 3));
        ctx.beginPath(); ctx.arc(b.x * w + Math.cos(a) * (r + s * 0.8), b.y * h + Math.sin(a) * (r + s * 0.8), s, 0, Math.PI * 2); ctx.fill();
      }
    }
  }
}
