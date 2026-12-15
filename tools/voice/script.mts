// Writes the voice script: every line to record in ElevenLabs, with its file name.
//   node --experimental-strip-types tools/voice/script.mts [out.md]
// Default output: assets/audio/voice/README.md. File names come from src/game/voice.ts.
import { readFileSync, readdirSync, writeFileSync, existsSync } from 'node:fs';
import { voiceLines } from '../../src/game/voice.ts';

const root = new URL('../../', import.meta.url).pathname;
const json = (p: string) => JSON.parse(readFileSync(root + p, 'utf8'));
const dir = (p: string) => readdirSync(root + p).filter(f => f.endsWith('.json')).map(f => json(p + f));
const reviews = Object.fromEntries(Object.entries(json('data/reviews.json')).filter(([k]) => !k.startsWith('_'))) as Record<string, Record<string, string>>;
const lines = voiceLines(json('data/mortimer.json'), dir('data/contracts/'), dir('data/victims/'), reviews);
const out = ['# Voice script', '',
  'Record each line and save it in `assets/audio/voice/` under exactly the file name given (folders included). The game plays a recording when its line shows and falls back to text when there is none. Clue lines have their own list in `assets/audio/clues/README.md`.', '',
  `${lines.length} lines. Speakers: ${[...new Set(lines.map(l => l.speaker))].join(', ')}.`, ''];
let speaker = '';
for (const l of [...lines].sort((a, b) => a.speaker.localeCompare(b.speaker))) {
  if (l.speaker !== speaker) { speaker = l.speaker; out.push('', `## ${speaker}`, ''); }
  const done = existsSync(`${root}assets/audio/voice/${l.key}.mp3`) ? ' (recorded)' : '';
  out.push(`- \`${l.key}.mp3\`${done}. ${l.where}.`, ...l.text.split('\n').map(x => (x.trim() ? `  > ${x}` : '  >')));
}
const file = process.argv[2] ?? `${root}assets/audio/voice/README.md`;
writeFileSync(file, out.join('\n') + '\n');
console.log(`${lines.length} lines -> ${file}`);
