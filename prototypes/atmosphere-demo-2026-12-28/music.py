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
DRUM = [(2.50,2.1),(4.66,2.1),(6.80,4.2)]
def drum(v=1, pitch=1, k=None): a, T = DRUM[k if k is not None else 2 if v > .8 else 1 if v > .4 else 0]; return tight(cut('95624',a,T,pitch,.001,T*.6,hp=34))*v
def stick(v=1): return tight(tone(cut('95624',4.66,.5,2.3,.001,.35),260,9000))*v
class Piece:
    """beats long, in a circle if it loops: what rings over its end sounds at its beginning"""
    def __init__(s, bpm, beats, loop=True, seconds=None): s.b, s.loop = 60/bpm, loop; s.n = int((seconds or beats*s.b)*SR); s.x = np.zeros(s.n); s.far = np.zeros(s.n)
    def put(s, beat, x, far=.3):
        i = (int(beat*s.b*SR)+np.arange(len(x)))
        if s.loop: i %= s.n
        else: x, i = x[i < s.n], i[i < s.n]
        np.add.at(s.x,i,x); np.add.at(s.far,i,x*far)
    def koto(s, notes, v=.55, at=0):
        for q in notes.split(): b, n, *w = q.split(':'); s.put(at+float(b),pluck(n,v*(float(w[0]) if w else 1)))
    def done(s, loud, room=2.0):
        rng = np.random.default_rng(7); m = int(room*SR); t = np.arange(m)/SR; ir = tone(rng.standard_normal(m)*np.exp(-t*6.9/room)*np.minimum(1,t/.02),180,3800); ir /= np.sqrt((ir**2).sum())
        size = s.n if s.loop else s.n+m; wet = np.fft.irfft(np.fft.rfft(s.far,size)*np.fft.rfft(ir if m <= size else ir[:size],size),size)[:s.n]; x = s.x+wet; return level(x,loud)
def level(x, loud):
    """loud: RMS in dB; what would go over the top is bent, not cut"""
    x = x*10**(loud/20)/np.sqrt((x**2).mean()); return np.where(abs(x) > .7,np.sign(x)*(.7+.27*np.tanh((abs(x)-.7)/.27)),x)
P1 = '0:G4 1:Ab4:.8 1.5:G4:.7 2.5:Eb4:.8 3:D4 4:C4:.7 4.5:D4:.8 5.5:Eb4:.9 6:D4'; P2 = '0:D4 1:G4:.9 1.5:Ab4:.8 2:C5 3:Ab4:.8 3.5:G4:.8 4:Eb4:.9 4.5:D4:.8 5:C4:.7 6:D4'; P3 = '0:C5:.9 1:D5 1.5:Eb5:.9 2:D5:.8 3:C5:.8 3.5:Ab4:.7 4:G4 5:Ab4:.7 5.5:G4:.7 6:Eb4:.8 7:D4'; P4 = '0:G4 1:Eb4:.8 1.5:D4:.8 2.5:C4:.8 3.5:Ab3:.8 4:G3'
fall = '0:D5:.7 .16:C5:.6 .32:Ab4:.6 .5:G4:.8'
M = {}
p = Piece(60,50); [p.put(b,breath(k,v)) for b,k,v in ((1,'ro',.62),(14,'chi',.6),(29,'rise',.62))]; p.koto('11.5:C3:.9 25:D4:.7 26.2:Eb4:.6 27:D4:.6 37.5:G2 40:Ab3:.6 41.5:G3:.7 45:D4:.5 45.6:C4:.45 46.6:G3:.6 0:G2:.8'); M['grief'] = (p,-24)
p = Piece(58,64); p.koto(P1); p.koto(P2,at=8); p.koto(fall,at=21.5); p.koto(P3,at=24); p.koto('0:G4:.7 1:Eb4:.6 1.5:D4:.6 4:C4:.6 4.5:D4:.7',at=32); p.koto(fall,at=47); p.koto(P4,at=48); p.koto(fall,.4,58); p.koto(' '.join(f'{b}:{n}:.85' for b,n in ((0,'G2'),(4,'C3'),(8,'D3'),(12,'G2'),(16,'G2'),(20,'D3'),(24,'C3'),(28,'G2'),(32,'Ab2'),(36,'G2'),(40,'C3'),(44,'G2'),(48,'C3'),(52,'G2'),(58,'G2')))); [p.put(b,breath(k,v)) for b,k,v in ((15.7,'high',.40),(39.7,'grief',.40),(53.5,'low',.42))]; M['road'] = (p,-23)
p = Piece(92,64); A = { 'G':'G3 D4 G4 Bb4 D5 Bb4 G4 D4', 'F':'F3 C4 F4 C5 D5 C5 F4 C4', 'C':'C3 G3 C4 F4 G4 F4 C4 G3', 'D':'D3 C4 D4 G4 C5 G4 D4 C4', 'B':'Bb3 D4 F4 Bb4 D5 Bb4 F4 D4' }
for i, c in enumerate('GGFFCCGDGGBFCDGG'):
    for j, n in enumerate(A[c].split()): p.koto(f'{i*4+j*.5}:{n}:{(.95,.55,.7,.6,.85,.6,.65,.5)[j]}',.5)
    p.koto(f"{i*4}:{dict(G='G2',F='F2',C='C3',D='D3',B='Bb2')[c]}:.8"); p.put(i*4,drum(.42,.8)); p.put(i*4+2.5,drum(.22,1)); p.put(i*4+3.5,drum(.16,1.1))
