# PROTOTYPE - NOT FOR PRODUCTION
# Writes the music and the ambience of the journey into bake/music/ from the recordings listed in SOUNDS.md.
# The tunes are written here as notes; every note is one plucked string, one drum or one breath from a recording, tuned to where it belongs.
# Run: python3 -I music.py <folder with ID.mp3 from freesound.org>   then node build.mjs
import sys, os, json, subprocess, numpy as np
SR, here, src = 32000, os.path.dirname(os.path.abspath(__file__)), sys.argv[1]; out = os.path.join(here,'bake','music'); os.makedirs(out,exist_ok=True)
raw = {}
def load(n):
    if n not in raw: raw[n] = np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',os.path.join(src,n+'.mp3'),'-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True,check=True).stdout,np.float32).astype(float)
    return raw[n]
def tone(x, hp=40, lp=15000):
    f = np.maximum(np.fft.rfftfreq(len(x),1/SR),1); return np.fft.irfft(np.fft.rfft(x)/np.sqrt((1+(hp/f)**6)*(1+(f/lp)**4)),len(x))
def cut(n, a, T, speed=1, rise=.004, fade=.3, **k):
    x = tone(load(n)[int(a*SR):int((a+T)*SR)],**k); m = int(len(x)/speed); x = np.interp(np.arange(m)*speed,np.arange(len(x)),x); r, f = max(1,int(rise*SR)), min(m,int(fade*SR/speed)); x[:r] *= np.linspace(0,1,r); x[-f:] *= np.linspace(1,0,f)**2; return x/abs(x).max()
def tight(x):
    """the recordings begin a little before the blow; a note has to sound on its beat, not after it"""
    i = max(0,int(np.argmax(abs(x) > .18*abs(x).max()))-int(.003*SR)); x = x[i:].copy(); r = int(.002*SR); x[:r] *= np.linspace(0,1,r); return x
NAMES = {n:i for i,n in enumerate('C Db D Eb E F Gb G Ab A Bb B'.split())}
hz = lambda n: 440*2**((NAMES[n[:-1]]+12*int(n[-1])-57)/12)
# strings: what they sound at, and where they lie in the recording
STRINGS = [('365242',214.204,3.40,451.5),('365242',32.961,1.36,319.0),('365242',27.31,3.2,158.0),('24551',0,8.5,110.0),('365242',17.067,4.3,203.2)]
def pluck(n, v=1):
    f = hz(n); s = min((s for s in STRINGS if s[0] != '365242' or s[3] != 203.2),key=lambda s: abs(np.log2(f/s[3])+.12)); x = cut(s[0],s[1],s[2],f/s[3],.002,s[2]*.45); return tight(tone(x,40,2200+6500*v))*v
# breaths: the player's own phrases, each with how many cents it lies off
BREATH = { 'ro':(.05,9.35,36), 'chi':(10.3,8.5,34), 'turn':(19.8,9.8,34), 'rise':(30.5,7.2,-25), 'high':(38.4,8.5,30), 'middle':(47.5,7.5,-9), 'grief':(55.7,8.2,-4), 'low':(75.4,9.3,32), 'last':(106.4,11.7,35) }
breath = lambda k, v=1: cut('470651',*BREATH[k][:2],2**(-BREATH[k][2]/1200),.03,.5,hp=110)*v
# A phone plays next to nothing below 500 Hz, and that is where a great drum lives. ear: what is left there. skin: the drum's own overtones, brought up, so the ear hears the deep note although the speaker cannot play it
ear = lambda x: np.sqrt((tone(x,420)**2).mean())
def skin(x, v=.6): h = tone(np.tanh(8*x/abs(x).max()),240,3200); x = x/abs(x).max()+h/abs(h).max()*v; return x/abs(x).max()
DRUM = [(2.50,2.1),(4.66,2.1),(6.80,4.2)]
def drum(v=1, pitch=1, k=None): a, T = DRUM[k if k is not None else 2 if v > .8 else 1 if v > .4 else 0]; return skin(tight(cut('95624',a,T,pitch,.001,T*.6,hp=34)))*v
def stick(v=1): return tight(tone(cut('95624',4.66,.5,2.3,.001,.35),260,9000))*v
class Piece:
    """beats long, in a circle if it loops: what rings over its end sounds at its beginning"""
    def __init__(s, bpm, beats, loop=True, seconds=None): s.b, s.loop = 60/bpm, loop; s.n = int((seconds or beats*s.b)*SR); s.x = np.zeros(s.n); s.far = np.zeros(s.n); s.d = np.zeros(s.n)
    def put(s, beat, x, far=.3, drum=False):
        i = (int(beat*s.b*SR)+np.arange(len(x)))
        if s.loop: i %= s.n
        else: x, i = x[i < s.n], i[i < s.n]
        np.add.at(s.d if drum else s.x,i,x); np.add.at(s.far,i,x*far*(1 if drum else .8))
    def koto(s, notes, v=.55, at=0):
        for q in notes.split(): b, n, *w = q.split(':'); s.put(at+float(b),pluck(n,v*(float(w[0]) if w else 1)))
    def done(s, loud, drums=0, room=2.0):
        """drums: how many dB louder than the strings and flutes. Measured on what a phone can play"""
        if s.d.any(): s.x += s.d*10**(drums/20)*ear(s.x)/ear(s.d)
        rng = np.random.default_rng(7); m = int(room*SR); t = np.arange(m)/SR; ir = tone(rng.standard_normal(m)*np.exp(-t*6.9/room)*np.minimum(1,t/.02),180,3800); ir /= np.sqrt((ir**2).sum())
        size = s.n if s.loop else s.n+m; wet = np.fft.irfft(np.fft.rfft(s.far,size)*np.fft.rfft(ir if m <= size else ir[:size],size),size)[:s.n]; x = s.x+wet; return level(x,loud)
