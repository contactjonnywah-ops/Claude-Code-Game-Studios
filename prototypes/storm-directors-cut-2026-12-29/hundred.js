// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: how hard it is, the way home, and a hundred men =================
   The journey now ends at the pass instead of at a cut rope. After it stands a fight of its own: a hundred men in one night, from evening through the storm to dawn. */
const MODES = { story:{ name:'Story', life:6, time:1.5, says:'Six lives, and more time to answer a blade' }, samurai:{ name:'Samurai', life:3, time:1, says:'Three lives. As it is meant' }, one:{ name:'One cut', life:1, time:1, says:'One cut kills. Him, or you' } };
let mode = 'samurai'; try { const m = localStorage.getItem('storm-cut-mode'); if (MODES[m]) mode = m; } catch {}
const PARRY = tune.parry_time, EXACT = tune.perfect; function setMode(m) { mode = m; try { localStorage.setItem('storm-cut-mode',m); } catch {} } function applyMode() { tune.parry_time = PARRY*MODES[mode].time; tune.perfect = EXACT*MODES[mode].time; return MODES[mode].life; }

const PASS = [108,-42], HANA = [114.5,-47], ROAD = WAY.length+1, HUND = ROAD, MANY = 100;
WAY.push({ from:[84,-23,2.2], goal:PASS, r:3, sky:'Dawn', want:'Go up to the pass', begin(fresh) { if (fresh) talk('He walked all night.','She was always faster than him.'); }, end() { P.kneel = P.bare = put3 = true; P.p = inside(toFlat(...PASS)); { const d = sub(toFlat(...HANA),P.p); P.yaw = cam.yaw = atan2(d[0],d[2]); } show2([
  { eye:[104,3.2,-36.5], eye2:[104.6,3.1,-37.2], at:[114.5,3.4,-47], d:6, say:'Somebody small sat by the last stone, with a sword too long for her.', fov:.42 },
  { eye:[110.8,3.0,-45.6], eye2:[110.5,3.0,-45.3], at:[107.5,3.0,-41.5], d:5, say:`${HERO}: Hana.`, fov:.5 },
  { eye:[101,6,-53], eye2:[100,6.6,-54], at:[110.5,1.6,-44], d:6, say:'He put his down first.', fov:.42 },
  { eye:[124,16,-60], eye2:[118,40,-96], at:[108,4,-40], at2:[60,-6,0], d:11, say:'They went home by the long road.', fov:.75, R:160 }],finish); } });
/* The hundred: who comes, and when */
const CHAMPIONS = { 19:big({ name:'Goro’s brother', epithet:'He has come about the hammer.', grit:2 }), 39:pike({ name:'The Heron', epithet:'She stands very still, and then she does not.', grit:2 }), 59:{ kind:'duelist', grit:2, cuts:['dash'], tells:'', name:'Old Kurata', epithet:'He taught Kenzo. He is not pleased.' }, 79:big({ name:'Benkei of the Falls', epithet:'Ninety-nine swords. He would like yours.', grit:3 }), 99:{ kind:'duelist', grit:4, cuts:['dash','twin','thrust','side'], tells:'', name:'Nobody', epithet:'The last of the hundred.' } };
const army = () => Array.from({ length:MANY },(_,k) => CHAMPIONS[k] || (k > 7 && k%7 === 3 ? bow() : k > 9 && k%9 === 6 ? wall3({ hp:3 }) : k > 14 && k%11 === 5 ? pike() : k > 24 && k%17 === 9 ? big() : man(k*5+(k>>2),k > 60 ? { hp:3 } : {}))); const RING = [[8,-12],[72,16],[52,-22],[20,40],[60,34],[6,18],[74,-4]], FIRST = [[30,-14],[52,6],[24,8]];
WAY.push({ from:[38,18,2.9], goal:CAMP, get sky() { const n = battle?.killed ?? 0; return n < 25 ? 'Evening' : n < 50 ? 'Night' : n < 80 ? 'Storm' : 'Dawn'; }, want:'A hundred men', men:army().slice(0,3).map((m,k) => ({ ...m, at:FIRST[k], near:14 })), get more() { return army().slice(3); }, cry:'There he is!', alive:3, doors:RING, begin() { for (const k in ARMS) owned.add(k); battle.hundred = true; say('A hundred men. One of you.',3); }, end() { finish(); } });
let put3 = false, best = 0; try { best = +localStorage.getItem('storm-cut-hundred') || 0; } catch {}
function hundred() { if (at2 !== HUND || !battle) return; battle.alive = min(6,3+(battle.killed/18|0)); if (battle.killed && battle.killed%10 === 0 && battle.told !== battle.killed) { battle.told = battle.killed; if (battle.killed < MANY) { say(`${battle.killed}`,1.6); sound('don',1.2); moreKegs(); } } }
function tally100() { const n = battle?.killed || 0, record = n > best; if (record) { best = n; try { localStorage.setItem('storm-cut-hundred',n); } catch {} } return { hundred:true, killed:n, best, record, time:clock-clock0, mode }; }
