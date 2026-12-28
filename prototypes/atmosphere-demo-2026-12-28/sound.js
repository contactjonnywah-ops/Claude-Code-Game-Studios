// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Sword film sounds, made by calculation: nothing is loaded or copied =================
   Each is built the way a foley artist would: the swish of thin steel, two blades ringing against each other, a dry snap with a wet tear under it. */
const SR = 44100, TAU = Math.PI*2, { sin, exp, max, min, abs, tanh } = Math;
const dice = s => () => { s = s+0x6D2B79F5|0; let t = Math.imul(s^s>>>15,1|s); t = t+Math.imul(t^t>>>7,61|t)^t; return ((t^t>>>14)>>>0)/4294967296; };
const blank = T => new Float32Array(T*SR|0), bell = (t,at,w) => exp(-(((t-at)/w)**2));
/* Noise through a filter whose pitch moves. f(t), a(t); kind 0 low, 1 band, 2 high */
function hiss(o, r, f, a, q = 1, kind = 1, from = 0, T = 9) { let l = 0, b = 0; for (let i = from*SR|0, e = min(o.length,(from+T)*SR); i < e; i++) { const t = i/SR-from, g = Math.tan(Math.PI*min(.45,f(t)/SR)), k = 1/q, d = 1/(1+g*(g+k)), x = r()*2-1, h = (x-(g+k)*b-l)*d, B = g*h+b, L = g*B+l; b = g*h+B; l = g*B+L; o[i] += (kind === 1 ? B*k : kind ? h : L)*a(t); } }
/* A bar of steel that has been struck: its own uneven tones, each doubled a hair apart so that it shimmers */
const BAR = [1,2.756,5.404,8.933,13.34,18.64]; function ring(o, r, f, v, T, bright = 1, from = 0) { BAR.forEach((m,i) => { for (const e of [-1,1]) { const w = f*m*(1+e*(.0012+r()*.0025)); if (w > 15000) return; const dec = T/(1+i*.55), a = v*bright**i*(.5+r()*.5)/(1+i*.35)*.5, ph = r()*TAU, s = from*SR|0, c = 2*Math.cos(TAU*w/SR), n = min(o.length,s+dec*7*SR); let y1 = sin(ph-TAU*w/SR), y2 = sin(ph-2*TAU*w/SR); for (let k = s; k < n; k++) { const y = c*y1-y2; y2 = y1; y1 = y; const t = (k-s)/SR; o[k] += y*a*exp(-t/dec)*min(1,t*2500); } } }); }
/* A blow you feel more than hear */
function thump(o, f0, f1, T, v, from = 0) { let p = 0; for (let i = from*SR|0; i < o.length; i++) { const t = i/SR-from; if (t > T*6) break; p += TAU*(f1+(f0-f1)*exp(-t/(T*.35)))/SR; o[i] += sin(p)*v*exp(-t/T)*min(1,t*900); } }
/* Wet: small bubbles that open and shut */
function wet(o, r, n, from, T, v, lo = 220, hi = 1100) { for (let k = 0; k < n; k++) { const at = from+r()**1.5*T, f = lo+(hi-lo)*r()**1.6, up = .7+r()*1.6, d = .006+r()*.016, a = v*(.3+r()*.7)*(1-(at-from)/T*.6); let p = 0; for (let i = at*SR|0, e = min(o.length,i+d*4.5*SR), s = i; i < e; i++) { const t = (i-s)/SR; p += TAU*f*(1+up*t/d*.07)/SR; o[i] += sin(p)*a*exp(-t/d)*min(1,t*1500); } } }
/* Cloth or flesh that tears: noise broken into quick uneven grains */
function tear(o, r, from, T, f0, f1, v, rate = 130) { let g = 0, next = 0; const env = blank(T); for (let i = 0; i < env.length; i++) { if (i >= next) { g = .35+r(); next = i+SR/rate*(.4+r()*1.2); } g *= .9972; env[i] = g; } hiss(o,r,t => f0*(f1/f0)**(t/T),t => v*(env[t*SR|0] || 0)*min(1,t*600)*(1-t/T)**1.3,1.5,1,from,T); }
const tick = (o, r, at, f, v, d = .004) => { ring(o,r,f,v,d*4,.8,at); hiss(o,r,() => f*2,t => v*exp(-t/d),2,1,at,d*8); };
/* The swing: air tears at the edge, and a thin blade sings. at: when it is fastest */
function swish(o, r, at, w, f, v, sing = .5) { const b = t => bell(t,at,t < at ? w*1.35 : w); hiss(o,r,t => 260+f*b(t)**1.2,t => v*b(t)**2.2*1.5,1.6); hiss(o,r,t => 500+f*1.55*b(t),t => v*sing*b(t)**3*3.2,13); hiss(o,r,() => 5200,t => v*.22*b(t)**5,.8,2); }
const clash = (o, r, v, T, f, bright = .86) => { const f2 = f*(1.31+r()*.12); ring(o,r,f,v*.34,T,bright); ring(o,r,f2,v*.28,T*.8,bright,.0015); for (const [at,k] of [[0,1],[.013+r()*.006,.5],[.031+r()*.01,.28]]) { hiss(o,r,() => 6200,t => v*k*1.3*exp(-t/.0035),.8,2,at,.03); hiss(o,r,() => 2600,t => v*k*exp(-t/.007),1.4,1,at,.05); } /* the edges chatter, then slide */ hiss(o,r,t => 4300+2600*t/.16,t => v*.20*exp(-t/.05),5,1,.02,.3); thump(o,240,150,.03,v*.45); };

