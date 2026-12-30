// Vitest: reading the library file.
import { describe, expect, it } from 'vitest';
import data from '../../data/impact_materials.json';
import { parseLibrary } from '../../src/impact/library';

type Loose = { [key: string]: any }; // eslint-disable-line -- broken files on purpose
const broken = (edit: (file: Loose) => void): (() => unknown) => {
  const file = structuredClone(data) as Loose;
  edit(file);
  return () => parseLibrary(file);
};

describe('parseLibrary', () => {
  it('accepts the shipped file and returns a copy', () => {
    const library = parseLibrary(data);
    library.materials.metal.hardness = 0;
    expect(data.materials.metal.hardness).not.toBe(0);
  });

  it('survives being saved and loaded again', () => {
    expect(parseLibrary(JSON.parse(JSON.stringify(parseLibrary(data))))).toEqual(data);
  });

  it('lists every problem with its place', () => {
    const read = broken(f => { f.materials.wood.hardness = 7; delete f.materials.glass.sound.pitch; f.objects.sword.material = 'mithril'; });
    expect(read).toThrow(/3 problem/);
    expect(read).toThrow(/materials\.wood\.hardness/);
    expect(read).toThrow(/materials\.glass\.sound\.pitch/);
    expect(read).toThrow(/mithril/);
  });

  it.each<[string, (f: Loose) => void, RegExp]>([
    ['a pair that names nothing', f => { f.overrides[0].pair = ['metal', 'jelly']; }, /jelly/],
    ['an unknown debris type', f => { f.materials.wood.debris.kind = 'confetti'; }, /confetti/],
    ['a colour that is not one', f => { f.materials.wood.mark.color = 'red'; }, /mark\.color/],
    ['another version', f => { f.version = 2; }, /version/],
    ['an object sharing a material id', f => { f.objects.metal = f.objects.sword; }, /same id/],
    ['speeds the wrong way round', f => { f.settings.min_speed = 5; f.settings.full_speed = 2; }, /min_speed/],
  ])('refuses %s', (_name, edit, message) => { expect(broken(edit)).toThrow(message); });

  it('refuses what is not a library at all', () => {
    for (const junk of [null, 3, [], 'x', {}]) expect(() => parseLibrary(junk)).toThrow(/Impact library/);
  });
});