[p.put(b,breath(k,v)) for b,k,v in ((15.8,'high',.62),(33,'middle',.5),(47.8,'high',.62))]; M['kite'] = (p,-21)
p = Piece(100,32)
for i in range(8): p.put(i*4,drum(1,.78)); p.put(i*4+(3.5 if i%2 else 3),drum(.35,.85)); i%4 == 3 and p.put(i*4+2,drum(.5,.8))
p.koto('0:G2:.8 16:Ab2:.8 30:G2:.5'); M['stalk'] = (p,-22)
p = Piece(100,32); rng = np.random.default_rng(3)
for i in range(8):
    for b, v, q in ((1.5,.55,.85),(2,.9,.8),(3,.5,.9),(3.5,.65,.85)): p.put(i*4+b,drum(v,q))
    for j in range(16): p.put(i*4+j/4+rng.normal()*.008,stick((.42,.12,.22,.14)[j%4]*(1.25 if j in (6,14) else 1)),.15)
    p.koto(f"{i*4}:G2:.9 {i*4+.75}:G2:.6 {i*4+1.5}:{('Ab2','G2','C3','Ab2')[i%4]}:.8 {i*4+2.5}:G2:.6 {i*4+3.25}:{('D3','C3','D3','Ab2')[i%4]}:.7",.7)
for j in range(12): p.put(29+j*.25,drum(.3+.06*j,.95-.012*j,1))
M['fight'] = (p,-19)
p = Piece(84,32); t3 = 1/3
for i in range(8):
    p.put(i*4,drum(1.1,.62)); p.put(i*4+2*t3,drum(.5,.72)); p.put(i*4+2,drum(.9,.68)); p.put(i*4+3+t3,drum(.55,.8)); p.put(i*4+3+2*t3,drum(.7,.76)); p.koto(f"{i*4}:G2 {i*4+2}:{('G2','Ab2')[i%2]}:.8",.8)
    for j in range(12): p.put(i*4+j*t3,stick((.36,.12,.2)[j%3]),.15)
for j in range(24): p.koto(f"{12+j*t3/2}:{('G3','Ab3')[j%2]}:{.35+.02*j}",.5) # low: the high strings belong to the warnings
for j in range(9): p.put(29+j*t3,drum(.4+.07*j,.85-.015*j,1))
p.put(17,breath('turn',.9),.5); M['raizo'] = (p,-18.5)
# what comes on top once he fights well: in the same circle as fight and raizo, hardly any high string, so that the plucks that warn of a blow stay clear
p = Piece(100,32); rng = np.random.default_rng(5)
for i in range(8):
    for b, v, q in ((0,.8,1.0),(.75,.5,1.12),(1,.62,1.05),(1.75,.5,1.12),(2.5,.7,1.0),(2.75,.5,1.12),(3,.62,1.05),(3.25,.45,1.15),(3.5,.75,.95),(3.75,.6,1.0)): p.put(i*4+b,drum(v,q,1))
    for j in range(16): p.put(i*4+j/4+rng.normal()*.005,stick((.55,.30,.42,.34)[j%4]),.12)
    for j, n in enumerate(('G3 G3 Ab3 G3 C4 Ab3 G3 D3','G3 G3 Ab3 G3 D3 Eb3 D3 C3')[i%2].split()): p.koto(f'{i*4+j/2}:{n}:{(.9,.6)[j%2]}',.62)
