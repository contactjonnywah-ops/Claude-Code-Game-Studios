// Vitest: what a contact produces, from the shipped library. Rules: design/gdd/impact-system.md
import { describe, expect, it } from 'vitest';
import data from '../../data/impact_materials.json';
import { planHit, planScrape, resolveBody, type HitPlan } from '../../src/impact/blend';
import { parseLibrary, type ImpactLibrary } from '../../src/impact/library';

const library = (): ImpactLibrary => parseLibrary(data);
const HARD = 6; // metres a second
function hit(a: string, b: string, speed = HARD, lib = library()): HitPlan {
  const plan = planHit(lib, resolveBody(lib, a)!, resolveBody(lib, b)!, speed);
  if (!plan) throw new Error(`${a} on ${b} at ${speed} gave nothing`);
  return plan;
}
const count = (plan: HitPlan, kind: string): number => plan.debris.filter(d => d.kind === kind).reduce((n, d) => n + d.count, 0);
const ring = (plan: HitPlan): number => plan.sound.voices.reduce((n, v) => n + v.gain, 0);

describe('the two contacts the tool was asked for', () => {
  it('sword on sword rings, throws a few sparks and leaves a scratch', () => {
    const plan = hit('sword', 'sword');
    expect(ring(plan)).toBeGreaterThan(plan.sound.thump.gain * 3);
    expect(plan.sound.voices[0].ringSeconds).toBeGreaterThan(1);
    expect(count(plan, 'spark')).toBeGreaterThanOrEqual(3);
    expect(count(plan, 'spark')).toBeLessThanOrEqual(20);
    expect(plan.debris.every(d => d.kind === 'spark')).toBe(true);
    expect(plan.mark?.kind).toBe('scratch');
  });

  it('hammer on concrete thuds, sheds concrete chips and dust, and dents the concrete', () => {
    const lib = library(), plan = hit('hammer', 'concrete_slab');
    expect(plan.sound.thump.gain).toBeGreaterThan(ring(plan) * 3);
    expect(Math.max(...plan.sound.voices.map(v => v.ringSeconds))).toBeLessThan(0.3);
    expect(count(plan, 'chip')).toBeGreaterThan(5);
    expect(count(plan, 'dust')).toBeGreaterThan(0);
    expect(count(plan, 'spark')).toBe(0);
    expect(plan.debris[0].color).toBe(lib.materials.concrete.debris.color);
    expect(plan.mark).toMatchObject({ on: 'b', kind: 'dent' });
  });
});

describe('blending', () => {
  it('gives a sword and a hammer different voices though both are metal', () => {
    expect(ring(hit('sword', 'stone_slab'))).toBeGreaterThan(ring(hit('hammer', 'stone_slab')) * 3);
  });

  it('gives the same result whichever side is named first', () => {
    const ab = hit('hammer', 'glass_pane'), ba = hit('glass_pane', 'hammer');
    const kinds = (p: HitPlan): string[] => p.debris.map(d => `${d.kind} ${d.count}`).sort();
    expect(kinds(ba)).toEqual(kinds(ab));
    expect(ba.sound.thump).toEqual(ab.sound.thump);
    expect([ab.mark?.on, ba.mark?.on]).toEqual(['b', 'a']);
  });

  it('dulls a hit when one side is soft', () => {
    const bright = (p: HitPlan): number => p.sound.noise.brightness;
    expect(bright(hit('mallet', 'steel_plate'))).toBeLessThan(bright(hit('rock', 'steel_plate')));
  });

  it('makes harder hits louder and messier', () => {
    const soft = hit('hammer', 'concrete_slab', 2), hard = hit('hammer', 'concrete_slab', 9);
    expect(hard.sound.gain).toBeGreaterThan(soft.sound.gain);
    expect(count(hard, 'chip')).toBeGreaterThan(count(soft, 'chip'));
  });

  it('gives nothing for a touch at or below the quietest speed', () => {
    const lib = library(), a = resolveBody(lib, 'sword')!;
    expect(planHit(lib, a, a, lib.settings.min_speed)).toBeNull();
    expect(planHit(lib, a, a, lib.settings.min_speed + 0.01)).not.toBeNull();
  });

  it('never exceeds full strength', () => {
    expect(hit('sword', 'sword', 1e6).strength).toBe(1);
  });

  it('covers every pair of objects with finite values', () => {
    const lib = library(), ids = Object.keys(lib.objects);
    for (const a of ids) for (const b of ids) {
      const plan = hit(a, b), numbers = JSON.stringify(plan); // JSON writes NaN and Infinity as null
      expect(numbers.replace('"mark":null', '')).not.toContain('null');
      expect(plan.sound.noise.gain + plan.sound.thump.gain + ring(plan)).toBeGreaterThan(0);
    }
  });

  it('works for a new material with no pair written for it', () => {
    const lib = library();
    lib.materials.ice = { ...structuredClone(lib.materials.glass), hardness: 0.5 };
    expect(count(hit('hammer', 'ice', HARD, lib), 'shard')).toBeGreaterThan(0);
  });

  it('does not know ids that only exist on every JavaScript object', () => {
    expect(resolveBody(library(), 'constructor')).toBeNull();
  });
});