/* name: [how many versions, seconds, how it is made, loudness] */
const KIT = {
  swing:[4,.34,(o,r) => swish(o,r,.10,.036+r()*.008,2500+r()*900,.9,.75)],
  swing2:[3,.5,(o,r) => { swish(o,r,.15,.062,1500+r()*350,1.1,.4); hiss(o,r,() => 130,t => 1.1*bell(t,.16,.07),1,0); }],
  heavy:[2,.6,(o,r) => { swish(o,r,.18,.08,1150+r()*250,1.2,.3); hiss(o,r,() => 110,t => 1.6*bell(t,.19,.09),1,0); }],
  parry:[4,2.4,(o,r) => { clash(o,r,1.05,.52,980+r()*160,.92); ring(o,r,2350+r()*200,.10,.75,.7,.01); }],
  clank:[4,1.1,(o,r) => clash(o,r,.95,.17,760+r()*150,.82)],
  block:[4,.9,(o,r) => { clash(o,r,.9,.13,640+r()*120,.78); thump(o,150,80,.05,.6); }],
  break:[2,1.6,(o,r) => { clash(o,r,1.15,.30,560+r()*80,.85); tear(o,r,.02,.12,2600,900,.8,90); thump(o,130,55,.09,.9); }],
  cut:[5,.62,(o,r) => { swish(o,r,.012,.016,3800,.7,.3); hiss(o,r,() => 3300,t => 1.5*exp(-t/.009),.8,2,.018,.08); tear(o,r,.022,.17,5600+r()*1200,1100,2.3,120+r()*50); hiss(o,r,t => 900-500*min(1,t/.12),t => 1.1*exp(-t/.05),1.2,1,.026,.3); wet(o,r,13,.04,.24,.26); thump(o,150,64,.04,.5,.018); }],
  sever:[4,1.0,(o,r) => { hiss(o,r,() => 3000,t => 1.8*exp(-t/.012),.8,2,.004,.1); tear(o,r,.006,.26,6200,700,2.7,95); for (let k = 0; k < 4; k++) tick(o,r,.022+k*.013+r()*.006,900-k*130,.8,.005); /* bone */ hiss(o,r,t => 700*exp(-t*3)+200,t => 1.3*exp(-t/.10),1.4,1,.05,.6); wet(o,r,26,.06,.5,.30,160,800); thump(o,120,50,.08,.65,.012); }],
  stab:[4,.75,(o,r) => { swish(o,r,.02,.018,2600,.5,.5); thump(o,210,62,.05,.95,.03); hiss(o,r,() => 1500,t => 1.4*exp(-t/.010),1.5,1,.03,.08); /* through the cloth, then in */ tear(o,r,.036,.10,2400,650,1.9,210); hiss(o,r,t => 520-260*min(1,t/.15),t => 1.2*bell(t,.055,.05),2.4,1,.03,.4); wet(o,r,16,.07,.34,.32,150,620); }],
  pull:[3,.9,(o,r) => { hiss(o,r,t => 420+900*(t/.24)**2,t => 1.5*min(1,t/.16)**2*exp(-max(0,t-.20)/.03),3,1,0,.5); wet(o,r,20,.02,.26,.34,240,1300); ring(o,r,1900+r()*200,.06,.35,.8,.20); swish(o,r,.25,.03,3000,.6,.8); }],
  bash:[3,.7,(o,r) => { thump(o,150,46,.12,1.6); hiss(o,r,() => 700,t => 1.4*exp(-t/.022),1,1,0,.2); for (let k = 0; k < 3; k++) tick(o,r,.006+k*.011,620-k*120,.7,.006); wet(o,r,10,.03,.25,.22,140,600); }],
  spray:[3,2.6,(o,r) => { hiss(o,r,() => 2400,t => 1.6*exp(-t/.02),.7,2,0,.2); const beat = t => { const u = min(1,max(0,(t-.26)/.16)); return (1-u)+u*.5*(.35+.65*abs(sin((t-.34)*5.2)))*exp(-max(0,t-.34)/.75); }; let g = 1; hiss(o,r,t => 5200-1900*min(1,t/1.3),t => .95*min(1,t/.012)*beat(t)*(g = g*.996+(.55+r()*.9)*.004),.7); hiss(o,r,t => 2300-1100*min(1,t),t => .75*min(1,t/.02)*beat(t),.8); hiss(o,r,() => 700,t => .6*beat(t)*exp(-t/.3),1); for (let k = 0; k < 90; k++) { const at = .30+r()**1.3*1.9; hiss(o,r,() => 900+r()*2400,t => .5*(1-at/2.6)*exp(-t/.0035),2,1,at,.03); } /* it comes down like rain */ thump(o,120,44,.10,.9); }],
  draw:[3,1.5,(o,r) => { tick(o,r,0,1500,.5); hiss(o,r,t => 2700+4300*(t/.30),t => .95*min(1,t/.05)*bell(t,.17,.13),4,1,.035,.5); hiss(o,r,t => 5400+3000*(t/.30),t => .5*bell(t,.20,.10),9,1,.035,.5); ring(o,r,1750+r()*120,.17,.40,.86,.27); ring(o,r,2520+r()*120,.09,.32,.8,.28); }],
  click:[2,1.0,(o,r) => { hiss(o,r,t => 4200-1600*(t/.42),t => .30*bell(t,.26,.16),4,1,0,.46); tick(o,r,.44,2900,.75,.007); ring(o,r,2140,.20,.10,.8,.445); thump(o,380,230,.02,.5,.44); }],
  plate:[4,.6,(o,r) => { for (let k = 0; k < 4; k++) { const at = k*(.012+r()*.012); tick(o,r,at,1050+r()*900,.7-k*.13,.008); hiss(o,r,() => 1700,t => (.9-k*.2)*exp(-t/.010),3,1,at,.08); } ring(o,r,880+r()*200,.16,.09,.8); }],
  clean:[2,2.0,(o,r) => { ring(o,r,2450,.13,.60,.75,.03); ring(o,r,3310,.05,.45,.7,.03); }],
  warn:[4,.35,(o,r) => { tick(o,r,0,2300+r()*500,.55,.006); tick(o,r,.055+r()*.02,1900,.35,.005); }], // his hands turn the grip
  warn2:[2,.7,(o,r) => { tick(o,r,0,1300,.7,.008); ring(o,r,620,.22,.20,.8); hiss(o,r,() => 420,t => .7*bell(t,.12,.09),2,1,0,.4); }],
  thud:[3,.6,(o,r) => { thump(o,105,40,.09,1.4); hiss(o,r,() => 420,t => 1.2*exp(-t/.06),.8,0,0,.4); tear(o,r,.01,.16,1500,500,.5,60); }],
  slam:[2,1.2,(o,r) => { thump(o,95,32,.22,1.9); hiss(o,r,() => 600,t => 1.4*exp(-t/.10),.7,0,0,.8); hiss(o,r,() => 1900,t => .7*exp(-t/.03),1); }],
  land:[2,.4,(o,r) => { thump(o,120,55,.05,.9); hiss(o,r,() => 900,t => .7*exp(-t/.04),.9); }],
  step:[6,.22,(o,r) => { hiss(o,r,() => 380,t => .9*bell(t,.03,.022),1.2); tear(o,r,.01,.12,2600+r()*900,1300,.55,190); }], // wet grass
  dodge:[3,.5,(o,r) => { hiss(o,r,t => 500+1100*bell(t,.10,.06),t => .9*bell(t,.10,.055),1.1); tear(o,r,.12,.22,2300,1000,.7,150); }],
  jump:[2,.3,(o,r) => hiss(o,r,t => 600+900*t/.2,t => .6*bell(t,.09,.05),1.2)],
  drop:[3,1.4,(o,r) => { ring(o,r,1250+r()*300,.26,.24,.8); ring(o,r,1500+r()*200,.14,.2,.8,.12+r()*.03); hiss(o,r,() => 1500,t => .5*exp(-t/.02),1); }],
  ouch:[2,.7,(o,r) => { hiss(o,r,() => 2800,t => 1.2*exp(-t/.010),.8,2,0,.08); tear(o,r,.004,.16,4200,800,2.0,120); thump(o,150,56,.06,.8); wet(o,r,9,.03,.2,.22); }],
  don:[3,1.8,(o,r) => { const f = 68+r()*4; [[1,1,.42],[1.59,.45,.22],[2.14,.30,.15],[2.65,.18,.10]].forEach(([m,a,T]) => thump(o,f*m*1.5,f*m,T,a*1.1)); hiss(o,r,() => 900,t => .8*exp(-t/.012),.8,0,0,.1); }], // the great drum
  ka:[3,.3,(o,r) => { tick(o,r,0,760+r()*60,.8,.007); tick(o,r,.001,1180,.5,.005); }], // its rim, struck with the stick
  gong:[1,5.5,(o,r) => { [[1,1,2.1],[2.02,.55,1.5],[2.41,.38,1.1],[3.01,.26,.9],[4.2,.16,.5],[5.43,.10,.3]].forEach(([m,a,T]) => { for (const e of [-1,1]) { const w = 86*m+e*.35, ph = r()*TAU; for (let i = 0; i < o.length; i++) { const t = i/SR; o[i] += sin(TAU*w*t+ph)*a*.42*exp(-t/T)*min(1,t*400); } } }); hiss(o,r,() => 500,t => .9*exp(-t/.03),1,0,0,.2); }], // a temple bell
  win:[1,3.4,(o,r) => { let at = 0, gap = .42; for (let k = 0; k < 13; k++) { const v = k === 12 ? 1.1 : .35+.45*k/12, a = k === 12 ? at+.28 : at; for (const f of [1180,1530,2620]) ring(o,r,f,v*.24,.030,.4,a); hiss(o,r,() => 2100,t => v*exp(-t/.006),1.5,1,a,.05); at += gap; gap *= .80; } }], // wooden clappers, faster and faster, as when the curtain falls
  full:[1,1.6,(o,r) => { ring(o,r,1980,.20,.5,.8); hiss(o,r,t => 3500+4000*t/.3,t => .35*bell(t,.12,.07),8,1,0,.4); }],
  beat:[2,.6,(o,r) => { thump(o,85,48,.09,.8); thump(o,75,44,.07,.45,.16); }],
  tired:[1,.6,(o,r) => hiss(o,r,t => 900-400*t/.5,t => .5*bell(t,.2,.12),2)], tick:[1,.4,(o,r) => tick(o,r,0,2500,.5,.006)], slow:[1,.9,(o,r) => hiss(o,r,t => 300+500*t,t => .5*bell(t,.4,.2),2)],
};
const LOUD = { swing:.55, swing2:.75, heavy:.85, parry:.85, clank:.7, block:.7, break:.9, cut:.95, sever:1, stab:1, pull:.8, bash:1, spray:.8, draw:.6, click:.55, plate:.5, clean:.35, warn:.35, warn2:.5, thud:.6, slam:.95, land:.35, step:.16, dodge:.4, jump:.25, drop:.4, ouch:.9, don:.8, ka:.4, gong:.6, win:.6, full:.35, beat:.45, tired:.3, tick:.35, slow:.25 };
/* One version as numbers, its loudest point at LOUD, with the soft clipping of an old optical track */
function make(name, take) { const [,T,f] = KIT[name], o = blank(T), r = dice(name.length*977+take*7919+name.charCodeAt(0)*31+name.charCodeAt(1)); f(o,r); let top = 1e-6; for (let i = 0; i < o.length; i++) { o[i] = tanh(o[i]*.9); top = max(top,abs(o[i])); } const n = min(400,o.length); for (let i = 0; i < o.length; i++) { const e = o.length-i; o[i] *= LOUD[name]/top*(e < n ? e/n : 1); } return o; }

