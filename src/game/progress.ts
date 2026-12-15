// Campaign progress and player settings (Milestone 8: front end and saves). Pure, tested in
// tests/unit/progress.test.ts; main.ts keeps them in localStorage.

/** The bits of a contract the campaign map needs. */
export interface ContractInfo { id: string; number: number; title: string; next: string | null }

/** Best stars per contract id (0 = not yet completed). */
export type Stars = Record<string, number>;

/** A contract is open once the one before it has been completed (any stars). The first is always open. */
export function unlocked(contracts: ContractInfo[], stars: Stars, id: string): boolean {
  const sorted = [...contracts].sort((a, b) => a.number - b.number);
  const i = sorted.findIndex(c => c.id === id);
  return i === 0 || (i > 0 && (stars[sorted[i - 1].id] ?? 0) > 0);
}

/** Where Continue goes: the first open contract not yet completed, else the last one. */
export function nextContract(contracts: ContractInfo[], stars: Stars): ContractInfo {
  const sorted = [...contracts].sort((a, b) => a.number - b.number);
  return sorted.find(c => unlocked(sorted, stars, c.id) && !(stars[c.id] > 0)) ?? sorted[sorted.length - 1];
}

/** Stars across the campaign: earned and possible. */
export function starTotal(contracts: ContractInfo[], stars: Stars): { got: number; of: number } {
  return { got: contracts.reduce((n, c) => n + (stars[c.id] ?? 0), 0), of: contracts.length * 3 };
}

export type Quality = 'low' | 'medium' | 'high';
/** Subtitle sizes (settings.json subtitleSizes). */
export type SubtitleSize = 'small' | 'medium' | 'large';
export interface Settings { volume: number; voice: number; effects: number; ambience: number; ambient: boolean; subtitles: boolean; subtitleSize: SubtitleSize; quality: Quality; touch: 'auto' | 'on' | 'off'; help: boolean; tutorial: boolean; unlockAll: boolean; finalDestination: boolean }

/** Saved settings over the defaults; anything missing or of the wrong type falls back. */
export function readSettings(defaults: Settings, saved: unknown): Settings {
  const s = (saved && typeof saved === 'object' ? saved : {}) as Partial<Record<keyof Settings, unknown>>;
  const pick = <K extends keyof Settings>(k: K, ok: (x: unknown) => boolean): Settings[K] => (ok(s[k]) ? s[k] : defaults[k]) as Settings[K];
  return {
    volume: Math.min(1, Math.max(0, pick('volume', x => typeof x === 'number' && Number.isFinite(x)))),
    voice: Math.min(1, Math.max(0, pick('voice', x => typeof x === 'number' && Number.isFinite(x)))),
    effects: Math.min(1, Math.max(0, pick('effects', x => typeof x === 'number' && Number.isFinite(x)))),
    ambience: Math.min(1, Math.max(0, pick('ambience', x => typeof x === 'number' && Number.isFinite(x)))),
    ambient: pick('ambient', x => typeof x === 'boolean'),
    subtitles: pick('subtitles', x => typeof x === 'boolean'),
    subtitleSize: pick('subtitleSize', x => x === 'small' || x === 'medium' || x === 'large'),
    quality: pick('quality', x => x === 'low' || x === 'medium' || x === 'high'),
    touch: pick('touch', x => x === 'auto' || x === 'on' || x === 'off'),
    help: pick('help', x => typeof x === 'boolean'),
    tutorial: pick('tutorial', x => typeof x === 'boolean'),
    unlockAll: pick('unlockAll', x => typeof x === 'boolean'),
    finalDestination: pick('finalDestination', x => typeof x === 'boolean'),
  };
}