def level(x, loud):
    """loud: RMS in dB; what would go over the top is bent, not cut"""
    x = x*10**(loud/20)/np.sqrt((x**2).mean()); return np.where(abs(x) > .7,np.sign(x)*(.7+.27*np.tanh((abs(x)-.7)/.27)),x)
# ---- the drum kit and the players that were not there before
KIT = { 'low':('127337',54.49,.62,34,3000), 'mid':('127337',31.18,1.1,50,4000), 'tom':('127337',26.97,.62,90,6000), 'high':('127337',94.33,.5,200,9000), 'shime':('127337',79.07,.4,180,10000) }
def hit(k, v=1, pitch=1): n, a, T, hp, lp = KIT[k]; x = tight(cut(n,a-.01,T,pitch,.001,T*.7,hp=hp,lp=lp)); return (skin(x,.75 if k == 'low' else .5) if k in ('low','mid','tom') else x)*v
def shami(n, v=1, T=.9):
    """below its lowest recorded string: the pick of the shamisen on the body of a lower string"""
    f = hz(n)
    if f > 180: return tight(tone(cut('729363',0,min(3,T*f/525),f/525,.001,T*f/525*.7),90,2600+6000*v))*v
    x = tight(tone(cut('24551',0,2.2,f/110,.002,1.8),50,5000)); y = tight(tone(cut('721267',8.57,.13,1,.001,.1),700,9000)); x[:len(y)] += y*.8; return x/abs(x).max()*v
def flute(n, T, v=1): f = hz(n); s = f/293.6; return cut('470651',51.10,min(3.4,T*s),s,.03,min(.25,T*.4)*s,hp=150)*v
def bell(n, v=1, T=3): s = hz(n)/516; return tight(cut('131348',.05,min(7,T*s),s,.001,T*s*.9,hp=60,lp=5000))*v
TUNES = json.load(open(os.path.join(here,'tunes.json'))); CH = { k:v.split() for k,v in TUNES['chords'].items() }
feel = np.random.default_rng(11); LEVEL = { 'X':1, 'x':.62, 'o':.34 }
def groove(p, k, bars, v=1, pitch=1, far=.22, make=None):
    """bars: sixteen steps a bar, X loud, x half, o hardly. As a hand plays it: a few thousandths early or late, never two the same"""
    for i, bar in enumerate(bars):
        for j, c in enumerate(bar.replace('|','')):
            if c in LEVEL: q = LEVEL[c]*v*feel.uniform(.9,1.06); p.put(max(0,i*4+j/4+feel.normal()*.006*(j > 0)),make(q) if make else hit(k,q,pitch*feel.uniform(.985,1.015)),far,True)
