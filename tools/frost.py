# Cuts and shapes Frost from Freesound 709460 (CC0). Run in tools/ with the recording at raw/709460.mp3.
import numpy as np,sys
from an import onsets,SR
import subprocess
def ff(f,af):
    return np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',f,'-ac','1','-ar',str(SR),'-af',af,'-f','f32le','-'],capture_output=True).stdout,np.float32).copy()
def pairs(x,gmin=.05):
    o,fl,pk=onsets(x);C=[]
    for i in range(1,len(o)-2):
        a,p=o[i];b,q=o[i+1];c=o[i+2][0];pg=(a-o[i-1][0])/SR;g=(b-a)/SR;h=(c-b)/SR
        if pg>.07 and gmin<g<.2 and h>.06 and .06<q/p<.95 and p>pk*.2: C.append((a,b,c,p,q))
    return C
import numpy as np,json,wave,sys,os
# name: source, extra glass (dB), noise cleanup
V={'aurora':('709460',2.0,8),'nuphy':('686168',3.0,10),'red':('489422',1.5,10)}
name='aurora';src,glass,nr=V[name]
AF=(f'highpass=f=95,afftdn=nr={nr}:nf=-50:tn=1,equalizer=f=260:t=q:w=0.8:g=2,equalizer=f=1000:t=q:w=1:g=-1.5,'
    f'equalizer=f=3100:t=q:w=1:g={glass},equalizer=f=4700:t=q:w=3:g={glass+1},highshelf=f=8000:g=-5')
x=ff(f'raw/{src}.mp3',AF); C=pairs(x,.06)
def spec(s): return np.abs(np.fft.rfft(s,16384))**2
f=np.fft.rfftfreq(16384,1/SR);B=((95,200),(200,500),(500,1200),(1200,2300),(2300,3600),(3600,5500),(5500,9000),(9000,20000))
def bands(s):
    X=spec(s);return np.array([10*np.log10(X[(f>=a)&(f<b)].sum()/X.sum()+1e-6) for a,b in B])
def cut(a,n,hold,tau): # keep the natural sound; only ease the room tail down
    a=int(a-.002*SR);s=x[a:a+int(n)].astype(float).copy();T=np.arange(len(s))/SR;s*=np.where(T<hold,1,np.exp(-(T-hold)/tau))
    m=int(.0008*SR);s[:m]*=np.linspace(0,1,m);k=int(.018*SR);s[-k:]*=np.linspace(1,0,k)**1.5;return s
R=[]
for a,b,c,p,q in C:
    d=cut(a,min(b-a-.003*SR,.16*SR),.06,.035);u=cut(b,min(c-b-.003*SR,.13*SR),.045,.03)
    lead=1000*np.abs(d).argmax()/SR
    if len(d)>.055*SR and len(u)>.055*SR and lead<16: R.append([d,u,bands(d),bands(u),np.abs(u).max()/np.abs(d).max(),(b-a)/SR])
md=np.median([r[2] for r in R],0);mu=np.median([r[3] for r in R],0)
R.sort(key=lambda r:np.abs(r[2]-md).mean()+.5*np.abs(r[3]-mu).mean()-12*min(r[5],.13));print(name,'usable',len(R));R=R[:10]
rms=lambda s:np.sqrt((s[:int(.05*SR)]**2).mean())
D=[r[0]/rms(r[0]) for r in R];pk=max(np.abs(d).max() for d in D);D=[d*.8/pk for d in D]
U=[r[1]/np.abs(r[1]).max()*.8*np.clip(r[4],.24,.45) for r in R]
m={'down':[],'up':[]};out=[];pos=0
for d,u in zip(D,U):
    for k,s in(('down',d),('up',u)): m[k].append([round(pos/SR,5),round(len(s)/SR,5)]);out+=[s,np.zeros(480)];pos+=len(s)+480
os.makedirs(name,exist_ok=True);y=np.concatenate(out);w=wave.open(name+'/frost.wav','wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR);w.writeframes((np.clip(y,-1,1)*32767).astype('<i2').tobytes());w.close();json.dump({'frost':m},open(name+'/frost.json','w'))
