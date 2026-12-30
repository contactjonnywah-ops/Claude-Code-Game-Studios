// The live editor: sliders for the pair on the bench, written straight into the library.

import { FIELDS, DEBRIS_KINDS, MARK_KINDS, readPath, writePath, type Field } from '../impact/library';
import { parseLibrary, type ImpactLibrary, type Override } from '../impact';

/** Set when the page is hosted on claude.ai, whose frame blocks ordinary downloads. */
const hosted = (window as { claude?: { use(name: 'downloads'): Promise<{ save(file: { filename: string; data: string }): Promise<unknown> } | null> } }).claude;
const el = <T extends HTMLElement>(id: string): T => document.getElementById(id) as T;
const title = (id: string): string => id[0].toUpperCase() + id.slice(1).replaceAll('_', ' ');
const amount = (n: number, step: number): string => n.toFixed(step >= 1 ? 0 : step >= 0.1 ? 1 : step >= 0.01 ? 2 : 3);

function make<K extends keyof HTMLElementTagNameMap>(tag: K, props: Partial<HTMLElementTagNameMap[K]> = {}, ...children: (Node | string)[]): HTMLElementTagNameMap[K] {
  const node = Object.assign(document.createElement(tag), props);
  node.append(...children);
  return node;
}

/** Fills a select, keeping the choice when it is still there. */
export function fill(select: HTMLSelectElement, options: [string, string][], value = select.value): void {
  select.replaceChildren(...options.map(([v, text]) => new Option(text, v)));
  if (options.some(([v]) => v === value)) select.value = value;
}

export class Editor {
  private readonly subject = el<HTMLSelectElement>('subject');
  private readonly fields = el<HTMLDivElement>('fields');
  private readonly original: ImpactLibrary;
  private pair: [string, string] = ['', ''];

  /** `changed` runs after each edit; `replaced` runs when a whole library takes over. */
  constructor(public library: ImpactLibrary, private readonly changed: () => void, private readonly replaced: () => void) {
    this.original = structuredClone(library);
    this.subject.addEventListener('change', () => this.build());
    el('save').addEventListener('click', () => void this.save());
    el('load').addEventListener('click', () => el('file').click());
    el('reset').addEventListener('click', () => { this.replace(structuredClone(this.original)); this.say('Back to the values this page started with.'); });
    el<HTMLInputElement>('file').addEventListener('change', async e => {
      const input = e.target as HTMLInputElement, file = input.files?.[0];
      if (file) this.load(await file.text(), file.name);
      input.value = ''; // so the same file can be chosen again
    });
  }

  /** Points the editor at the pair on the bench. */
  show(striker: string, target: string): void {
    const { objects } = this.library, materials = [...new Set([objects[striker].material, objects[target].material])];
    this.pair = [materials[0], materials[1] ?? materials[0]];
    fill(this.subject, [
      ...materials.map((m): [string, string] => [`material:${m}`, `Material: ${title(m)}`]),
      ['pair', `Pair: ${title(this.pair[0])} on ${this.pair[1]}`],
      ...[...new Set([striker, target])].map((o): [string, string] => [`object:${o}`, `Object: ${objects[o].label}`]),
      ['settings', 'Every pair'],
    ]);
    this.build();
  }

  /** Reads a library from text. On a bad file, says what is wrong and keeps the current one. */
  load(text: string, name: string): void {
    try {
      this.replace(parseLibrary(JSON.parse(text)));
      this.say(`Loaded ${name}.`);
    } catch (e) {
      this.say(`${name} was not loaded. ${(e as Error).message}`, true);
    }
  }

  private async save(): Promise<void> {
    const data = `${JSON.stringify(this.library, null, 2)}\n`, filename = 'impact_materials.json';
    try {
      if (hosted) {
        const downloads = await hosted.use('downloads');
        if (!downloads) throw new Error('This view does not allow downloads.');
        await downloads.save({ filename, data });
      } else {
        const url = URL.createObjectURL(new Blob([data], { type: 'application/json' }));
        make('a', { href: url, download: filename }).click();
        setTimeout(() => URL.revokeObjectURL(url), 1000);
      }
      this.say(`Saved ${filename}. Put it in the data folder to make it the default.`);
    } catch (e) {
      this.say(`The file was not saved. ${(e as Error).message ?? ''}`, true);
    }
  }

  private replace(library: ImpactLibrary): void { this.library = library; this.replaced(); }
  private say(text: string, bad = false): void {
    const p = el('message');
    p.textContent = text;
    p.classList.toggle('bad', bad);
  }