sticks = lambda p, bars, v=.4: groove(p,None,bars,v,far=.12,make=stick)
def bass(p, chords, steps, v=.8):
    """the low string goes with the low drum. steps: (sixteenth, 0 the root, 1 the other, 2 the root above, loudness)"""
    for i, c in enumerate(chords):
        r, o = CH[c]; low = lambda n: n+('3' if NAMES[n] < 5 else '2')
        for j, w, q in steps: p.put(i*4+j/4,pluck(low(r) if w == 0 else low(o) if w == 1 else r+('4' if NAMES[r] < 5 else '3'),v*q)[:int(1.1*SR)],.18)
def rolling(p, chords, v=.4, order=(0,2,3,2,1,2,3,2), step=.5, oct=3):
    """broken chords, one note after the other without a gap: what everything else rests on"""
    for i, c in enumerate(chords):
        r, o = CH[c]; a = [r,o]+[r,o]; s = [NAMES[r]+12*oct]; [s.append(next(q for q in range(s[-1]+1,s[-1]+13) if q%12 == NAMES[w])) for w in a[1:]]; inv = { v2:k for k,v2 in NAMES.items() }
        for j in range(int(4/step)): q = s[order[j%len(order)]]; p.put(i*4+j*step,pluck(inv[q%12]+str(q//12),v*(1 if j%4 == 0 else .72 if j%2 == 0 else .6)),.3)
def drive(p, chords, v=.5, steps='0:0:1 2:1:.55 3:2:.95 5:1:.55 6:3:.95 7:2:.5 8:0:.9 10:1:.55 11:2:.95 13:2:.5 14:3:.9 15:2:.55', up=0):
    """the koto as a second drum: sixteenths on the chord, leaning where the great drum leans. steps: sixteenth:which string:loudness"""
    inv = { v2:k for k,v2 in NAMES.items() }
    for i, c in enumerate(chords):
        r, o = CH[c]; a = NAMES[r]+36+12*up; b = a+(NAMES[o]-NAMES[r])%12; four = (a,b,a+12,b+12)
        for q in steps.split(): j, w, u = q.split(':'); m = four[int(w)]; p.put(i*4+int(j)/4+(feel.normal()*.004 if j != '0' else 0),pluck(inv[m%12]+str(m//12),v*float(u)*feel.uniform(.92,1.04)),.2)
def run(p, beat, notes, v=.5, step=.125):
    """one sweep over the strings"""
    for i, n in enumerate(notes.split()): p.put(beat+i*step,pluck(n,v*(.55+.45*i/len(notes.split()))),.3)
up8 = lambda n: n[:-1]+str(int(n[-1])+1)
def koto8(n, T, v): x = pluck(up8(n),v); y = pluck(n,v*.75); x = np.pad(x,(0,max(0,len(y)-len(x)))); x[:len(y)] += y; return x
def shake(n, T, v):
    """the long notes of the lead, struck again and again"""
    k = max(1,round(T/.134)); x = np.zeros(int((T+1.2)*SR))
    for i in range(k): y = pluck(up8(n),v*(1 if i == 0 else .5+.3*i/k)); a = int(i*T/k*SR); m = min(len(y),len(x)-a); x[a:a+m] += y[:m]
    return x
def lead(p, tune, play, at=0, v=1):
    """tune: bars of eighths; a note lasts until the next one"""
    q = ' '.join(tune).split(); on = [i for i,n in enumerate(q) if n != '.']
    for i, e in zip(on,on[1:]+[len(q)]): p.put(at+i/2,play(q[i],(e-i)/2*p.b,v*(1.0 if i%8 == 0 else .9 if i%2 == 0 else .82)),.35)

P1 = '0:G4 1:Ab4:.8 1.5:G4:.7 2.5:Eb4:.8 3:D4 4:C4:.7 4.5:D4:.8 5.5:Eb4:.9 6:D4'; P2 = '0:D4 1:G4:.9 1.5:Ab4:.8 2:C5 3:Ab4:.8 3.5:G4:.8 4:Eb4:.9 4.5:D4:.8 5:C4:.7 6:D4'; P3 = '0:C5:.9 1:D5 1.5:Eb5:.9 2:D5:.8 3:C5:.8 3.5:Ab4:.7 4:G4 5:Ab4:.7 5.5:G4:.7 6:Eb4:.8 7:D4'; P4 = '0:G4 1:Eb4:.8 1.5:D4:.8 2.5:C4:.8 3.5:Ab3:.8 4:G3'
sung = lambda n, T, v: flute(n,T*1.08,v)
M = {}
# the farm: a heartbeat, slow broken chords, one flute
p = Piece(60,48); C0 = 'G C Ab G G Eb C D G C Ab G'.split(); groove(p,'low',['X.o.....|........']*12,.55,.9); groove(p,'mid',['........|o.......']*12,.5,.8); bass(p,C0,((0,0,1),(8,1,.6)),.6); rolling(p,C0,.3,(0,1,2,3))
lead(p,['. . . . . . . .','G4 . . . Eb4 . D4 .','C4 . . . D4 . Eb4 .','D4 . . . . . . .','G4 . . . Ab4 . G4 .','G4 . . . C5 . Ab4 .','G4 . . . Eb4 . C4 .','D4 . . . . . . .','D5 . . . C5 . Ab4 .','G4 . . . Eb4 . C4 .','C4 . . . Eb4 . D4 .','G4 . . . . . . .'],sung,v=.5); M['grief'] = (p,-24,-5)
# the road: a walking drum all the way through
p = Piece(58,64); C1 = 'G C G D G C Ab G C G Ab D G C Ab G'.split(); groove(p,'low',['X.....x.|..x.....','X.....x.|..x...o.']*8,.6,.95); groove(p,'tom',['....x...|....x..o','....x...|....x.oo']*8,.26,.9); sticks(p,['o...o.o.|o...o.o.']*16,.22); bass(p,C1,((0,0,1),(6,1,.6),(10,2,.6)),.6); rolling(p,C1,.26,(0,1,2,1,3,1,2,1))
p.koto(P1); p.koto(P2,at=8); p.koto(P3,at=24); p.koto(P1,at=32); p.koto(P2,at=48); p.koto(P4,at=56)
lead(p,['G4 . . Ab4 G4 . Eb4 .','D4 . . . . . Eb4 .'],sung,16,.55); lead(p,['Ab4 . . G4 Eb4 . D4 .','G4 . . . . . . .'],sung,20,.5); lead(p,['G4 . . . . . D4 .','C4 . . . Eb4 . D4 .'],sung,32,.3); lead(p,['C5 . . D5 Eb5 . D5 .','C5 . . Ab4 G4 . . .','Ab4 . . G4 Eb4 . C4 .','D4 . . . . . . .'],sung,40,.55); M['road'] = (p,-23,-3)
# the kite
p = Piece(92,64); A = { 'G':'G3 D4 G4 Bb4 D5 Bb4 G4 D4', 'F':'F3 C4 F4 C5 D5 C5 F4 C4', 'C':'C3 G3 C4 F4 G4 F4 C4 G3', 'D':'D3 C4 D4 G4 C5 G4 D4 C4', 'B':'Bb3 D4 F4 Bb4 D5 Bb4 F4 D4' }
for i, c in enumerate('GGFFCCGDGGBFCDGG'):
    for j, n in enumerate(A[c].split()): p.koto(f'{i*4+j*.5}:{n}:{(.95,.55,.7,.6,.85,.6,.65,.5)[j]}',.42)
    p.koto(f"{i*4}:{dict(G='G2',F='F2',C='C3',D='D3',B='Bb2')[c]}:.8 {i*4+1.5}:{dict(G='G2',F='F2',C='C3',D='D3',B='Bb2')[c]}:.5")
groove(p,'low',['X.....x.|x.......']*16,.6); groove(p,'mid',['....x...|....x..o']*16,.42,1.1); groove(p,'tom',['..o...o.|..o...oo']*16,.3); sticks(p,['x.o.x.o.|x.o.x.o.']*16,.22)
lead(p,'D5 . . . C5 . Bb4 .|G4 . . . . . Bb4 .|C5 . . . D5 . C5 .|F4 . . . . . G4 .|C5 . . . Bb4 . G4 .|F4 . G4 . Bb4 . C5 .|D5 . . . . . . .|C5 . . . . . . .'.split('|'),sung,0,.5); lead(p,'D5 . . . F5 . D5 .|C5 . Bb4 . G4 . . .|Bb4 . . . D5 . F5 .|C5 . . . . . D5 .|C5 . . . G4 . Bb4 .|C5 . . . D5 . C5 .|G4 . . . . . . .'.split('|'),sung,32,.55); M['kite'] = (p,-21,-1)
# the fight: drums and koto, all of it from the first beat. fight and blaze are more hands on the same song, in one circle with it and over the same chords
def battle(name, big, beat8, loud, drums):
    """big: how deep the great drum is. beat8: eight bars for each drum"""
    F = TUNES[name]; c = F['bars'].split(); tune = F['tune']; p = Piece(F['bpm'],64)
    for k, bars, v, pitch in beat8: groove(p,k,bars*2,v,pitch,.16)
    p.put(0,drum(1,big),.3,True); p.put(32,drum(1,big),.3,True)
    drive(p,c*2,.5); bass(p,c*2,((0,0,1),(6,0,.7),(12,1,.7)),.5); lead(p,tune,koto8,0,.85); lead(p,tune[:4],shake,32,.72); lead(p,tune[4:],koto8,48,.9)
    run(p,31,'D4 Eb4 G4 Ab4 C5 D5 Eb5 G5'); run(p,63,'G5 Eb5 D5 C5 Ab4 G4 Eb4 D4'); return p, loud, drums
SHIME = ['XooXooXo|XooXooXo','XooXooXo|XoXoXoXX']
M['stalk'] = battle('fight',.8,[('low',(['X..X..X.|..X.X...']*3+['X..X..X.|X.X.X.XX'])*2,1,1),('mid',(['....X...|....X..x']*3+['....X...|x.x.XXXX'])*2,.85,1.1),('shime',SHIME*4,.42,1),('tom',(['........|......xo']*3+['........|oxxXxXXX'])*2,.7,1)],-15,5)
def more(name, bars, loud, drums, high=None):
    F = TUNES[name]; c = F['bars'].split(); p = Piece(F['bpm'],32)
    for k, b, v, pitch in bars: groove(p,k,b,v,pitch,.16)
    if high: lead(p,F['tune'],high,0,.6); p.put(0,drum(1,.7),.3,True); p.put(16,drum(1,.7),.3,True); drive(p,c,.42,'0:3:1 1:2:.5 2:3:.7 3:3:.9 4:2:.5 5:3:.7 6:3:1 7:2:.5 8:3:.9 9:2:.5 10:3:.7 11:3:1 12:2:.5 13:3:.7 14:3:.9 15:3:.7',1)
    else: drive(p,c,.45,'0:2:.9 1:3:.5 3:3:.8 4:2:.6 6:2:.9 7:3:.5 9:3:.8 10:2:.6 11:3:.9 12:2:.6 14:3:.9',1)
    return p, loud, drums
M['fight'] = more('fight',[('tom',(['X.oX.oX.|X.oX.oX.']*3+['X.oX.oX.|XxXxXXXX'])*2,.8,1.12),('shime',['o.X.o.X.|o.X.o.XX']*8,.4,1.18)],-17,4)
M['blaze'] = more('fight',[('low',['X.X.X.X.|X.X.XxXx','X.X.X.X.|XxXxXXXX']*4,.9,1.15),('mid',['..X...X.|..X...XX']*8,.8,1.25),('high',['XoxoXoxo|XoxoXoxo']*8,.35,1.2)],-16,4,shake)
# Raizo: slower and heavier, the blow in the middle of the bar, a temple bell over it
M['raizo'] = battle('raizo',.62,[('low',(['X..X....|X.....XX']*3+['X..X....|X.X.XXXX'])*2,1,.88),('low',['X.......|X.......']*8,.7,.7),('mid',(['....x.x.|X.......']*3+['....x.x.|X.xXXXXX'])*2,.9,.92),('shime',['XoxoXoxo|XoxoXoxo']*8,.38,.9),('tom',(['......xo|....x.xo']*3+['......xo|xoxXxXXX'])*2,.6,.88)],-14.5,5)
for at in (0,32): M['raizo'][0].put(at,bell('G2',.6,8)); M['raizo'][0].put(at+16,bell('C3',.5,8))
M['fury'] = more('raizo',[('low',['X.xXX.xX|X.xXX.xX','X.xXX.xX|XxXxXXXX']*4,.95,1.05),('tom',['..X...X.|..X.X.XX']*8,.8,1),('high',['XoxoXoxo|XoxoXoxo']*8,.35,1.1)],-15.5,4,shake)
# the end
p = Piece(50,0,False,44); p.koto(P1); p.koto('0:G2:.9 4:C3:.8 8:Eb5:.8 9:D5 10:C5:.7 10.5:Ab4:.7 11:G4 14:D4:.7 15:Eb4:.7 16:D4 8:Ab2:.7 11:G2:.8 16:D3:.8'); C4 = 'G C Ab G D G G'.split(); rolling(p,C4,.22,(0,1,2,1)); groove(p,'low',['X.o.....|x.......']*7,.45,.9); groove(p,'mid',['....o...|....o...']*2+['....x...|....x..o']*5,.3,.9)
lead(p,['G4 . . . Ab4 . G4 .','Eb4 . . . D4 . . .','G4 . . . . . . .'],sung,18,.5); p.koto('28:G2 28.12:D3:.8 28.25:G3:.8 28.4:G4:.7'); p.put(28,hit('low',.6,.8)); p.put(28,bell('G3',.3,7)); M['home'] = (p,-22,-6)
# places: a piece of a long recording laid over its own end, so that it goes round without a seam
def place(loud, T, *layers, over=2.5):
    n, o = int(T*SR), int(over*SR); x = np.zeros(n)
    for id_, a, v, k in layers: y = tone(load(id_)[int(a*SR):int(a*SR)+n+o],**k); y /= np.sqrt((y**2).mean()); w = np.sqrt(np.linspace(0,1,o)); z = y[:n].copy(); z[:o] = z[:o]*w+y[n:]*w[::-1]; x += z*v
    return level(x,loud)
PLACES = { 'falls':place(-17,10,('165108',12,1,{'hp':50}),('274259',20,.35,{'hp':900})), 'river':place(-20,10,('231536',8,1,{'hp':120})), 'wind':place(-20,24,('156992',150,1,{'hp':90})), 'grass':place(-22,14,('744207',58,1,{'hp':420})), 'birds':place(-24,30,('385280',60,1,{'hp':1100})), 'insects':place(-26,16,('365257',26,1,{'hp':1500})), 'rain':place(-20,18,('656754',10,1,{'hp':300}),('274259',5,.25,{'hp':3000})), 'fire':place(-20,12,('249418',1,1,{'hp':90}),over=2) }
# single notes, each at the pitch tunes.json calls its home: the warnings before a blow, and what the hero plays with his weapon
CUES = { 'koto':pluck('D4',1)[:int(1.5*SR)]*.8, 'taiko':(lambda a,b: np.concatenate([a+b[:len(a)],b[len(a):]]) if len(b) > len(a) else a)(hit('low',.7,.85),drum(.7,.66,0)), 'tom':hit('tom',.9), 'shami':shami('G4',1,1.3)*.8, 'biwa':shami('G2',1)*.9, 'flute':flute('D4',1.6,.8), 'kaya':tight(tone(cut('24551',0,2.2,1,.002,1.6),40,9000))*.9, 'bell':bell('C5',.8,3),
    # the warhammer: a great drum, and a horagai, the war conch. conch is its rising call, three seconds long, growing all the way to its end
    'odaiko':drum(.95,.8,1)[:int(1.6*SR)], 'horagai':cut('64830',1.2,1.7,392/385,.02,.7,hp=150), 'conch':(lambda x: x*np.linspace(.12,1,len(x))**1.5)(cut('64830',14.2,3.2,392/385,.2,.15,hp=150)) }
CALLS = { 'warbler':cut('73387',2.6,6.2,1,.3,1.2,hp=950)*.5, 'crow':cut('403978',2.2,4.6,1,.3,1,hp=500)*.5 }
def even(x): return x*min(.95/abs(x).max(),.15/ear(x[:int(.3*SR)]) if len(x) < 3*SR else 9) # all of them equally loud when struck
made = {}
def save(name, x, loop, rate):
    pad = int(.15*SR); y = np.concatenate([x[-pad:],x,x[:pad]]) if loop else x; f = os.path.join(out,name+'.mp3')
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-c:a','libmp3lame','-b:a',rate,f],input=y.astype(np.float32).tobytes(),check=True); made[name] = round(len(x)/SR,4) if loop else 0
if __name__ == '__main__':
    for f in os.listdir(out): f.endswith('.mp3') and os.remove(os.path.join(out,f))
    for k,(p,loud,drums) in M.items(): save(k,p.done(loud,drums),p.loop,'64k' if k in ('stalk','fight','blaze','raizo','fury') else '56k')
    for k,x in PLACES.items(): save(k,x,True,'48k')
    for k,x in CALLS.items(): save(k,x,False,'48k')
    for k,x in CUES.items(): save(k,even(x)*({'horagai':.5,'conch':.8}.get(k,1)),False,'64k') # a held note is louder than a struck one
    json.dump(made,open(os.path.join(out,'list.json'),'w')); print(made,sum(os.path.getsize(os.path.join(out,f)) for f in os.listdir(out))//1000,'kB')