[p.put(b,breath(k,v),.4) for b,k,v in ((0,'rise',.8),(16,'turn',.8))]
for j in range(16): p.put(28+j*.25,drum(.35+.04*j,1.12-.012*j,0))
M['blaze'] = (p,-19)
p = Piece(84,32)
for i in range(8):
    for j, v in enumerate((.9,.4,.55,.7,.4,.6,.85,.4,.55,.7,.6,.75)): p.put(i*4+j*t3,drum(v,.92+.05*(j%3),1))
    for j in range(24): p.put(i*4+j*t3/2,stick((.5,.24,.34,.26,.38,.28)[j%6]),.12)
    for j, n in enumerate(('G3 Ab3 G3 D3 Eb3 D3','G3 C4 Ab3 G3 Eb3 D3')[i%2].split()): p.koto(f'{i*4+j*2*t3}:{n}:.9',.65)
[p.put(b,breath(k,v),.4) for b,k,v in ((0,'high',.85),(16,'rise',.85))]
M['fury'] = (p,-19)
p = Piece(50,0,False,44); p.koto(P1); p.koto('0:G2:.9 4:C3:.8 8:Eb5:.8 9:D5 10:C5:.7 10.5:Ab4:.7 11:G4 14:D4:.7 15:Eb4:.7 16:D4 8:Ab2:.7 11:G2:.8 16:D3:.8'); p.put(18.2,breath('grief',.5)); p.koto(fall,at=26.2); p.put(27,breath('last',.6)); p.koto('27:G2 27.12:D3:.8 27.25:G3:.8 27.4:G4:.7 34:G2:.6'); M['home'] = (p,-22)
# places: a piece of a long recording laid over its own end, so that it goes round without a seam
def place(loud, T, *layers, over=2.5):
    n, o = int(T*SR), int(over*SR); x = np.zeros(n)
    for id_, a, v, k in layers: y = tone(load(id_)[int(a*SR):int(a*SR)+n+o],**k); y /= np.sqrt((y**2).mean()); w = np.sqrt(np.linspace(0,1,o)); z = y[:n].copy(); z[:o] = z[:o]*w+y[n:]*w[::-1]; x += z*v
    return level(x,loud)
PLACES = { 'falls':place(-17,10,('165108',12,1,{'hp':50}),('274259',20,.35,{'hp':900})), 'river':place(-20,10,('231536',8,1,{'hp':120})), 'wind':place(-20,24,('156992',150,1,{'hp':90})), 'grass':place(-22,14,('744207',58,1,{'hp':420})), 'birds':place(-24,30,('385280',60,1,{'hp':1100})), 'insects':place(-26,16,('365257',26,1,{'hp':1500})), 'rain':place(-20,18,('656754',10,1,{'hp':300}),('274259',5,.25,{'hp':3000})), 'fire':place(-20,12,('249418',1,1,{'hp':90}),over=2) }
# one string and one deep drum: score.js plays them on the beats before a blow lands
CUES = { 'koto':pluck('D4',1)[:int(1.5*SR)]*.8, 'taiko':drum(1,.66,0)*.9 }
CALLS = { 'warbler':cut('73387',2.6,6.2,1,.3,1.2,hp=950)*.5, 'crow':cut('403978',2.2,4.6,1,.3,1,hp=500)*.5 }
made = {}
def save(name, x, loop, rate):
    pad = int(.15*SR); y = np.concatenate([x[-pad:],x,x[:pad]]) if loop else x; f = os.path.join(out,name+'.mp3')
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-c:a','libmp3lame','-b:a',rate,f],input=y.astype(np.float32).tobytes(),check=True); made[name] = round(len(x)/SR,4) if loop else 0
if __name__ == '__main__':
    for f in os.listdir(out): f.endswith('.mp3') and os.remove(os.path.join(out,f))
    for k,(p,loud) in M.items(): save(k,p.done(loud),p.loop,'64k')
    for k,x in PLACES.items(): save(k,x,True,'48k')
    for k,x in CALLS.items(): save(k,x,False,'48k')
    for k,x in CUES.items(): save(k,x,False,'64k')
    json.dump(made,open(os.path.join(out,'list.json'),'w')); print(made,sum(os.path.getsize(os.path.join(out,f)) for f in os.listdir(out))//1000,'kB')
