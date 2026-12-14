import { describe, expect, it } from 'vitest';
import house from '../../data/house.json';
import physics from '../../data/physics.json';
import { Pathfinder } from '../../src/navigation';
import type { HouseData } from '../../src/world';

interface DoorLike { a: string; b: string; at: number[]; to?: number[] }
const files = import.meta.glob('../../data/houses/*.json', { eager: true, import: 'default' });
const houses = { house, ...Object.fromEntries(Object.entries(files).map(([k, v]) => [k.split('/').pop()!.replace('.json', ''), v])) } as unknown as Record<string, HouseData & { doors: DoorLike[] }>;

describe('Pathfinder: every doorway can be walked to', () => {
  for (const [name, h] of Object.entries(houses)) {
    it(`${name}: from the middle of each room to each of its doorways`, () => {
      const nav = new Pathfinder(h, physics.nav);
      for (const d of h.doors) {
        for (const [room, at] of [[d.a, d.at], [d.b, d.to ?? d.at]] as const) {
          const f = h.floors.findIndex(fl => fl.rooms.some(r => r.name === room));
          const r = h.floors[f].rooms.find(x => x.name === room)!.rect;
          const from = { x: r[0] + r[2] / 2, z: r[1] + r[3] / 2 };
          const path = nav.plan(f, from, { x: at[0], z: at[1] });
          expect(path, `${name} ${room} to door ${d.a}/${d.b}`).not.toBeNull();
        }
      }
    });
  }

  // Heavy furniture stays where the house file puts it: no doorway may be shut off by it.
  for (const [name, h] of Object.entries(houses)) {
    it(`${name}: no heavy furniture blocks a doorway`, () => {
      const mass = physics.mass_by_kind as Record<string, number>;
      const boxes = (f: number): number[][] => h.floors[f].furniture.filter(x => x.kind in mass && (mass[x.kind] === 0 || mass[x.kind] >= physics.solid_mass)).map(x => {
        const turned = Math.round(((x.rot ?? 0) % 180) / 90) === 1, [cx, cz, w, d] = x.at, hw = (turned ? d : w) / 2, hd = (turned ? w : d) / 2;
        return [cx - hw, cz - hd, cx + hw, cz + hd];
      });
      const nav = new Pathfinder(h, physics.nav, y => boxes(Math.round(y / h.floorHeight)));
      for (const d of h.doors) {
        for (const [room, at] of [[d.a, d.at], [d.b, d.to ?? d.at]] as const) {
          const f = h.floors.findIndex(fl => fl.rooms.some(r => r.name === room));
          const r = h.floors[f].rooms.find(x => x.name === room)!.rect;
          // From the free spot nearest the room's middle.
          const tries = [[0.5, 0.5], [0.25, 0.25], [0.75, 0.75], [0.25, 0.75], [0.75, 0.25]].map(([u, v]) => ({ x: r[0] + r[2] * u, z: r[1] + r[3] * v }));
          const ok = tries.some(from => { const p = nav.plan(f, from, { x: at[0], z: at[1] }); return p !== null && p.length > 0; });
          expect(ok, `${name}: ${room} to door ${d.a}/${d.b}`).toBe(true);
        }
      }
    });
  }

  it('goes round furniture in the way rather than through it', () => {
    const box = [2, 2, 4, 3]; // a sofa across the living room
    const nav = new Pathfinder(houses.house, physics.nav, y => (y === 0 ? [box] : []));
    const path = nav.plan(0, { x: 3, z: 1 }, { x: 3, z: 4.5 })!;
    expect(path.length).toBeGreaterThan(1);
    for (const p of path) expect(p.x > box[0] - 0.2 && p.x < box[2] + 0.2 && p.z > box[1] - 0.2 && p.z < box[3] + 0.2).toBe(false);
    expect(path[path.length - 1]).toEqual({ x: 3, z: 4.5 });
  });
});
