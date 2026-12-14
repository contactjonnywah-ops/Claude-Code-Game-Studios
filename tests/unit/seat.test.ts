// Vitest: where people settle for an activity (data/models.json activities, src/game/seat.ts).
import { describe, expect, it } from 'vitest';
import data from '../../data/models.json';
import { activityRule, facingToward, nearest, seatSpot, type ActivityRule, type Furn } from '../../src/game/seat';

const rules = data.activities as ActivityRule[];
const chair = (x: number, z: number, rot: number): Furn => ({ kind: 'chair', at: [x, z, 0.45, 0.45, 0.9], rot });

describe('activities', () => {
  it('matches the activity text to a clip, case ignored', () => {
    expect(activityRule(rules, 'Asleep')?.clip).toBe('Sleep');
    expect(activityRule(rules, 'Reading in bed')?.clip).toBe('BedRead');
    expect(activityRule(rules, 'Eating dinner')?.clip).toBe('SitEat');
    expect(activityRule(rules, 'Making a hot toddy')?.clip).toBe('Busy');
    expect(activityRule(rules, 'Saying her prayers')?.clip).toBe('Pray');
    expect(activityRule(rules, 'Staring into space')).toBeUndefined();
  });
  it('every activity in the victim files has a rule', async () => {
    const files = import.meta.glob<{ routine: { activity: string }[] }>('../../data/victims/*.json', { eager: true, import: 'default' });
    const missing = Object.values(files).flatMap(v => v.routine.map(s => s.activity)).filter(a => !activityRule(rules, a));
    expect(missing).toEqual([]);
  });
});

describe('seats', () => {
  it('picks the nearest seat of the right kind within reach', () => {
    const near = chair(1, 0, 0), far = chair(3, 0, 0), sofa: Furn = { kind: 'sofa', at: [0.5, 0, 3, 0.9, 0.85] };
    expect(nearest([far, near, sofa], ['chair'], 0, 0, 1.6)).toBe(near);
    expect(nearest([far], ['chair'], 0, 0, 1.6)).toBeUndefined();
  });
  it('sits facing the seat front, turned with the furniture', () => {
    const s = seatSpot(chair(2, 2, 90), 2.5, 2, false);
    expect(s.facing).toBeCloseTo(Math.PI / 2);
    // A narrow chair: dead centre across, a little toward its front (+X when turned 90°).
    expect(s.z).toBeCloseTo(2);
    expect(s.x).toBeGreaterThan(2);
  });
  it('slides along a long sofa toward where they stood', () => {
    const s = seatSpot({ kind: 'sofa', at: [3.5, 0.6, 3, 0.9, 0.85] }, 4.2, 1.2, false);
    expect(s.x).toBeCloseTo(4.2);
    expect(seatSpot({ kind: 'sofa', at: [3.5, 0.6, 3, 0.9, 0.85] }, 9, 1.2, false).x).toBeCloseTo(3.5 + 1.5 - 0.3);
  });
  it('faces the nearest point of a counter', () => {
    const counter: Furn = { kind: 'counter', at: [9.5, 0.35, 4.6, 0.65, 0.92] };
    expect(facingToward(counter, 9, 1.5)).toBeCloseTo(Math.PI); // the counter is toward -Z
  });
});
