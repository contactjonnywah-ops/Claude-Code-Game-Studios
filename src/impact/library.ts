// The impact library: materials, objects and pair overrides, as data/impact_materials.json holds
// them. These types ARE the file's format, so their fields are snake_case like the file's keys.
// Every number's meaning and range is in FIELDS, which both the validator and the editor read.
// Design: design/gdd/impact-system.md

export const DEBRIS_KINDS = ['none', 'chip', 'shard', 'splinter', 'droplet'] as const;
export const MARK_KINDS = ['none', 'scratch', 'dent', 'crack', 'smear'] as const;
export type DebrisKind = (typeof DEBRIS_KINDS)[number];
export type MarkKind = (typeof MARK_KINDS)[number];

/** What a thing is made of. */
export interface Material {
  hardness: number;
  brittleness: number;
  sparks: number;
  sound: {
    pitch: number; ring_seconds: number; brightness: number; noise: number; scatter: number;
    /** Partial frequencies as multiples of the pitch. Uneven steps sound metallic. */
    overtones: number[];
  };
  debris: { kind: DebrisKind; color: string; size: number; amount: number; dust: number };
  mark: { kind: MarkKind; color: string; size: number };
}

/** A thing made of a material. Its form decides how freely the material can ring. */
export interface ImpactObject {
  label: string;
  material: string;
  size: number;
  ring: number;
  heft: number;
  face: number;
}

/** A hand-tuned pair. Only the values it names replace the blended ones. */
export interface Override {
  /** Two ids, in either order; each is a material's or an object's. Object ids win. */
  pair: [string, string];
  ring_seconds?: number;
  brightness?: number;
  noise?: number;
  thump?: number;
  scatter?: number;
  sparks?: number;
  debris?: number;
  dust?: number;
  mark?: MarkKind;
}

/** Thresholds, amounts and hard caps shared by every pair. */
export interface Settings {
  min_speed: number; full_speed: number; strength_curve: number; graze_weight: number;
  spark_min_hardness: number; sparks_per_hit: number; debris_per_hit: number; dust_per_hit: number;
  mark_threshold: number;
  scrape_min_speed: number; scrape_full_speed: number;
  scrape_particles_per_second: number; scrape_release_seconds: number;
  repeat_seconds: number;
  max_particles: number; max_marks: number; max_voices: number; max_scrapes: number;
}

export interface ImpactLibrary {
  version: 1;
  settings: Settings;
  materials: Record<string, Material>;
  objects: Record<string, ImpactObject>;
  overrides: Override[];
}

/** One number in the file: where it is, what the editor calls it, and its range. */
export interface Field { path: string; label: string; min: number; max: number; step: number }
const f = (path: string, label: string, min: number, max: number, step: number): Field => ({ path, label, min, max, step });

export const FIELDS = {
  material: [
    f('hardness', 'Hardness', 0, 1, 0.01),
    f('brittleness', 'Brittleness', 0, 1, 0.01),
    f('sparks', 'Sparks', 0, 1, 0.01),
    f('sound.pitch', 'Pitch (Hz)', 40, 4000, 10),
    f('sound.ring_seconds', 'Ring time (s)', 0.02, 4, 0.01),
    f('sound.brightness', 'Brightness', 0, 1, 0.01),
    f('sound.noise', 'Noise', 0, 1, 0.01),
    f('sound.scatter', 'Falling bits', 0, 1, 0.01),
    f('debris.size', 'Debris size (m)', 0.002, 0.08, 0.001),
    f('debris.amount', 'Debris amount', 0, 1, 0.01),
    f('debris.dust', 'Dust', 0, 1, 0.01),
    f('mark.size', 'Mark size (m)', 0.02, 1, 0.01),
  ],
  object: [
    f('size', 'Size (m)', 0.02, 5, 0.01),
    f('ring', 'Rings freely', 0, 1, 0.01),
    f('heft', 'Heft', 0, 1, 0.01),
    f('face', 'Flat face (m)', 0.005, 20, 0.005),
  ],
  override: [
    f('ring_seconds', 'Ring time (s)', 0.02, 4, 0.01),
    f('brightness', 'Brightness', 0, 1, 0.01),
    f('noise', 'Noise', 0, 1, 0.01),
    f('thump', 'Thump', 0, 1, 0.01),
    f('scatter', 'Falling bits', 0, 1, 0.01),
    f('sparks', 'Sparks at full strength', 0, 100, 1),
    f('debris', 'Debris at full strength', 0, 100, 1),
    f('dust', 'Dust at full strength', 0, 100, 1),
  ],
  settings: [
    f('min_speed', 'Quietest speed (m/s)', 0, 5, 0.05),
    f('full_speed', 'Full-strength speed (m/s)', 1, 100, 0.5),
    f('strength_curve', 'Strength curve', 0.2, 3, 0.05),
    f('graze_weight', 'Glancing weight', 0, 1, 0.01),
    f('spark_min_hardness', 'Hardness that sparks', 0, 0.99, 0.01),
    f('sparks_per_hit', 'Sparks per hit', 0, 100, 1),
    f('debris_per_hit', 'Debris per hit', 0, 100, 1),
    f('dust_per_hit', 'Dust per hit', 0, 100, 1),
    f('mark_threshold', 'Mark threshold', 0, 1, 0.01),
    f('scrape_min_speed', 'Slowest scrape (m/s)', 0, 5, 0.01),
    f('scrape_full_speed', 'Full scrape speed (m/s)', 0.1, 50, 0.1),
    f('scrape_particles_per_second', 'Scrape particles per second', 0, 500, 5),
    f('scrape_release_seconds', 'Scrape release (s)', 0.02, 1, 0.01),
    f('repeat_seconds', 'Repeat guard (s)', 0, 1, 0.01),
    f('max_particles', 'Particle cap', 1, 5000, 1),
    f('max_marks', 'Mark cap', 1, 500, 1),
    f('max_voices', 'Sound cap', 1, 64, 1),
    f('max_scrapes', 'Scrape sound cap', 1, 16, 1),
  ],
} satisfies Record<string, Field[]>;

