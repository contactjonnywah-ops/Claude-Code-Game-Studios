// Vitest: Final Destination prototype rules (src/game/hazards.ts).
import { describe, expect, it } from 'vitest';
import { creativity, judgeDeath, nerveOf, pickSentence, springOutcome, type HazardDef, type CreativityRules, type NerveCuts, type Sentence } from '../../src/game/hazards';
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
    const bookcase = hazards.find(h => h.id === 'bookcase')!;
    expect(bookcase.needs).toBe('rattled');
    expect(springOutcome(bookcase, 'rattled', false)).toBe('hit');
    expect(springOutcome(bookcase, 'panicking', false)).toBe('hit');
    expect(springOutcome(bookcase, 'jumpy', false)).toBe('near-miss');
    expect(springOutcome(bookcase, 'calm', false)).toBe('noticed');
  });
  it('needs a victim one step more rattled after a near miss', () => {
    expect(clock.needs).toBe('jumpy');
    expect(springOutcome(clock, 'jumpy', true)).toBe('near-miss');
    expect(springOutcome(clock, 'rattled', true)).toBe('hit');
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
  const rules = data.creativity as unknown as CreativityRules;
  it('pays creativity for any prop death: the prop, then near misses, herding, set dressing and the request', () => {
    const plain = creativity({ hazard: clock, nearMisses: 0, herded: false, otherRigged: 0, request: 'wrong' }, rules);
    expect(plain.total).toBe(clock.flair);
    expect(plain.stars).toBe(1);
    const fancy = creativity({ hazard: clock, nearMisses: 9, herded: true, otherRigged: 2, request: 'exact' }, rules);
    expect(fancy.total).toBe(clock.flair + rules.maxNearMisses * rules.nearMiss + rules.herded + 2 * rules.setDressing + rules.requested);
    expect(fancy.parts.map(p => p.label)).toEqual([clock.name, `${rules.maxNearMisses} near misses first`, 'Herded into it', 'Set dressing (2 more rigged)', 'As the file requested']);
    expect(fancy.stars).toBe(3);
    const late = creativity({ hazard: clock, nearMisses: 0, herded: false, otherRigged: 0, request: 'late' }, rules);
    expect(late.total).toBe(clock.flair + rules.requestedLate);
  });
  it('gives every prop some flair, and more for the harder ones', () => {
    for (const h of hazards) expect(h.flair).toBeGreaterThan(0);
    const bookcase = hazards.find(h => h.id === 'bookcase')!;
    expect(Math.max(...hazards.map(h => h.flair))).toBe(bookcase.flair);
  });
});
