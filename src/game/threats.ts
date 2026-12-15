// Threat rules: when Suspicion calls for help, the exorcism bar, the spirit trap and its
// escape mini-game. Pure, tested in tests/unit/threats.test.ts.

/** data/threats.json, the parts the rules read. */
export interface ThreatRules {
  suspicion: { devoutCallsPriest: number; priest: number; hunter: number };
  priest: { exorcismPerSecond: number; exorcismDrainPerSecond: number; riteRange: number };
  hunter: { trapRadius: number; mashNeeded: number; mashSeconds: number; escapesAllowed?: number; failEnergy?: number; graceSeconds?: number; emfRange?: number };
}

export type Caller = 'priest' | 'hunter';

/**
 * Who gets called as Suspicion rises from `before` to `after`: a priest at the devout
 * threshold (if anyone is devout) or at the priest threshold, a hunter at the hunter
 * threshold. Each threshold calls once, as it is crossed.
 */
export function callsFor(rules: ThreatRules, before: number, after: number, devout: boolean): Caller[] {
  const crossed = (at: number): boolean => before < at && after >= at;
  const calls: Caller[] = [];
  if ((devout && crossed(rules.suspicion.devoutCallsPriest)) || crossed(rules.suspicion.priest)) calls.push('priest');
  if (crossed(rules.suspicion.hunter)) calls.push('hunter');
  return calls;
}

/** The exorcism bar fills while the poltergeist is within the rite's range and drains otherwise. */
export function exorcism(rules: ThreatRules, bar: number, inRange: boolean, dt: number): number {
  const p = rules.priest;
  return Math.min(100, Math.max(0, bar + (inRange ? p.exorcismPerSecond : -p.exorcismDrainPerSecond) * dt));
}

/** Within range: same floor and close enough. */
export function within(a: { x: number; z: number; floor: number }, b: { x: number; z: number; floor: number }, range: number): boolean {
  return a.floor === b.floor && Math.hypot(a.x - b.x, a.z - b.z) <= range;
}

/** The escape mini-game: enough presses in time escapes; time running out is capture. */
export function mash(rules: ThreatRules, presses: number, elapsed: number): 'escaped' | 'caught' | 'struggling' {
  if (presses >= rules.hunter.mashNeeded) return 'escaped';
  return elapsed >= rules.hunter.mashSeconds ? 'caught' : 'struggling';
}