type Dict = Record<string, unknown>;
const isDict = (v: unknown): v is Dict => typeof v === 'object' && v !== null && !Array.isArray(v);

/** Reads a dotted path, such as 'sound.pitch'. */
export function readPath(target: object, path: string): unknown {
  return path.split('.').reduce<unknown>((at, key) => (isDict(at) ? at[key] : undefined), target);
}

/** Writes a dotted path whose parents exist. */
export function writePath(target: object, path: string, value: unknown): void {
  const keys = path.split('.'), last = keys.pop()!;
  (keys.reduce<unknown>((at, key) => (at as Dict)[key], target) as Dict)[last] = value;
}

/**
 * Checks a parsed file and returns a deep copy of it, so later edits never reach the original.
 * Throws one Error that lists every problem, each with its place in the file.
 */
export function parseLibrary(raw: unknown): ImpactLibrary {
  const problems: string[] = [];
  const check = (at: string, value: unknown, fields: Field[], optional = false): void => {
    if (!isDict(value)) { problems.push(`${at}: missing or not an object`); return; }
    for (const { path, min, max } of fields) {
      const n = readPath(value, path);
      if (n === undefined && optional) continue;
      if (typeof n !== 'number' || !Number.isFinite(n) || n < min || n > max) {
        problems.push(`${at}.${path}: expected a number from ${min} to ${max}, found ${JSON.stringify(n)}`);
      }
    }
  };
  const oneOf = (at: string, value: unknown, kinds: readonly string[]): void => {
    if (!kinds.includes(value as string)) problems.push(`${at}: expected one of ${kinds.join(', ')}, found ${JSON.stringify(value)}`);
  };
  const color = (at: string, value: unknown): void => {
    if (typeof value !== 'string' || !/^#[0-9a-f]{6}$/i.test(value)) problems.push(`${at}: expected a colour such as #a3a099`);
  };

  if (!isDict(raw)) throw new Error('Impact library: the file is not a JSON object');
  if (raw.version !== 1) problems.push(`version: expected 1, found ${JSON.stringify(raw.version)}`);
  check('settings', raw.settings, FIELDS.settings);
  const settings = raw.settings;
  if (isDict(settings) && (settings.min_speed as number) >= (settings.full_speed as number)) {
    problems.push('settings.min_speed: must be below full_speed');
  }
  if (isDict(settings) && (settings.scrape_min_speed as number) >= (settings.scrape_full_speed as number)) {
    problems.push('settings.scrape_min_speed: must be below scrape_full_speed');
  }

  const materials = isDict(raw.materials) ? raw.materials : {};
  const objects = isDict(raw.objects) ? raw.objects : {};
  if (Object.keys(materials).length === 0) problems.push('materials: at least one is needed');
  if (!isDict(raw.objects)) problems.push('objects: missing or not an object');
  for (const [id, m] of Object.entries(materials)) {
    const at = `materials.${id}`;
    check(at, m, FIELDS.material);
    if (!isDict(m)) continue;
    oneOf(`${at}.debris.kind`, readPath(m, 'debris.kind'), DEBRIS_KINDS);
    oneOf(`${at}.mark.kind`, readPath(m, 'mark.kind'), MARK_KINDS);
    color(`${at}.debris.color`, readPath(m, 'debris.color'));
    color(`${at}.mark.color`, readPath(m, 'mark.color'));
    const over = readPath(m, 'sound.overtones');
    if (!Array.isArray(over) || over.length < 1 || over.length > 12 || !over.every(n => typeof n === 'number' && n > 0 && n <= 40)) {
      problems.push(`${at}.sound.overtones: expected 1 to 12 numbers from 0 to 40`);
    }
  }
  for (const [id, o] of Object.entries(objects)) {
    const at = `objects.${id}`;
    check(at, o, FIELDS.object);
    if (!isDict(o)) continue;
    if (typeof o.label !== 'string' || !o.label) problems.push(`${at}.label: missing`);
    if (!Object.hasOwn(materials, String(o.material))) problems.push(`${at}.material: no material called ${JSON.stringify(o.material)}`);
    if (Object.hasOwn(materials, id)) problems.push(`${at}: a material has the same id`);
  }
  if (!Array.isArray(raw.overrides)) problems.push('overrides: missing or not a list');
  else raw.overrides.forEach((o: unknown, i) => {
    const at = `overrides[${i}]`;
    check(at, o, FIELDS.override, true);
    if (!isDict(o)) return;
    if (o.mark !== undefined) oneOf(`${at}.mark`, o.mark, MARK_KINDS);
    if (!Array.isArray(o.pair) || o.pair.length !== 2) { problems.push(`${at}.pair: expected two ids`); return; }
    for (const id of o.pair) {
      if (!Object.hasOwn(materials, String(id)) && !Object.hasOwn(objects, String(id))) {
        problems.push(`${at}.pair: nothing is called ${JSON.stringify(id)}`);
      }
    }
  });
  if (problems.length) throw new Error(`Impact library: ${problems.length} problem(s)\n${problems.join('\n')}`);
  return structuredClone(raw) as unknown as ImpactLibrary;
}
