// First-night guidance (contract 1): a short run of steps, each waiting for the player to try
// something, plus one-off tips when something worth explaining happens (a rushed scare, a new
// tier). Steps and tips are data (data/tutorial.json); main.ts reports what happens as flags.
// Pure, tested in tests/unit/tutorial.test.ts.

/** A step: its words (touch words on a phone), done once every flag in `done` has happened. */
export interface TutorialStep { id: string; text: string; touch?: string; done: string[] }
/** A tip: shown once, the first time its flag happens after the step it waits for. */
export interface TutorialTip { on: string; text: string; after?: string }
export interface TutorialData { steps: TutorialStep[]; tips: TutorialTip[]; tipSeconds: number }

export class Tutorial {
  /** Everything that has happened so far ('moved', 'scare', 'timed', 'phobia'…). */
  readonly flags = new Set<string>();
  /** The step being shown (steps.length once finished). */
  at = 0;
  private tipsShown = new Set<number>();
  /** The tip on screen and when it goes, and any waiting their turn (two can happen at once). */
  tip: { text: string; until: number } | null = null;
  private queue: string[] = [];

  constructor(readonly data: TutorialData) {}

  get finished(): boolean { return this.at >= this.data.steps.length; }
  get step(): TutorialStep | null { return this.data.steps[this.at] ?? null; }

  /** Something happened at time t: steps whose flags are all in move on (several at once if so). */
  happen(flag: string, t: number): void {
    this.flags.add(flag);
    this.data.tips.forEach((tip, i) => {
      if (tip.on !== flag || this.tipsShown.has(i)) return;
      if (tip.after && !this.passed(tip.after)) return;
      this.tipsShown.add(i);
      this.queue.push(tip.text);
    });
    this.advance();
    this.nextTip(t);
  }

  private nextTip(t: number): void {
    if ((!this.tip || t >= this.tip.until) && this.queue.length) this.tip = { text: this.queue.shift()!, until: t + this.data.tipSeconds };
  }

  /** True once the named step is behind the player. */
  passed(id: string): boolean {
    const i = this.data.steps.findIndex(s => s.id === id);
    return i >= 0 && this.at > i;
  }

  private advance(): void {
    while (this.step && this.step.done.every(f => this.flags.has(f))) this.at++;
  }

  /** The words to show now: a fresh tip first, else the current step (touch wording on a phone). */
  text(t: number, touch: boolean): string | null {
    this.nextTip(t);
    if (this.tip && t < this.tip.until) return this.tip.text;
    const s = this.step;
    return s ? (touch && s.touch ? s.touch : s.text) : null;
  }
}
