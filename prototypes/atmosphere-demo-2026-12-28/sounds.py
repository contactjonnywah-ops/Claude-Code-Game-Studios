# PROTOTYPE - NOT FOR PRODUCTION
# Cuts and layers the recordings listed in SOUNDS.md into bake/sounds.mp3 and bake/sounds.json.
# Run: python3 -I sounds.py <folder with the unpacked downloads>
import sys, os, json, subprocess, numpy as np
SR, here, src = 44100, os.path.dirname(os.path.abspath(__file__)), sys.argv[1]
where = {}
for d, _, fs in os.walk(src):
    if 'MACOSX' in d: continue
    for f in fs:
        n, e = os.path.splitext(f)
        if e in ('.wav','.flac','.mp3') or (e == '.ogg' and n not in where): where[n.replace('.mp3','')] = os.path.join(d,f)
raw = {}
def load(n):
    if n not in raw: raw[n] = np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',where[n],'-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True,check=True).stdout,np.float32).astype(float)
    return raw[n]
def L(name, a=0, T=9, v=1, speed=1, at=0, hp=60, lp=20000, fade=.05, rise=.002, tail=0):
    """One layer: T seconds from a, slower or faster, filtered, faded. tail lifts what rings on after the blow"""
    x = load(name)[int(a*SR):int((a+T)*SR)]; n = int(len(x)/speed); x = np.interp(np.arange(n)*speed,np.arange(len(x)),x)
    fr = np.maximum(np.fft.rfftfreq(n,1/SR),1); x = np.fft.irfft(np.fft.rfft(x)/np.sqrt((1+(hp/fr)**6)*(1+(fr/lp)**4)),n)
    if tail: x *= 1+tail*np.clip((np.arange(n)/SR-.02)/.25,0,1)
    x /= abs(x).max()+1e-9; r, f = max(1,int(rise*SR)), min(n,int(fade*SR)); x[:r] *= np.linspace(0,1,r); x[-f:] *= np.linspace(1,0,f)**2
    return int(at*SR), x*v
