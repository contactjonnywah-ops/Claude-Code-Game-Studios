// Vitest: Mortimer's employee record and achievements (src/game/record.ts).
import { describe, expect, it } from 'vitest';
import { addNight, earns, emptyRecord, readRecord, type Achievement, type NightSummary } from '../../src/game/record';
import data from '../../data/achievements.json';

const list = data.list as Achievement[];
const night = (o: Partial<NightSummary> = {}): NightSummary => ({ contractId: 'c1', won: true, why: '', endless: false, souls: 1, heaven: 1, hell: 0, scares: 12, powers: 4, phobiaHits: 2, combos: 1, stars: 1, suspicion: 30, finishHour: 26, credits: 100, runNights: 0, ...o });
const byId = (id: string): Achievement => list.find(a => a.id === id)!;

describe('employee record', () => {
  it('adds a night to the lifetime totals', () => {
    const { record } = addNight(emptyRecord(), night(), list);
    expect([record.nights, record.wins, record.souls, record.heaven, record.scares, record.credits]).toEqual([1, 1, 1, 1, 12, 100]);
    const lost = addNight(record, night({ won: false, why: 'daybreak', souls: 0, heaven: 0 }), list).record;
    expect([lost.nights, lost.losses, lost.lossesBy.daybreak]).toEqual([2, 1, 1]);
  });
  it('earns an achievement once, the night it is reached', () => {
    const first = addNight(emptyRecord(), night(), list);
    expect(first.earned.map(a => a.id)).toContain('back_to_work');
    expect(addNight(first.record, night(), list).earned.map(a => a.id)).not.toContain('back_to_work');
  });
  it('tests a feat on one night only', () => {
    expect(earns(byId('less_is_more'), emptyRecord(), night({ scares: 6 }))).toBe(true);
    expect(earns(byId('less_is_more'), emptyRecord(), night({ scares: 7 }))).toBe(false);
    expect(earns(byId('less_is_more'), emptyRecord(), night({ scares: 3, won: false }))).toBe(false);
    expect(earns(byId('early_finish'), emptyRecord(), night({ finishHour: 23.5 }))).toBe(true);
    expect(earns(byId('pip_passed'), emptyRecord(), night({ contractId: '17_the_exit_interview' }))).toBe(true);
  });
  it('counts losses by reason and endless runs', () => {
    let r = emptyRecord();
    for (let i = 0; i < 3; i++) r = addNight(r, night({ won: false, why: 'daybreak' }), list).record;
    expect(r.earned).toContain('sunrise');
    expect(addNight(r, night({ endless: true, runNights: 5 }), list).earned.map(a => a.id)).toContain('overtime');
  });
  it('reads a damaged save as zeros', () => {
    expect(readRecord(null)).toEqual(emptyRecord());
    const r = readRecord({ wins: 'lots', souls: 4, lossesBy: { fled: 2, x: 'y' }, earned: ['quota', 5] });
    expect([r.wins, r.souls, r.lossesBy, r.earned]).toEqual([0, 4, { fled: 2 }, ['quota']]);
  });
  it('lists achievements with unique ids, each with a test', () => {
    expect(new Set(list.map(a => a.id)).size).toBe(list.length);
    for (const a of list) expect(!!(a.total || a.lost || a.night)).toBe(true);
  });
});