describe('overrides', () => {
  it('replace only the values they name', () => {
    const lib = library(), before = hit('club', 'stone_slab', HARD, lib);
    lib.overrides.push({ pair: ['stone', 'wood'], noise: 0.99 });
    const after = hit('club', 'stone_slab', HARD, lib);
    expect(after.sound.noise.gain).toBe(0.99);
    expect(after.sound.voices).toEqual(before.sound.voices);
    expect(after.debris).toEqual(before.debris);
  });

  it('for an object beat those for its material, whatever their order', () => {
    const lib = library();
    lib.overrides = [{ pair: ['sword', 'stone'], thump: 0.11 }, { pair: ['metal', 'stone'], thump: 0.77, scatter: 0.5 }];
    expect(hit('sword', 'stone_slab', HARD, lib).sound.thump.gain).toBe(0.11);
    expect(hit('hammer', 'stone_slab', HARD, lib).sound.thump.gain).toBe(0.77);
    expect(hit('sword', 'stone_slab', 100, lib).sound.scatter.gain).toBe(0.5);
  });

  it('set the pair\'s debris count at full strength', () => {
    const lib = library();
    lib.overrides = [{ pair: ['metal', 'concrete'], debris: 7, sparks: 3, mark: 'none' }];
    const plan = hit('hammer', 'concrete_slab', 100, lib);
    expect([count(plan, 'chip'), count(plan, 'spark'), plan.mark]).toEqual([7, 3, null]);
  });
});

describe('planScrape', () => {
  const drag = (a: string, b: string, speed: number, pressure = 1) => {
    const lib = library();
    return planScrape(lib, resolveBody(lib, a)!, resolveBody(lib, b)!, speed, pressure);
  };

  it('drags a blade over stone with sparks, a grind and a scratch', () => {
    const plan = drag('sword', 'stone_slab', 2)!;
    expect(plan.debris.some(d => d.kind === 'spark' && d.count > 5)).toBe(true);
    expect(plan.mark).toMatchObject({ on: 'b', kind: 'scratch' });
  });

  it('rises in pitch and level with speed', () => {
    const slow = drag('sword', 'stone_slab', 0.5)!, fast = drag('sword', 'stone_slab', 3)!;
    expect(fast.sound.frequency).toBeGreaterThan(slow.sound.frequency);
    expect(fast.sound.gain).toBeGreaterThan(slow.sound.gain);
  });

  it('gives nothing when still, or held with no pressure', () => {
    expect(drag('sword', 'stone_slab', 0)).toBeNull();
    expect(drag('sword', 'stone_slab', 2, 0)).toBeNull();
  });
});