let ac = null, out = null, mute = true, last = {}; const bufs = {};
/* Everything goes through one old loudspeaker: little below 70 Hz, soft at the top, forward in the middle, and a valley that answers */
async function start(context) {
  mute = false; if (ac) return; ac = context; out = ac.createGain(); const f = (type,freq,gain = 0,q = .7) => Object.assign(ac.createBiquadFilter(),{ type }) && (b => { b.type = type; b.frequency.value = freq; b.gain.value = gain; b.Q.value = q; return b; })(ac.createBiquadFilter()), c = ac.createDynamicsCompressor(), room = ac.createConvolver(), wetG = ac.createGain(), ir = ac.createBuffer(2,ac.sampleRate*1.5|0,ac.sampleRate);
  for (const ch of [0,1]) { const d = ir.getChannelData(ch), r = dice(5+ch); let l = 0; for (let i = 0; i < d.length; i++) { const t = i/ac.sampleRate; l += ((r()*2-1)-l)*(.5-.3*min(1,t)); d[i] = l*exp(-t/.26)*min(1,t/.02); } for (const [t,v] of [[.031,.5],[.067,.36],[.118,.24],[.21,.15]]) d[(t+ch*.004)*ac.sampleRate|0] += v; }
  room.buffer = ir; wetG.gain.value = .20; c.threshold.value = -12; c.ratio.value = 4; c.attack.value = .002; c.release.value = .12; const chain = [out,f('highpass',70),f('peaking',1700,2.5,.8),f('highshelf',8500,-5),c]; chain.reduce((a,b) => (a.connect(b),b)); chain[3].connect(room).connect(wetG).connect(c); c.connect(ac.destination);
  for (const k in KIT) { bufs[k] = []; for (let v = 0; v < KIT[k][0]; v++) { const d = make(k,v), b = ac.createBuffer(1,d.length,SR); b.copyToChannel(d,0); bufs[k].push(b); await new Promise(r => setTimeout(r)); } }
}
/* n: pitch steps for the ring of a clean cut. pan: -1 left to 1 right */
function play(name, v = 1, pan = 0, pitch = 1, wait = 0) { const set = bufs[name]; if (mute || !set?.length || ac.state !== 'running') return; let k = Math.random()*set.length|0; if (k === last[name] && set.length > 1) k = (k+1)%set.length; last[name] = k; const s = ac.createBufferSource(), g = ac.createGain(), p = ac.createStereoPanner(); s.buffer = set[k]; s.playbackRate.value = pitch*(.96+Math.random()*.08); g.gain.value = min(1.6,v); p.pan.value = max(-1,min(1,pan)); s.connect(g).connect(p).connect(out); s.start(ac.currentTime+wait); }
return { start, play, make, KIT, SR, get mute() { return mute; }, set mute(v) { mute = v; } };
