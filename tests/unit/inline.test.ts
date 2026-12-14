import { describe, expect, it } from 'vitest';
import { loadable } from '../../src/game/inline';

describe('loadable', () => {
  it('leaves ordinary URLs alone', () => {
    expect(loadable('/assets/gerald.glb')).toBe('/assets/gerald.glb');
  });
  it('turns a base64 data: URL into a blob: URL with the same bytes', async () => {
    const url = loadable('data:application/octet-stream;base64,AAEC');
    expect(url.startsWith('blob:')).toBe(true);
    const bytes = new Uint8Array(await (await fetch(url)).arrayBuffer());
    expect([...bytes]).toEqual([0, 1, 2]);
  });
});
