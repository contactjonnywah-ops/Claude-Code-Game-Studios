// Vitest: Final Destination prototype rules (src/game/hazards.ts).
import { describe, expect, it } from 'vitest';
import { judgeDeath, nerveOf, pickSentence, springOutcome, type HazardDef, type NerveCuts, type Sentence } from '../../src/game/hazards';
import data from '../../data/hazards.json';

const cuts = data.nerve as NerveCuts;
const hazards = data.houses.house as HazardDef[];
const clock = hazards.find(h => h.id === 'clock')!;
const sentences = data.sentences['01_nervous_accountant'] as Sentence[];

describe('Final Destination prototype', () => {
  it('reads fright as a nerve state', () => {
    expect([0, cuts.jumpy, cuts.rattled, cuts.panicking].map(f => nerveOf(f, cuts))).toEqual(['calm', 'jumpy', 'rattled', 'panicking']);
  });
  it('springs on the careless, nearly misses the nearly careless, and is noticed by the careful', () => {
    expect(springOutcome(clock, 'rattled', false)).toBe('hit');
    expect(springOutcome(clock, 'panicking', false)).toBe('hit');
    expect(springOutcome(clock, 'jumpy', false)).toBe('near-miss');
    expect(springOutcome(clock, 'calm', false)).toBe('noticed');
  });
  it('needs a victim one step more rattled after a near miss', () => {
    expect(springOutcome(clock, 'rattled', true)).toBe('near-miss');
    expect(springOutcome(clock, 'panicking', true)).toBe('hit');
  });
  it('judges the death against the sentence', () => {
    const s = sentences[0];
    expect(judgeDeath(s, 'clock', 24.5)).toBe('exact');
    expect(judgeDeath(s, 'clock', 25.5)).toBe('late');
    expect(judgeDeath(s, 'puddle', 23)).toBe('wrong');
  });
  it('picks a sentence by id or by the roll', () => {
    expect(pickSentence(sentences, 0.99, 'clock').id).toBe('clock');
    expect(pickSentence(sentences, 0.99).id).toBe(sentences[sentences.length - 1].id);
    expect(pickSentence(sentences, 0).id).toBe(sentences[0].id);
  });
  it('gives every hazard a unique id and every sentence a real hazard', () => {
    expect(new Set(hazards.map(h => h.id)).size).toBe(hazards.length);
    for (const s of sentences) for (const id of s.hazards) expect(hazards.some(h => h.id === id)).toBe(true);
  });
});
