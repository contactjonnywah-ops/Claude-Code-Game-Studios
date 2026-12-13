// Vitest: routines, the time format and doorway paths.
import { describe, expect, it } from 'vitest';
import house from '../../data/house.json';
import victim from '../../data/victims/gerald_finch.json';
import { currentStep, formatTime, parseTime, roomPath, type Door, type RoutineStep } from '../../src/game/routine';

const doors = house.doors as Door[];
const floorOf = (room: string): number => house.floors.findIndex(f => f.rooms.some(r => r.name === room));
const routine = victim.routine as RoutineStep[];

describe('time', () => {
  it('counts the hours after midnight on from 24', () => {
    expect(parseTime('21:00')).toBe(21);
    expect(parseTime('23:30')).toBe(23.5);
    expect(parseTime('01:15')).toBe(25.25);
    expect(formatTime(21)).toBe('9:00 pm');
    expect(formatTime(24.5)).toBe('12:30 am');
  });
  it('picks the routine step that has started', () => {
    expect(currentStep(routine, 21).activity).toBe(routine[0].activity);
    expect(currentStep(routine, parseTime(routine[1].time) + 0.01).activity).toBe(routine[1].activity);
    expect(currentStep(routine, 29).activity).toBe(routine[routine.length - 1].activity);
  });
});

describe('roomPath', () => {
  it('is empty inside one room', () => {
    expect(roomPath(doors, floorOf, 'Kitchen', 'Kitchen')).toEqual([]);
  });
  it('walks through the doorway between neighbours', () => {
    const p = roomPath(doors, floorOf, 'Living room', 'Kitchen')!;
    expect(p).toHaveLength(1);
    expect(p[0].floor).toBe(0);
  });
  it('climbs the stairs to reach a bedroom, both ends on their own floors', () => {
    const p = roomPath(doors, floorOf, 'Kitchen', 'Main bedroom')!;
    const floors = p.map(w => w.floor);
    expect(floors[0]).toBe(0);
    expect(floors[floors.length - 1]).toBe(1);
    expect(floors.indexOf(1)).toBeGreaterThan(0); // only after the stairs' foot
  });
  it('every room in the house can be reached from every other', () => {
    const names = house.floors.flatMap(f => f.rooms.map(r => r.name));
    for (const a of names) for (const b of names) expect(roomPath(doors, floorOf, a, b)).not.toBeNull();
  });
});