NK, SK, PK, AK, MK, XK = [a+' Katana '+b for a,b in (('Norse Sword','Blade on Blade'),('Sabre','Blade on Blade'),('Spear','Blade on Blade'),('Axe','Blade on Blade'),('Mace','Blade'),('Seax','Blade on Blade'))]
air = lambda a, T, **k: L('Katana Swing',a,T,hp=320,rise=.03,fade=.08,**k)
edge = lambda a, T, **k: L('Dagger Swing',a,T,hp=600,rise=.03,fade=.07,**k)
slide = lambda a, T, **k: L('Sabre Sheath Fast',a,T,hp=900,rise=.004,fade=.05,**k)
low = lambda v, **k: L('qubodupImpactStone',0,.5,v,**{'lp':700,**k})
sand = lambda n, v=1, **k: L('Fantozzi-Sand'+n,0,.4,v,**{'fade':.1,**k})
kat = lambda **k: L('544508__busiuq__swing-the-katana',.03,.28,**{'rise':.01,'fade':.06,**k})
woo = lambda n, **k: L('263595__porkmuncher__swoosh',(0,.53,1.03,1.55)[n],.2,**{'rise':.01,'fade':.05,'lp':9000,**k})
# Men's voices, taken down a little and pressed as on an old film track: name of the take, where it starts, how long it lasts, how fast
man = lambda n, a, T, speed=.87, **k: [L(n,max(0,a-.03),T+.10,speed=speed,**{'hp':130,'lp':8500,'rise':.012,'fade':.09,**k}),L(n,max(0,a-.03),T+.10,.35,speed=speed*.94,**{'hp':110,'lp':2200,'rise':.012,'fade':.09,**k})]
dying = lambda a, T, **k: man('death pain grunts',a,T,**{'speed':.92,'fade':.25,**k})
SL = ((.125,.40),(.755,.50),(1.51,.68),(2.415,.84)); sla = lambda n, **k: L('512785__nekoninja__samurai-slash2',*SL[n],**{'fade':.14,'hp':80,**k})
R = { # name: loudness, versions
 'swing':(.6,[[kat(),edge(.93,.2,v=.3,speed=.8)],[woo(0,speed=1.15),kat(v=.55,speed=1.15)],[kat(speed=.86),woo(1,v=.5)],[woo(2,speed=1.2),edge(2.52,.22,v=.35,speed=.8)],[kat(speed=1.12),woo(3,v=.6,speed=1.1)]]),
 'swing2':(.75,[[woo(0,speed=.85),kat(v=.8,speed=.9,at=.02)],[woo(1,speed=.9),kat(v=.7,speed=.8,at=.03)],[woo(3,speed=.8),edge(2.07,.24,v=.5,speed=.65)]]),
 'heavy':(.95,[[woo(2,speed=.55,fade=.1),L('Axe Swing',1.48,.3,v=.6,hp=160,rise=.05,fade=.12,speed=.55),kat(v=.6,speed=.65,at=.04)],[woo(1,speed=.5,fade=.1),L('Axe Swing',5.88,.3,v=.6,hp=160,rise=.05,fade=.12,speed=.5),kat(v=.6,speed=.6,at=.05)]]),
 'parry':(1,[[L(NK,13.85,.95,tail=2.2,fade=.4),L(AK,1.16,.6,.9,speed=.7,tail=1,fade=.2)],[L(NK,4.87,.72,tail=2.2,fade=.35),L(AK,.19,.6,.9,speed=.72,tail=1,fade=.2)],[L(PK,.26,.85,tail=1.6,fade=.4),L(AK,.19,.5,.8,speed=.78,fade=.2),L(SK,.45,.6,.9,tail=1.5,fade=.3)],[L(SK,11.29,.9,tail=2,fade=.4),L(AK,1.16,.5,.9,speed=.75,tail=1,fade=.2)]]),
 'clank':(.8,[[L(SK,1.24,.5,tail=.8,fade=.25)],[L(SK,2.64,.6,tail=.8,fade=.3)],[L(SK,10.28,.6,tail=.8,fade=.3)],[L(NK,1.02,.6,tail=.8,fade=.3)]]),
 'block':(.8,[[L(XK,.11,.45,fade=.2),L('Spear Katana Haft on Blade',1.84,.4,.8,speed=.85,fade=.2)],[L(XK,1.2,.42,fade=.2),L('Spear Katana Haft on Blade',.71,.45,.7,speed=.9,fade=.2)],[L(XK,2.95,.45,fade=.2),L('Axe Katana Haft on Blade',.13,.4,.8,speed=.85,fade=.2)],[L(XK,4.71,.5,fade=.2),L('Axe Katana Haft on Blade',.6,.5,.8,speed=.9,fade=.2)]]),
 'break':(1,[[L(MK,2.46,.45,speed=.85,tail=1,fade=.2),L(AK,1.16,.6,.9,speed=.7,tail=1.4,fade=.3),L('Mace Spear Haft',2.99,.4,.8,speed=.8),low(.9,speed=.7)],[L(MK,5.77,.5,speed=.85,tail=1,fade=.2),L(AK,.19,.6,.9,speed=.72,tail=1.4,fade=.3),L('Mace Spear Haft',1.2,.4,.8,speed=.8),low(.9,speed=.65)]]),
 'cut':(1,[[sla(n,v=1,speed=w),slide(s,.15,v=.45,speed=1.15),L(m,0,.45,.75,at=.012,hp=90,speed=p,fade=.15),L(q,0,.5,.65,at=.06,fade=.18)] for n,w,s,m,p,q in ((0,1.1,1.45,'qubodupImpactMeat01',1.1,'squish_04'),(1,1.3,4.8,'qubodupImpactMeat02',1.15,'squish_06'),(0,.95,3.3,'qubodupImpactMeat01',.95,'squish_03'),(1,1.15,7.78,'qubodupImpactMeat02',1.0,'squish_02'),(0,1.25,6.35,'qubodupImpactMeat01',1.2,'squish_05'))]),
 'sever':(1,[[sla(n,v=1,speed=w),slide(s,.17,v=.5,speed=.95),L(h,a,.2,.6,at=.03,speed=1.15,hp=200,fade=.1),L('qubodupImpactMeat02',0,.5,.8,at=.03,speed=.85,fade=.2),L(q,0,1.0,.75,at=.08,hp=90,fade=.4)] for n,w,s,h,a,q in ((2,1,1.45,'Mace Spear Haft',.65,'impactsplat01'),(3,1.1,4.8,'Mace Spear Haft',1.78,'impactsplat08'),(2,.88,7.78,'Spear Spear Haft on Haft',2.3,'impactsplat02'),(3,1.25,3.3,'Mace Spear Haft',5.66,'impactsplat07'))]),
 'stab':(1,[[edge(e,.14,v=.45,speed=1.3),L('qubodupImpactMeat02',0,.5,1,at=.035,speed=p,fade=.2),L('Katana Sheath Fast',2.47,.17,.55,at=.045,lp=3200,speed=.8,fade=.06),L(q,0,.6,.75,at=.07,lp=5000,speed=.85,fade=.2),low(.6,at=.03)] for e,p,q in ((.95,.95,'squish_03'),(1.52,1.05,'squish_06'),(2.09,.9,'squish_01_0'),(.95,1.1,'squish_02'))]),
 'pull':(.85,[[L(q,a,.7,1,hp=110,fade=.25),L('Katana Draw Fast',d,.28,.5,at=.12,lp=5200,rise=.05,fade=.1)] for q,a,d in (('impactsplat05',.05,1.25),('impactsplat04',.1,2.33),('slime_09',0,.22))]),
 'bash':(1,[[L('qubodupImpactMeat02',0,.5,1,speed=p,fade=.2),L('qubodupImpactWood',0,.45,.8,speed=.8),L('Mace Spear Haft',h,.25,.6,speed=.75,fade=.1),low(1,speed=.65)] for p,h in ((.8,2.99),(.72,1.2),(.88,.08))]),
 'spray':(.85,[[L('qubodupImpactMeat02',0,.5,.7,speed=.8,fade=.2),L(a,0,1.4,1,hp=220,speed=.78,fade=.7),L(b,0,1.3,.75,hp=300,at=.22,speed=.7,fade=.7),L('loop_rain',s,1.9,.5,hp=500,lp=7000,rise=.03,fade=1.8),L(c,0,1.1,.5,hp=200,at=.75,speed=.8,fade=.6)] for a,b,s,c in (('splash_01','splash_07',.5,'splash_11'),('splash_07','splash_05',2.2,'splash_08'),('splash_05','splash_01',4.1,'splash_13'))]),
 'draw':(.7,[[L('Katana Draw Fast',a,T,speed=.8,hp=200,fade=.12,tail=.5)] for a,T in ((.2,.5),(1.23,.5),(2.33,.6))]),
 'click':(.55,[[L('Katana Sheath Fast',6.5,.4,speed=.9,hp=200,fade=.15)],[L('Katana Sheath Fast',2.44,.35,speed=.85,hp=200,fade=.12)]]),
 'plate':(.45,[[L('belt-buckle-0'+k,0,.3,.6,speed=.7),L('quiver-leather-squeeze-03',.4,.35,1,hp=150,rise=.04,fade=.12)] for k in '134']),
 'warn':(.4,[[L('sheath-squeeze-0'+k,a,.34,1,hp=250,lp=6000,rise=.03,fade=.12)] for k,a in (('1',.45),('3',.02),('5',.35))]),
 'warn2':(.6,[[L('Katana Draw Slow',7.95,.5,1,hp=300,rise=.12,fade=.12),low(.5,speed=.5,at=.02)],[L('Katana Draw Slow',5.45,.5,1,hp=300,rise=.12,fade=.12),low(.5,speed=.5,at=.02)]]),
 'thud':(.65,[[low(1,speed=p),L('qubodupImpactMeat02',0,.5,.5,lp=900,speed=.7),sand(n,.45,at=.02)] for p,n in ((.6,'L1'),(.68,'R1'),(.55,'R3'))]),
 'slam':(1,[[low(1,speed=.42),L('qubodupImpactMeat02',0,.5,.6,lp=1400,speed=.55),L('splash_12',0,.8,.4,lp=5000,speed=.7,fade=.3)],[low(1,speed=.38),L('qubodupImpactWood',0,.45,.6,lp=1400,speed=.55),L('splash_03',0,.8,.4,lp=5000,speed=.7,fade=.3)]]),
 'land':(.4,[[sand('L2',.8),low(.8,speed=.8)],[sand('R2',.8),low(.8,speed=.75)]]),
 'step':(.2,[[sand(n,hp=150,lp=6000)] for n in ('L1','R1','L2','R2','L3','R3')]),
 'dodge':(.45,[[woo(k,speed=.95,lp=4500),sand(n,.7,at=.12),L('quiver-leather-squeeze-03',.35,.4,.4,hp=150,rise=.05,fade=.15)] for k,n in ((0,'R1'),(1,'L1'),(3,'R3'))]),
 'jump':(.3,[[air(.24,.26,speed=.7),sand('R2',.5)]]),
 'drop':(.4,[[L(AK,a,.45,speed=.9,fade=.2),sand(n,.5,at=.03)] for a,n in ((2.74,'L1'),(4.32,'R1'))]),
 'ouch':(.95,[[slide(3.3,.12,v=.5,speed=1.1),L('qubodupImpactMeat01',0,.5,1,speed=.85,fade=.2),low(.8,speed=.8),L('squish_05',0,.4,.4,at=.04)],[slide(1.45,.12,v=.5,speed=1.1),L('qubodupImpactMeat02',0,.5,1,speed=.9,fade=.2),low(.8,speed=.8),L('squishsplat_impact',0,.3,.5,at=.03)]]),
 'don':(.9,[[low(1,speed=.36,lp=420),L('qubodupImpactWood',0,.45,.3,speed=.4,lp=900)],[low(1,speed=.33,lp=420),L('qubodupImpactMeat02',0,.5,.35,speed=.45,lp=700)]]),
 'ka':(.4,[[L('Spear Spear Haft on Haft',a,.3,fade=.12)] for a in (2.3,4.87,2.99)]),
 'grunt':(.6,[man(*q) for q in (('1yell1',.32,.30),('1yell7',.54,.32),('1yell16',.54,.28),('1yell4',.12,.56,.84),('2yell1',.42,.30),('3grunt1',.54,.30,.84),('3grunt5',.16,.34,.84),('yell12',.24,.44),('yell13',.34,.42),('yell7',.20,.56,.92))]),
 'kiai':(.85,[man(*q) for q in (('yell4',.48,1.0,.90),('yell8',.38,.70),('yell3',.44,.64),('1yell3',.78,.64),('1yell5',.38,.54,.84),('2yell4',.66,1.1),('2yell9',.36,.58),('3yell8',.18,.66),('3yell14',.24,.84,.84),('3yell2',.26,1.1))]),
 'hurt':(.65,[man(*q) for q in (('1yell9',.26,.18,.84),('1yell12',.30,.50,.84),('2yell7',.62,.52),('3yell3',.26,.26),('3yell4',.26,.34),('3grunt4',.28,.16,.80),('yell6',.36,.56,.92))]),
 'die':(.8,[dying(*q) for q in ((.52,1.26),(3.96,1.7),(8.36,.70),(14.46,1.5),(20.40,1.2),(23.88,1.7),(35.98,1.2),(47.40,1.3))]+[man('yell5',.44,1.16,fade=.25),man('2yell8',.18,1.06,fade=.25)]),
 'dread':(.4,[dying(*q) for q in ((17.46,.92),(33.58,1.10),(38.84,.46),(44.96,.88))]),
 'roar':(.95,[man(*q,fade=.3) for q in (('yell11',.48,1.6,.80),('3yell6',.40,1.9,.80),('yell10',.32,1.46,.80))]),
 'beat':(.4,[[low(1,speed=.5,lp=160),low(.6,speed=.45,lp=160,at=.17)]]),
}
STEEL = { 'parry':4, 'clank':3.5, 'block':3, 'break':2.6, 'draw':2.6, 'click':2.4, 'drop':2.4 }  # pressed harder, as on an old film track: more of the ring, less of the first spike
sprite, index, t = [np.zeros(int(.1*SR))], {}, .1; sprite[0][int(.05*SR):int(.05*SR)+20] = .95  # a click to find the start by, as each browser pads mp3 differently
for name, (loud, takes) in R.items():
    index[name] = []
    for layers in takes:
        o = np.zeros(max(a+len(x) for a,x in layers))
        for a, x in layers: o[a:a+len(x)] += x
        o = np.tanh(o/abs(o).max()*STEEL.get(name,1.8)); k = np.nonzero(abs(o) > abs(o).max()*.006)[0]; o = o[k[0]:k[-1]+1]; o *= loud/abs(o).max(); o[-300:] *= np.linspace(1,0,300)
        index[name].append([round(t,4),round(len(o)/SR,4)]); pad = np.zeros(int(.03*SR)); sprite += [o,pad]; t += (len(o)+len(pad))/SR
pcm = np.concatenate(sprite).astype(np.float32).tobytes(); out = os.path.join(here,'bake','sounds')
subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-map_metadata','-1','-b:a','112k',out+'.mp3'],input=pcm,check=True)
json.dump(index,open(out+'.json','w'),separators=(',',':')); print(f"{t:.1f} s, {os.path.getsize(out+'.mp3')//1024} KB, {sum(map(len,index.values()))} clips")
