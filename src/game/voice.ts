// Voice lines (Jonny records them in ElevenLabs): every spoken line in the game gets a stable file
// name under assets/audio/voice/, and the game plays the file when the line shows, if it exists.
// voiceLines() is the full script, so tools/voice/script.mjs and the game agree on the names.
// Pure; tested in tests/unit/voice.test.ts.

/** Mortimer's lines (data/mortimer.json), the bits this module reads. */
export interface VoiceSource {
  lines: Record<string, string[]>;
  intro: { letter: string; reply: string };
  letters?: Record<string, { letter: string; reply: string }>;
  memo: Record<string, string[]>;
  /** What he says aloud for a line with {name} in it. */
  spoken?: Record<string, string>;
}
export interface VoiceContract { id: string; number: number; title: string; opening?: string; epilogue?: string; letter?: string }
export interface VoiceVictim { id: string; name: string; reaperLine?: string }

/** One line to record: its file (without .mp3), who says it, the words, and where it is heard. */
export interface VoiceLine { key: string; speaker: string; text: string; where: string }

/** File name for an aside: mortimer/<event>-<n>, n counting from 1 in the event's list. */
export const asideKey = (event: string, index: number): string => `mortimer/${event}-${index + 1}`;
/** The aside's file for the line as written in data (the template, before {name} is filled in). */
export function asideKeyOf(src: VoiceSource, event: string, raw: string): string | null {
  const i = src.lines[event]?.indexOf(raw) ?? -1;
  return i < 0 ? null : asideKey(event, i);
}
/** What he says aloud for a line (the spoken form of a {name} line, else the line). */
export const spokenOf = (src: VoiceSource, raw: string): string => src.spoken?.[raw] ?? raw;
export const openingKey = (contractId: string): string => `contracts/${contractId}-opening`;
export const epilogueKey = (contractId: string): string => `contracts/${contractId}-epilogue`;
export const replyKey = (letter: string): string => `letters/${letter}-reply`;
export const letterKey = (letter: string): string => `letters/${letter}-letter`;
export const memoKey = (outcome: string, index: number): string => `memo/${outcome}-${index + 1}`;
export const reaperKey = (victimId: string): string => `reaper/${victimId}`;
export const reviewKey = (who: string, why: string): string => `review/${who}-${why}`;
/** Who signs the performance review: HR in act one, Prudence Vale from act two and in endless runs. */
export const reviewerOf = (act: number | undefined, endless: boolean): 'hr' | 'prudence' => endless || (act ?? 1) >= 2 ? 'prudence' : 'hr';
/** Speaker names for the review notes, as the script lists them. */
export const REVIEWERS: Record<string, string> = { hr: 'HR (the recall-notice voice)', prudence: 'Prudence Vale (American mean girl)' };

/** The body of a letter as read aloud: the heading line is dropped. */
const letterBody = (letter: string): string => letter.split('\n\n').slice(1).join('\n\n');

/** Every line to record, in the order a player meets them. reviews: each reviewer's notes by loss reason. */
export function voiceLines(src: VoiceSource, contracts: VoiceContract[], victims: VoiceVictim[], reviews: Record<string, Record<string, string>>): VoiceLine[] {
  const out: VoiceLine[] = [];
  out.push({ key: replyKey('intro'), speaker: 'Mortimer', text: src.intro.reply, where: 'His reply to the recall notice, before contract 1 (the notice itself is hr-recall-letter.mp3)' });
  for (const c of [...contracts].sort((a, b) => a.number - b.number)) {
    if (c.letter && src.letters?.[c.letter]) {
      out.push({ key: letterKey(c.letter), speaker: c.letter === 'act3' ? 'Prudence Vale' : 'Letter (Eternal Holdings)', text: letterBody(src.letters[c.letter].letter), where: `Letter before contract ${c.number}` });
      out.push({ key: replyKey(c.letter), speaker: 'Mortimer', text: src.letters[c.letter].reply, where: `His reply, before contract ${c.number}` });
    }
    if (c.opening) out.push({ key: openingKey(c.id), speaker: 'Mortimer', text: c.opening, where: `Start of contract ${c.number}, ${c.title}` });
    if (c.epilogue) out.push({ key: epilogueKey(c.id), speaker: 'Narrator', text: c.epilogue, where: `Results memo after contract ${c.number}` });
  }
  for (const [event, lines] of Object.entries(src.lines)) lines.forEach((l, i) =>
    out.push({ key: asideKey(event, i), speaker: 'Mortimer', text: spokenOf(src, l), where: `Aside: ${event.replaceAll('_', ' ')}` }));
  for (const [outcome, lines] of Object.entries(src.memo)) lines.forEach((l, i) =>
    out.push({ key: memoKey(outcome, i), speaker: 'Mortimer', text: l, where: `His note on the memo: ${outcome}` }));
  for (const [who, notes] of Object.entries(reviews)) for (const [why, text] of Object.entries(notes))
    out.push({ key: reviewKey(who, why), speaker: REVIEWERS[who] ?? who, text, where: `Performance review: ${why} (${who === 'hr' ? 'contracts 1-7' : 'contract 8 on, and endless'})` });
  for (const v of victims) if (v.reaperLine) out.push({ key: reaperKey(v.id), speaker: 'The Reaper', text: v.reaperLine, where: `Death scene: ${v.name}` });
  return out;
}
