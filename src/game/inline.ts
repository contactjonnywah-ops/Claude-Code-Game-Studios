// The single-file build inlines models and sound as data: URLs, but the artifact viewer's security
// policy refuses to fetch data: URLs (connect-src allows blob:, not data:). So they are turned into
// blob: URLs before loading. Ordinary URLs (the dev server, a normal build) pass straight through.

/** A blob: URL holding a data: URL's bytes; any other URL unchanged. */
export function loadable(url: string): string {
  const m = /^data:([^;,]*)(;base64)?,(.*)$/s.exec(url);
  if (!m) return url;
  const bytes = m[2] ? Uint8Array.from(atob(m[3]), c => c.charCodeAt(0)) : new TextEncoder().encode(decodeURIComponent(m[3]));
  return URL.createObjectURL(new Blob([bytes], { type: m[1] || 'application/octet-stream' }));
}
