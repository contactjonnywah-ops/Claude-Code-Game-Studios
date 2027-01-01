# PROTOTYPE - NOT FOR PRODUCTION
# Reads the motion files of the PyBullet package (pybullet_data/data/motions/*.txt, zlib licence): joint positions and turns a frame
import json,sys,numpy as np
def rot(q):
    w,x,y,z=(np.asarray(q)/np.linalg.norm(q,axis=-1,keepdims=True)).T
    return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]).transpose(2,0,1)
def rz(a): z=0*a; o=z+1; return np.array([[np.cos(a),-np.sin(a),z],[np.sin(a),np.cos(a),z],[z,z,o]]).transpose(2,0,1)
def load(f):
    d=json.load(open(f)); F=np.array(d['Frames'],float); i=4; R={}; P={}
    R['root']=rot(F[:,4:8]); P['root']=F[:,1:4]; R['chest']=R['root']@rot(F[:,8:12]); R['neck']=R['chest']@rot(F[:,12:16])
    off=dict(chest=[0,.2361,0],hip=[0,0,.0849],knee=[0,-.4215,0],ank=[0,-.4099,0],sho=[-.0241,.2436,.1831],elb=[0,-.2748,0],hand=[0,-.2589,0])
    P['chest']=P['root']+R['root']@np.array(off['chest'])
    for s,a,sg in(('r',16,1),('l',30,-1)):
        m=np.array([1,1,sg]); th=R['root']@rot(F[:,a:a+4]); sh=th@rz(F[:,a+4]); ft=sh@rot(F[:,a+5:a+9]); up=R['chest']@rot(F[:,a+9:a+13]); lo=up@rz(F[:,a+13])
        P[s+'hip']=P['root']+R['root']@(np.array(off['hip'])*m); P[s+'kne']=P[s+'hip']+th@np.array(off['knee']); P[s+'ank']=P[s+'kne']+sh@np.array(off['ank'])
        P[s+'sho']=P['chest']+R['chest']@(np.array(off['sho'])*m); P[s+'elb']=P[s+'sho']+up@np.array(off['elb']); P[s+'han']=P[s+'elb']+lo@np.array(off['hand'])
        R[s+'thi'],R[s+'shi'],R[s+'foo'],R[s+'arm'],R[s+'for']=th,sh,ft,up,lo
        P[s+'toe']=P[s+'ank']+ft@np.array([.14,-.05,0]); P[s+'hee']=P[s+'ank']+ft@np.array([-.05,-.05,0]); P[s+'kneeflex']=np.degrees(-F[:,a+4]); P[s+'elbflex']=np.degrees(F[:,a+13])
    return F[:,0],P,R,d.get('Loop')
if __name__=='__main__':
    for f in sys.argv[1:]:
        t,P,R,loop=load(f); T=t[:-1].sum(); r=P['root']; yaw=np.degrees(np.unwrap(np.arctan2(-R['root'][:,2,0],R['root'][:,0,0])))
        print(f,len(t),'frames',round(T,2),'s',loop,'moved',np.round(r[-1]-r[0],2),'height',r[:,1].min().round(3),r[:,1].max().round(3),'yaw',yaw[0].round(),yaw[-1].round(),'speed',round(np.linalg.norm((r[-1]-r[0])[[0,2]])/T,2),'lowest foot',round(min(P[s+k][:,1].min() for s in 'lr' for k in('toe','hee')),3))
