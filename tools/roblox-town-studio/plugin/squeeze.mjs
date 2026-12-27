// Packs grey pictures into text for Surface.luau: each point is guessed from its neighbours, and only the error is kept, in as few bits as its chance allows.
export const LEVELS = 64;
export function squeeze(pictures) { // [{ size, grey: numbers 0 to LEVELS - 1 }]
  const out = [], P = new Uint16Array(8 * 32).fill(1024); let low = 0, range = 0xffffffff, cache = 0, more = 0, first = true;
  const shift = () => { if (low < 0xff000000 || low >= 2 ** 32) { const up = low >= 2 ** 32 ? 1 : 0; if (!first) out.push(cache + up & 255); first = false; for (; more; more--) out.push(255 + up & 255); cache = Math.floor(low / 2 ** 24) & 255; } else more++; low = (low % 2 ** 24) * 256; };
  const put = (i, bit) => { const b = (range >>> 11) * P[i]; if (bit) { low += b; range -= b; P[i] -= P[i] >> 5; } else { range = b; P[i] += 2048 - P[i] >> 5; } while (range < 2 ** 24) { range *= 256; shift(); } };
  for (const { size: n, grey: g } of pictures) for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    const a = x ? g[y * n + x - 1] : 32, b = y ? g[(y - 1) * n + x] : a, c = x && y ? g[(y - 1) * n + x - 1] : b, guess = c >= Math.max(a, b) ? Math.min(a, b) : c <= Math.min(a, b) ? Math.max(a, b) : a + b - c;
    const at = Math.min(7, Math.abs(a - c) + Math.abs(b - c)) * 32, e = g[y * n + x] - guess; put(at, e ? 1 : 0); if (!e) continue; put(at + 1, e < 0 ? 1 : 0); let k = 0; for (let m = Math.abs(e) - 1; m > 0; m--) { put(at + 2 + Math.min(k, 29), 1); k++; } put(at + 2 + Math.min(k, 29), 0);
  }
  for (let i = 0; i < 5; i++) shift(); while (out.length % 3) out.push(0);
  let text = ''; for (let i = 0; i < out.length; i += 3) { const v = out[i] * 65536 + out[i + 1] * 256 + out[i + 2]; for (const k of [262144, 4096, 64, 1]) text += String.fromCharCode(48 + Math.floor(v / k) % 64); } return text;
}
