# PROTOTYPE - NOT FOR PRODUCTION
# The recorded walk and run as 20 values a stride, beside people.json. Run: python3 -I tests/tools/people_stride.py <folder with humanoid3d_walk.txt and humanoid3d_run.txt>
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent)); from people_read import *
np.set_printoptions(linewidth=220,suppress=True,precision=1)
mem=json.load(open(pathlib.Path(__file__).resolve().parents[2] / 'addons/living_bodies/people.json')); out={}
for how,f in (('walk','humanoid3d_walk.txt'),('run','humanoid3d_run.txt')):
    t,P,R,_=load(pathlib.Path(sys.argv[1]) / f); n=len(t)-1; T=t[:-1].sum(); mv=P['root'][-1]-P['root'][0]; h=mv*[1,0,1]/np.linalg.norm(mv*[1,0,1]); side=np.cross(h,[0,1,0]) # right
    res={}; 
    def cyc(a): return np.asarray(a)[:n]
    def el(v): return np.degrees(np.arctan2(v@h,-v[:,1]))
    rt=cyc(P['root']-np.outer(np.arange(len(t))/n,mv)); D={}
    for s in 'lr':
        low=cyc(np.minimum(P[s+'toe'][:,1],P[s+'hee'][:,1])); ax=cyc((P[s+'ank']-P['root'])@h); vy=np.gradient(cyc(P[s+'ank']@h)); 
        v=(np.roll(cyc(P[s+'ank']@h),-1)-cyc(P[s+'ank']@h)); v[-1]=v[-2]; on=(v*n/T<(.45 if how=='walk' else 1.3))
        # longest run of contact
        best=(0,0)
        for a in range(n):
            if on[a] and not on[a-1]:
                k=0
                while on[(a+k)%n] and k<n:k+=1
                if k>best[1]: best=(a,k)
        a,k=best; x=np.linspace(0,1,21)[:20]
        def res20(c): c=cyc(c); return np.interp(a+x*n,np.arange(-n,3*n),np.tile(c,4))
        ft=R[s+'foo'][:,:,0]; sg=1 if s=='r' else -1
        D[s]=dict(off=k/n,thigh=res20(el(P[s+'kne']-P[s+'hip'])),knee=res20(P[s+'kneeflex']),foot=res20(np.degrees(np.arcsin(np.clip(ft[:,1],-1,1)))),arm=res20(el(P[s+'elb']-P[s+'sho'])),elbow=res20(P[s+'elbflex']),
          pel=res20(np.degrees(np.arcsin(R['root'][:,:,2]@h))*sg),che=res20(np.degrees(np.arcsin(R['chest'][:,:,2]@h))*sg),drop=res20(np.degrees(np.arcsin(R['root'][:,1,2]))*sg),
          hips=res20((P['lhip'][:,1]+P['rhip'][:,1])/2*100),sid=res20(np.append(rt,rt[:1],0)@side*100*sg),wide=res20((P[s+'ank']-P['root'])@side*100*sg),back=res20((P[s+'ank']-P['root'])@h*100),lift=res20(np.minimum(P[s+'toe'][:,1],P[s+'hee'][:,1])*100),lean=res20(np.degrees(np.arctan2(R['chest'][:,:,1]@h,R['chest'][:,1,1]))),
          kside=res20((P[s+'kne']-P['root'])@side*100*sg))
    print('=====',how,'speed %.2f cadence %.0f'%(np.linalg.norm(mv)/T,120/T)); out[how]={'speed':np.linalg.norm(mv)/T,'stride_s':T}
    for k in D['l']:
        a=(D['l'][k]+D['r'][k])/2; out[how][k]=np.round(a,2).tolist(); print('%-6s'%k,np.round(a,1) if k!='off' else round(float(a),3), '' if k=='off' else 'L-R %.1f'%np.abs(D['l'][k]-D['r'][k]).mean())
        if k in mem[how] and k!='off': print('   mem',np.array(mem[how][k],float), 'diff %.1f'%np.abs(a-np.array(mem[how][k])).mean())