  private build(): void {
    const [kind, id] = this.subject.value.split(':');
    if (kind === 'material') this.buildMaterial(id);
    else if (kind === 'object') this.fields.replaceChildren(...this.sliders(this.library.objects[id], FIELDS.object));
    else if (kind === 'settings') {
      this.fields.replaceChildren(make('p', { className: 'note', textContent: 'These apply to all materials.' }),
        ...this.sliders(this.library.settings, FIELDS.settings.filter(f => !f.path.startsWith('max_'))));
    } else this.buildPair();
  }

  private buildMaterial(id: string): void {
    const m = this.library.materials[id], within = (part: string): Field[] => FIELDS.material.filter(f => f.path.startsWith(part));
    const heading = (textContent: string): HTMLElement => make('h3', { textContent });
    this.fields.replaceChildren(
      heading('Surface'), ...this.sliders(m, FIELDS.material.filter(f => !f.path.includes('.'))),
      heading('Sound'), ...this.sliders(m, within('sound.')),
      heading('Debris'), this.choice('Debris type', DEBRIS_KINDS, m.debris.kind, v => { m.debris.kind = v; }),
      this.color('Debris colour', m.debris.color, v => { m.debris.color = v; }), ...this.sliders(m, within('debris.')),
      heading('Mark'), this.choice('Mark type', MARK_KINDS, m.mark.kind, v => { m.mark.kind = v; }),
      this.color('Mark colour', m.mark.color, v => { m.mark.color = v; }), ...this.sliders(m, within('mark.')),
    );
  }

  /** Each value of a pair is blended until its box is ticked. */
  private buildPair(): void {
    const [a, b] = this.pair, { overrides, materials } = this.library;
    let own = overrides.find(o => (o.pair[0] === a && o.pair[1] === b) || (o.pair[0] === b && o.pair[1] === a));
    const start: Partial<Record<string, number>> = {
      ring_seconds: Math.max(materials[a].sound.ring_seconds, materials[b].sound.ring_seconds),
      brightness: Math.max(materials[a].sound.brightness, materials[b].sound.brightness),
      noise: (materials[a].sound.noise + materials[b].sound.noise) / 2, thump: 0.5, scatter: 0.3, sparks: 10, debris: 15, dust: 10,
    };
    const set = (path: string, on: boolean, value: unknown): void => {
      if (on) {
        if (!own) { own = { pair: [a, b] }; overrides.push(own); }
        writePath(own, path, value);
      } else if (own) {
        delete own[path as keyof Override];
        if (Object.keys(own).length === 1) { overrides.splice(overrides.indexOf(own), 1); own = undefined; }
      }
      this.changed();
      this.build();
    };
    const tick = (path: string, label: string, value: unknown): HTMLElement => {
      const box = make('input', { type: 'checkbox', checked: own !== undefined && readPath(own, path) !== undefined });
      box.addEventListener('change', () => { set(path, box.checked, value); });
      return make('label', { className: 'check' }, box, label);
    };
    const rows = FIELDS.override.flatMap(field => [tick(field.path, field.label, start[field.path]),
      ...(own && readPath(own, field.path) !== undefined ? this.sliders(own, [field], true) : [])]);
    rows.push(tick('mark', 'Mark type', 'scratch'));
    if (own?.mark !== undefined) { const o = own; rows.push(this.choice('Mark type', MARK_KINDS, own.mark, v => { o.mark = v; })); }
    this.fields.replaceChildren(make('p', { className: 'note', textContent: 'Tick a value to tune it by hand. The rest are blended from the two materials.' }), ...rows);
  }

  /** `named` rows already have their label above them. */
  private sliders(target: object, fields: Field[], named = false): HTMLElement[] {
    return fields.map(({ path, label, min, max, step }) => {
      const value = readPath(target, path) as number;
      const out = make('output', { textContent: amount(value, step) });
      const input = make('input', { type: 'range', min: `${min}`, max: `${max}`, step: `${step}` });
      input.value = `${value}`;
      input.dataset.path = path;
      if (named) input.ariaLabel = `${label}, value`;
      input.addEventListener('input', () => {
        writePath(target, path, input.valueAsNumber);
        out.textContent = amount(input.valueAsNumber, step);
        this.changed();
      });
      return named ? make('div', { className: 'beside' }, input, out)
        : make('label', { className: 'slider' }, make('span', { textContent: label }), out, input);
    });
  }

  private choice<T extends string>(label: string, kinds: readonly T[], value: T, write: (v: T) => void): HTMLElement {
    const select = make('select');
    fill(select, kinds.map(k => [k, title(k)]), value);
    select.addEventListener('change', () => { write(select.value as T); this.changed(); });
    return make('label', { className: 'choice' }, label, select);
  }

  private color(label: string, value: string, write: (v: string) => void): HTMLElement {
    const input = make('input', { type: 'color', value });
    input.addEventListener('input', () => { write(input.value); this.changed(); });
    return make('label', { className: 'choice' }, label, input);
  }
}
