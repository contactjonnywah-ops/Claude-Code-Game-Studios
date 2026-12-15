// Mortimer's asides (data/mortimer.json): one line now and then when something happens, never two
// on top of each other, each event's lines shuffled so none repeats until they have all been said.
// Pure (the random source is passed in), tested in tests/unit/quips.test.ts.

export interface MortimerData {
  gap: number; show: number; chance: number; urgent: string[];
  lines: Record<string, string[]>;
  intro: { letter: string; reply: string };
  /** Letters before later acts, by the key a contract names (contract.letter). */
  letters?: Record<string, { letter: string; reply: string }>;
  memo: Record<string, string[]>;
}

export class Quips {
  /** What Mortimer is saying, until when; null when he is quiet. */
  line: { text: string; until: number; event: string; raw: string } | null = null;
  private lastAt = -Infinity;
  private decks = new Map<string, string[]>();

  constructor(readonly data: MortimerData, private rand: () => number) {}

  /** The next line for an event, from a shuffled deck that refills once it is used up. */
  pick(event: string, list = this.data.lines[event]): string | null {
    if (!list?.length) return null;
    let deck = this.decks.get(event);
    if (!deck?.length) {
      deck = list.slice();
      for (let i = deck.length - 1; i > 0; i--) { const j = Math.floor(this.rand() * (i + 1)); [deck[i], deck[j]] = [deck[j], deck[i]]; }
      this.decks.set(event, deck);
    }
    return deck.pop()!;
  }

  /**
   * Something happened at time t: maybe say a line about it. Ordinary events wait out the gap
   * since he last spoke and then speak only sometimes; urgent ones always speak.
   */
  happen(event: string, t: number, name = ''): string | null {
    const urgent = this.data.urgent.includes(event);
    if (!urgent && (t - this.lastAt < this.data.gap || this.rand() >= this.data.chance)) return null;
    const text = this.pick(event);
    if (!text) return null;
    this.lastAt = t;
    this.line = { text: text.replaceAll('{name}', name), until: t + this.data.show, event, raw: text };
    return this.line.text;
  }

  /** Says a given line now (a contract's own opening), whatever the gap. */
  say(text: string, t: number): void {
    this.lastAt = t;
    this.line = { text, until: t + this.data.show * 1.6, event: 'opening', raw: text };
  }

  /** The line to show now, or null. */
  now(t: number): string | null { return this.line && t < this.line.until ? this.line.text : null; }

  /** Seconds since he last said anything (for the idle grumble). */
  quietFor(t: number): number { return t - this.lastAt; }
}
