// Act two client requirements (src/game/twists.ts).
import { describe, expect, it } from 'vitest';
import { capFright, cappedTier, deathCap, endHour, forbidden, isTarget, roomMult, type Twist } from '../../src/game/twists';

const knock = { id: 'knock', tier: 1, types: ['sound'] };
const touch = { id: 'touch', tier: 3, types: ['touch'] };
const nightmare = { id: 'nightmare', tier: 5, types: ['illusion'] };

describe('forbidden', () => {
  it('allows everything with no twist', () => {
    expect(forbidden(undefined, nightmare, {})).toBeNull();
  });
  it('bans abilities by scare type and by id', () => {
    const t: Twist = { bannedTypes: ['sound'], banned: ['touch'] };
    expect(forbidden(t, knock, {})).toBe('banned');
    expect(forbidden(t, touch, {})).toBe('banned');
    expect(forbidden(t, nightmare, {})).toBeNull();
  });
  it('locks abilities above the tier cap', () => {
    const t: Twist = { maxTier: 3 };
    expect(forbidden(t, touch, {})).toBeNull();
    expect(forbidden(t, nightmare, {})).toBe('tier');
  });
  it('stops an ability once it has been used maxUses times', () => {
    const t: Twist = { maxUses: 2 };
    expect(forbidden(t, knock, { knock: 1 })).toBeNull();
    expect(forbidden(t, knock, { knock: 2 })).toBe('used');
  });
});

describe('the night under a twist', () => {
  it('holds the tier at the cap', () => {
    expect(cappedTier({ maxTier: 3 }, 5)).toBe(3);
    expect(cappedTier({ maxTier: 3 }, 2)).toBe(2);
    expect(cappedTier(undefined, 5)).toBe(5);
  });
  it('ends at the deadline when it is before dawn', () => {
    expect(endHour({ deadline: 27 }, 30)).toBe(27);
    expect(endHour({}, 30)).toBe(30);
  });
  it('spares the victims the client named', () => {
    const t: Twist = { spare: ['wendy_oddie'] };
    expect(isTarget(t, 'wendy_oddie')).toBe(false);
    expect(isTarget(t, 'nigel_oddie')).toBe(true);
  });
  it('holds fright below Dead outside the death room', () => {
    const t: Twist = { deathRoom: 'Kitchen' };
    expect(capFright(t, 100, 'Hall')).toBe(deathCap);
    expect(capFright(t, 100, 'Kitchen')).toBe(100);
    expect(capFright(t, 50, 'Hall')).toBe(50);
    expect(capFright(undefined, 100, 'Hall')).toBe(100);
  });
  it('multiplies fright in the death room only', () => {
    const t: Twist = { deathRoom: 'Kitchen', roomBonus: 2 };
    expect(roomMult(t, 'Kitchen')).toBe(2);
    expect(roomMult(t, 'Hall')).toBe(1);
    expect(roomMult(undefined, 'Kitchen')).toBe(1);
  });
});

describe('act two contract files', () => {
  const contracts = Object.values(import.meta.glob<{ id: string; victims?: string[]; victim?: string; next: string | null; twist?: Twist; house?: string }>('../../data/contracts/*.json', { eager: true, import: 'default' }));
  const victims = import.meta.glob<{ id: string; routine: { room: string }[] }>('../../data/victims/*.json', { eager: true, import: 'default' });
  const houses = import.meta.glob<{ floors: { rooms: { name: string }[] }[] }>('../../data/houses/*.json', { eager: true, import: 'default' });
  const home = import.meta.glob<{ floors: { rooms: { name: string }[] }[] }>('../../data/house.json', { eager: true, import: 'default' });
  it('chains every contract to one that exists', () => {
    for (const c of contracts) if (c.next) expect(contracts.map(k => k.id)).toContain(c.next);
  });
  it('names real victims, spares only household members, and routines use the house rooms', () => {
    for (const c of contracts) {
      const ids = c.victims ?? [c.victim!];
      const house = c.house ? houses[`../../data/houses/${c.house}.json`] : Object.values(home)[0];
      const rooms = house.floors.flatMap(f => f.rooms.map(r => r.name));
      for (const id of ids) {
        const v = victims[`../../data/victims/${id}.json`];
        expect(v, id).toBeDefined();
        for (const s of v.routine) expect(rooms, `${id} ${s.room}`).toContain(s.room);
      }
      for (const id of c.twist?.spare ?? []) expect(ids).toContain(id);
      if (c.twist?.deathRoom) expect(rooms).toContain(c.twist.deathRoom);
      if (c.twist?.spare) expect(ids.some(id => isTarget(c.twist, id))).toBe(true);
    }
  });
});
