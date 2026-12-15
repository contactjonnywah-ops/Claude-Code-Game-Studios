import { describe, expect, it } from 'vitest';
import { forbidden, type Twist } from '../../src/game/twists';
import type { HouseData, SetPiece } from '../../src/world';

// Each house's set piece (Jonny, 2026-12-14): one big scare per house, played once a night.
const contracts = Object.values(import.meta.glob<{ id: string; twist?: Twist; house?: string }>('../../data/contracts/*.json', { eager: true, import: 'default' }));
const houses = import.meta.glob<HouseData>('../../data/houses/*.json', { eager: true, import: 'default' });
const home = Object.values(import.meta.glob<HouseData>('../../data/house.json', { eager: true, import: 'default' }))[0];
const TYPES = ['sound', 'sight', 'touch', 'temperature', 'smell', 'illusion'];
const LOOKS = ['jolt', 'possess', 'wander', 'lift'];
const piecesOf = (h: HouseData): SetPiece[] => h.floors.flatMap(f => f.furniture.filter(x => x.setpiece && x.affords?.includes('setpiece')).map(x => x.setpiece!));

describe('set pieces', () => {
  it('every contract house has one (the finale castle two), with real scare types and a known look', () => {
    for (const c of contracts) {
      const h = c.house ? houses[`../../data/houses/${c.house}.json`] : home;
      const ps = piecesOf(h);
      expect(ps.length, c.id).toBe(c.id === '17_the_exit_interview' ? 2 : 1);
      for (const p of ps) {
        expect(p.types.length, p.name).toBeGreaterThan(0);
        for (const t of p.types) expect(TYPES, `${p.name} ${t}`).toContain(t);
        expect(LOOKS).toContain(p.look);
      }
    }
  });

  it("no contract's twist bans its own house's set piece", () => {
    for (const c of contracts) {
      const h = c.house ? houses[`../../data/houses/${c.house}.json`] : home;
      for (const p of piecesOf(h)) expect(forbidden(c.twist, { id: 'setpiece', tier: 2, types: p.types as never }, {}), `${c.id} ${p.name}`).toBe(null);
    }
  });
});
