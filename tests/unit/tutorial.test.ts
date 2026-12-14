import { describe, expect, it } from 'vitest';
import data from '../../data/tutorial.json';
import { Tutorial, type TutorialData } from '../../src/game/tutorial';

const tut = (): Tutorial => new Tutorial(data as TutorialData);

describe('Tutorial', () => {
  it('starts on the first step and waits for its flag', () => {
    const t = tut();
    expect(t.step?.id).toBe('move');
    t.happen('scare', 0);
    expect(t.step?.id).toBe('move');
    t.happen('near', 1);
    expect(t.step?.id).toBe('move'); // near, but has not moved yet
    t.happen('moved', 1);
    // 'scare' already happened, so its step is passed straight away.
    expect(t.step?.id).toBe('wait');
  });

  it('uses touch wording on a phone', () => {
    const t = tut();
    expect(t.text(0, true)).toMatch(/Tap the floor/);
    expect(t.text(0, false)).toMatch(/WASD/);
  });

  it('shows a tip once, for tipSeconds, only after the step it waits for', () => {
    const t = tut();
    t.happen('rushed', 0);
    expect(t.tip).toBeNull(); // before the first scare step is done
    t.happen('near', 1); t.happen('moved', 1); t.happen('scare', 2); t.happen('rushed', 3);
    expect(t.text(4, false)).toMatch(/Too soon/);
    expect(t.text(3 + data.tipSeconds + 0.1, false)).toMatch(/hold back/);
    t.happen('rushed', 20);
    expect(t.text(21, false)).toMatch(/hold back/);
  });

  it('queues two tips that happen together', () => {
    const t = tut();
    for (const f of ['near', 'moved', 'scare']) t.happen(f, 0);
    t.happen('rushed', 1); t.happen('flight', 1);
    expect(t.text(2, false)).toMatch(/Too soon/);
    expect(t.text(1 + data.tipSeconds + 0.1, false)).toMatch(/Flight's climbing/);
  });

  it('finishes when every step is done', () => {
    const t = tut();
    for (const s of data.steps) for (const f of s.done) t.happen(f, 0);
    expect(t.finished).toBe(true);
    expect(t.text(100, false)).toBeNull();
  });
});
