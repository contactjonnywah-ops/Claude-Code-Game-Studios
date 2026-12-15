// Voice script: stable, unique file names for every spoken line (src/game/voice.ts).
import { describe, expect, it } from 'vitest';
import { asideKey, asideKeyOf, reviewerOf, spokenOf, voiceLines, type VoiceContract, type VoiceSource, type VoiceVictim } from '../../src/game/voice';
import mortimer from '../../data/mortimer.json';
import reviews from '../../data/reviews.json';

const contracts = Object.values(import.meta.glob<VoiceContract>('../../data/contracts/*.json', { eager: true, import: 'default' }));
const victims = Object.values(import.meta.glob<VoiceVictim>('../../data/victims/*.json', { eager: true, import: 'default' }));
const src = mortimer as unknown as VoiceSource;
const notes = Object.fromEntries(Object.entries(reviews).filter(([k]) => !k.startsWith('_'))) as Record<string, Record<string, string>>;

describe('voice lines', () => {
  const lines = voiceLines(src, contracts, victims, notes);
  it('gives every line its own file name', () => {
    expect(new Set(lines.map(l => l.key)).size).toBe(lines.length);
    for (const l of lines) expect(l.key).toMatch(/^[a-z0-9_]+\/[a-z0-9_-]+$/);
  });
  it('covers every aside, memo note, opening, review note and reaper line', () => {
    const asides = Object.values(src.lines).flat().length, memo = Object.values(src.memo).flat().length;
    const openings = contracts.filter(c => c.opening).length, reapers = victims.filter(v => v.reaperLine).length;
    expect(lines.filter(l => l.key.startsWith('mortimer/')).length).toBe(asides);
    expect(lines.filter(l => l.key.startsWith('memo/')).length).toBe(memo);
    expect(lines.filter(l => l.key.endsWith('-opening')).length).toBe(openings);
    expect(lines.filter(l => l.key.startsWith('review/')).length).toBe(Object.values(notes).reduce((n, r) => n + Object.keys(r).length, 0));
    expect(lines.map(l => l.key)).toContain('review/hr-daybreak');
    expect(lines.map(l => l.key)).toContain('review/prudence-recalled');
    expect(lines.filter(l => l.key.startsWith('reaper/')).length).toBe(reapers);
  });
  it('never asks the actor to say a placeholder', () => {
    for (const l of lines) expect(l.text).not.toContain('{name}');
  });
  it('finds an aside by its line as written', () => {
    const [event, list] = Object.entries(src.lines)[0];
    expect(asideKeyOf(src, event, list[1])).toBe(asideKey(event, 1));
    expect(asideKeyOf(src, event, 'not a line')).toBeNull();
    const named = Object.values(src.lines).flat().find(l => l.includes('{name}'))!;
    expect(spokenOf(src, named)).not.toContain('{name}');
  });
});

describe('reviewerOf', () => {
  it('has HR sign act one and Prudence Vale act two on and every endless night', () => {
    expect(reviewerOf(1, false)).toBe('hr');
    expect(reviewerOf(undefined, false)).toBe('hr');
    expect(reviewerOf(2, false)).toBe('prudence');
    expect(reviewerOf(3, false)).toBe('prudence');
    expect(reviewerOf(undefined, true)).toBe('prudence');
  });
  it('gives both reviewers a note for every way to lose', () => {
    expect(Object.keys(notes.prudence).sort()).toEqual(Object.keys(notes.hr).sort());
  });
});
