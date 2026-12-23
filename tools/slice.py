import numpy as np,json,wave
from an import load,onsets,SR
from concurrent.futures import ThreadPoolExecutor
P={'driftwood':('660387',0),'shingle':('609534',0),'spindrift':('382057',1),'kelp':('581070',1),'whitecap':('631609',1),'buoy':('500430',1),'lantern':('551404',1),'purser':('335898',1)}
def cent(s):
    X=np.abs(np.fft.rfft(s*np.hanning(len(s)),8192));f=np.fft.rfftfreq(8192,1/SR);return (X*f).sum()/X.sum()
def cut(x,a,b,pre=.002,fade=.025):
    s=x[max(0,int(a-pre*SR)):int(b)].copy();n=min(int(fade*SR),len(s)//2);s[-n:]*=np.linspace(1,0,n)**1.5;m=int(.001*SR);s[:m]*=np.linspace(0,1,m);return s
def run(k):
    f,noisy=P[k];x=load(f'raw/{f}.mp3',noisy);o,fl,pk=onsets(x);c=[]
    for i in range(1,len(o)-2):
        a,p=o[i];b,q=o[i+1];d=o[i+2][0];pg=(a-o[i-1][0])/SR;g=(b-a)/SR;h=(d-b)/SR
        lim=.6 if k[0]=='_' else .19
        if pg>.075 and .05<g<lim and h>.07 and .08<q/p<.95:
            D=cut(x,a,min(b-.004*SR,a+.2*SR));U=cut(x,b,min(d-.004*SR,b+.15*SR));c.append((p,q/p,D,U,min(g,.15)+min(h,.15)))
    if not c: return k,0,0,None
    med=np.median([v[0] for v in c]);cm=np.median([cent(v[2]) for v in c])
    c.sort(key=lambda v:abs(np.log(v[0]/med))+1.5*abs(np.log(cent(v[2])/cm))-4*v[4])
    c=c[:10];out=[];m={'down':[],'up':[]};pos=0
    for v in c:
        r=np.abs(v[2]).max();r2=np.abs(v[3]).max()
        for kind,s in (('down',v[2]/r*.8),('up',v[3]/r2*.8*float(np.clip(r2/r,.22,.5)))):
            m[kind].append([round(pos/SR,5),round(len(s)/SR,5)]);out+=[s,np.zeros(480,np.float32)];pos+=len(s)+480
    y=np.concatenate(out)
    w=wave.open(f'packs/{k}.wav','wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR);w.writeframes((np.clip(y,-1,1)*32767).astype('<i2').tobytes());w.close()
    # quality: energy decay in slice tail vs peak
    tail=[20*np.log10(np.sqrt((v[2][-1800:-1200]**2).mean())/np.abs(v[2]).max()+1e-9) for v in c]
    return k,len(c),round(len(y)/SR,2),m,int(cm),round(float(np.median(tail)))
with ThreadPoolExecutor(6) as e: R=list(e.map(run,P))
json.dump({r[0]:r[3] for r in R},open('packs/map.json','w'))
for r in R: print(r[0],r[1],r[2],r[4:])
