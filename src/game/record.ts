// Mortimer's employee record: lifetime stats across every night played, and achievements
// (data/achievements.json) earned from them. Pure, tested in tests/unit/record.test.ts;
// main.ts keeps the record in localStorage under scared-to-death.record.

/** What one finished night adds to the record. */
export interface NightSummary {
  contractId: string;
  won: boolean;
  /** Why it was lost ('' on a win). */
  why: string;
  endless: boolean;
  /** Souls collected tonight, and where the Reaper sent them. */
  souls: number;
  heaven: number;
  hell: number;
  /** Powers used tonight (every use), and how many different ones. */
  scares: number;
  powers: number;
  phobiaHits: number;
  combos: number;
  stars: number;
  suspicion: number;
  /** Game hour the night was won (24 = midnight); 0 on a loss. */
  finishHour: number;
  credits: number;
  /** Endless: nights survived in the run so far (after this night). */
  runNights: number;
}

/** Lifetime totals. Every number only goes up. */
export interface EmployeeRecord {
  nights: number; wins: number; losses: number; souls: number; heaven: number; hell: number;
  scares: number; phobiaHits: number; combos: number; credits: number; bestRun: number;
  lossesBy: Record<string, number>;
  /** Earned achievement ids, in the order they were earned. */
  earned: string[];
}

/** A test on one night: every key given must hold. */
export interface NightTest {
  won?: boolean; why?: string; contract?: string; endless?: boolean;
  maxScares?: number; minPowers?: number; minStars?: number; maxSuspicion?: number; beforeHour?: number;
  minSouls?: number; hell?: boolean; heaven?: boolean;
}

/** An achievement: a lifetime total that must reach a value (total), and/or a feat in one night (night). */
export interface Achievement {
  id: string; name: string; text: string; emoji: string;
  total?: Partial<Record<'nights' | 'wins' | 'losses' | 'souls' | 'heaven' | 'hell' | 'scares' | 'phobiaHits' | 'combos' | 'credits' | 'bestRun', number>>;
  lost?: Record<string, number>;
  night?: NightTest;
}

export const emptyRecord = (): EmployeeRecord => ({ nights: 0, wins: 0, losses: 0, souls: 0, heaven: 0, hell: 0, scares: 0, phobiaHits: 0, combos: 0, credits: 0, bestRun: 0, lossesBy: {}, earned: [] });

/** A saved record over an empty one: anything missing or of the wrong type starts at zero. */
export function readRecord(saved: unknown): EmployeeRecord {
  const s = (saved && typeof saved === 'object' ? saved : {}) as Record<string, unknown>, out = emptyRecord();
  for (const k of Object.keys(out) as (keyof EmployeeRecord)[]) {
    if (typeof out[k] === 'number' && typeof s[k] === 'number' && Number.isFinite(s[k])) (out as unknown as Record<string, number>)[k] = Math.max(0, s[k] as number);
  }
  if (s.lossesBy && typeof s.lossesBy === 'object') for (const [k, n] of Object.entries(s.lossesBy as Record<string, unknown>)) if (typeof n === 'number' && n > 0) out.lossesBy[k] = n;
  if (Array.isArray(s.earned)) out.earned = s.earned.filter((x): x is string => typeof x === 'string');
  return out;
}

/** Does this night pass the test? */
export function nightPasses(t: NightTest, n: NightSummary): boolean {
  return (t.won === undefined || t.won === n.won) && (t.why === undefined || t.why === n.why)
    && (t.contract === undefined || t.contract === n.contractId) && (t.endless === undefined || t.endless === n.endless)
    && (t.maxScares === undefined || n.scares <= t.maxScares) && (t.minPowers === undefined || n.powers >= t.minPowers)
    && (t.minStars === undefined || n.stars >= t.minStars) && (t.maxSuspicion === undefined || n.suspicion < t.maxSuspicion)
    && (t.beforeHour === undefined || (n.won && n.finishHour < t.beforeHour)) && (t.minSouls === undefined || n.souls >= t.minSouls)
    && (!t.hell || n.hell > 0) && (!t.heaven || n.heaven > 0);
}

/** Has the record (after the night, if given) earned this achievement? */
export function earns(a: Achievement, r: EmployeeRecord, night?: NightSummary): boolean {
  if (!a.total && !a.lost && !a.night) return false;
  for (const [k, n] of Object.entries(a.total ?? {})) if ((r[k as keyof EmployeeRecord] as number) < (n ?? 0)) return false;
  for (const [k, n] of Object.entries(a.lost ?? {})) if ((r.lossesBy[k] ?? 0) < n) return false;
  if (a.night && !(night && nightPasses(a.night, night))) return false;
  return true;
}

/** Adds a night to the record and returns it with any achievements newly earned (in list order). */
export function addNight(r: EmployeeRecord, n: NightSummary, list: Achievement[]): { record: EmployeeRecord; earned: Achievement[] } {
  const record: EmployeeRecord = {
    ...r, nights: r.nights + 1, wins: r.wins + (n.won ? 1 : 0), losses: r.losses + (n.won ? 0 : 1),
    souls: r.souls + n.souls, heaven: r.heaven + n.heaven, hell: r.hell + n.hell, scares: r.scares + n.scares,
    phobiaHits: r.phobiaHits + n.phobiaHits, combos: r.combos + n.combos, credits: r.credits + n.credits,
    bestRun: Math.max(r.bestRun, n.endless ? n.runNights : 0),
    lossesBy: n.won || !n.why ? { ...r.lossesBy } : { ...r.lossesBy, [n.why]: (r.lossesBy[n.why] ?? 0) + 1 },
    earned: [...r.earned],
  };
  const earned = list.filter(a => !record.earned.includes(a.id) && earns(a, record, n));
  record.earned.push(...earned.map(a => a.id));
  return { record, earned };
}
