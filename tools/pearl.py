# Cuts and shapes Pearl from Freesound 815614 (CC0). Run in tools/ with the recording at raw/815614.mp3.
import numpy as np,json,wave,subprocess
SR=48000
from an import onsets
def ff(f,af):
    return np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',f,'-ac','1','-ar',str(SR),'-af',af,'-f','f32le','-'],capture_output=True).stdout,np.float32).copy()
F='raw/815614.mp3'
raw=ff(F,'highpass=f=50')
# warm, rounded, no fizz: gentle broad moves only, so it still sounds like the recording
EQ=('highpass=f=165,highpass=f=100,lowshelf=f=170:g=-4,afftdn=nr=10:nf=-45:tn=1,equalizer=f=330:t=q:w=0.8:g=1.5,'
    'equalizer=f=1300:t=q:w=0.8:g=5.5,equalizer=f=3400:t=q:w=0.9:g=-1.5,highshelf=f=5000:g=-5,lowpass=f=10000')
wet=ff(F,EQ)
wet=wet[1200:] # afftdn delays its output by 1200 samples
n=min(len(raw),len(wet)); raw,wet=raw[:n],wet[:n]
o,fl,pk=onsets(raw)
def spec(s):
    X=np.abs(np.fft.rfft(s*np.hanning(len(s)),8192))**2; return X,np.fft.rfftfreq(8192,1/SR)
def feats(s):
    X,f=spec(s); T=X.sum(); b=lambda a,c:X[(f>=a)&(f<c)].sum()/T
    band=[10*np.log10(b(a,c)+1e-9) for a,c in ((75,200),(200,450),(450,1000),(1000,2200),(2200,4500),(4500,9000))]
    return np.array(band),(np.sqrt(X)*f).sum()/np.sqrt(X).sum()
def cut(x,a,L,att,hold,tau):
    a=int(a-.003*SR); s=x[max(0,a):a+int(L*SR)].astype(np.float64).copy(); m=int(att*SR)
    s[:m]*=np.sin(np.linspace(0,np.pi/2,m))**2
    t=np.arange(len(s))/SR; s*=np.where(t<hold,1,np.exp(-(t-hold)/tau)) # dampened tail
    k=int(.02*SR); s[-k:]*=np.linspace(1,0,k)**1.5; return s
C=[]
for i in range(1,len(o)-2):
    a,p=o[i];b,q=o[i+1];c=o[i+2][0];pg=(a-o[i-1][0])/SR;g=(b-a)/SR;h=(c-b)/SR
    if pg>.07 and .055<g<.19 and h>.065 and .08<q/p<.95 and p>pk*.25:
        D=cut(wet,a,min(g-.005,.15),.0022,.028,.034); U=cut(wet,b,min(h-.005,.12),.0022,.018,.026)
        C.append(dict(a=a,p=p,r=q/p,D=D,U=U,fd=feats(D),fu=feats(U),g=g,h=h))
print('candidate presses',len(C))
B=np.array([c['fd'][0] for c in C]); med=np.median(B,0); med[-1]-=2 # lean to the softer ones
for c in C: c['s']=np.abs(c['fd'][0]-med).mean()+.35*np.abs(c['fu'][0]-np.median([x['fu'][0] for x in C],0)).mean()+12*max(0,.09-c['g'])*10/3+12*max(0,.09-c['h'])*10/3
pk_ms=lambda s:1000*np.abs(s).argmax()/SR
C=[c for c in C if pk_ms(c['D'])<9 and pk_ms(c['U'])<11]; print('prompt ones',len(C))
md=np.median([c['fd'][1] for c in C]); mu=np.median([c['fu'][1] for c in C])
for c in C: 
    X,f=spec(c['D']);Y,_=spec(c['U']);bass=X[f<150].sum()/X.sum();bu=Y[f<150].sum()/Y.sum()
    c['s']+=9*abs(np.log(c['fd'][1]/md))+9*abs(np.log(c['fu'][1]/mu))+25*max(0,bass-.15)+10*max(0,bu-.2)
C.sort(key=lambda c:c['s']); C=C[:10]
rms=lambda s:np.sqrt((s[:int(.05*SR)]**2).mean())
def norm(sl,tgt):
    out=[s/rms(s) for s in sl]; k=tgt/max(np.abs(s).max() for s in out); return [s*k for s in out]
D=norm([c['D'] for c in C],.8); U=norm([c['U'] for c in C],.8*.34)
m={'down':[],'up':[]};out=[];pos=0
for d,u in zip(D,U):
    for k,s in (('down',d),('up',u)):
        m[k].append([round(pos/SR,5),round(len(s)/SR,5)]);out+=[s,np.zeros(480)];pos+=len(s)+480
y=np.concatenate(out);w=wave.open('packs/pearl.wav','wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR);w.writeframes((np.clip(y,-1,1)*32767).astype('<i2').tobytes());w.close()
json.dump({'pearl':m},open('packs/pearl.json','w'))
R=[cut(raw,c['a'],.15,.0002,1,1) for c in C]
def wv(p):
    w=wave.open(p);return np.frombuffer(w.readframes(w.getnframes()),'<i2')/32767
def ring(s): # narrow peaks over a smoothed spectrum = metallic / hollow resonance
    X,f=spec(s);L=10*np.log10(X+1e-12);sm=np.convolve(L,np.ones(61)/61,'same');k=(f>800)&(f<6000);return (L-sm)[k].max()
def t20(s):
    e=np.convolve(s**2,np.ones(144)/144,'same');i=e.argmax();j=np.where(e[i:]<e[i]*.01)[0];return 1000*(j[0] if len(j) else len(s)-i)/SR
def row(name,sl):
    f=[feats(s) for s in sl];X=[spec(s) for s in sl];share=lambda a,b:np.median([x[(q>=a)&(q<b)].sum()/x.sum() for x,q in X])*100
    lv=20*np.log10([rms(s) for s in sl])
    print(f"{name:11}n{len(sl):<3}bright {np.median([v[1] for v in f]):5.0f}Hz  <150Hz {share(0,150):4.1f}%  150-600 {share(150,600):4.1f}%  600-2.5k {share(600,2500):4.1f}%  >4k {share(4000,24000):5.2f}%  ring {np.median([ring(s) for s in sl]):4.1f}dB  fade {np.median([t20(s) for s in sl]):4.0f}ms  level+-{lv.std():.1f}dB tone+-{100*np.std([v[1] for v in f])/np.mean([v[1] for v in f]):.0f}%")
row('RAW rainy',R);row('PEARL down',D);row('PEARL up',U)
M=json.load(open('../site/sounds/map.json'))
for k in M:
    x=wv(f'../site/sounds/{k}.wav');row(k,[x[int(a*SR):int((a+l)*SR)] for a,l in M[k]['down']])

pkms=[1000*np.abs(d).argmax()/SR for d in D]; print('peak arrives after %.1f ms (max %.1f)'%(np.median(pkms),max(pkms)))
print('slice end level %.0f dB'%np.median([20*np.log10(np.sqrt((d[-1400:-960]**2).mean())/np.abs(d).max()+1e-9) for d in D]), 'clipped',int((np.abs(y)>=1).sum()))
# typing clip: four slow presses, then a sentence at a natural pace
rg=np.random.default_rng(7);T=[];t=.4
for _ in range(4): T.append((t,.11));t+=.62
t+=.35
for ch in 'the quick brown fox jumps over the lazy dog and keeps on typing by the sea ':
    T.append((t,rg.uniform(.07,.11)));t+=rg.uniform(.095,.155)*(1.35 if ch==' ' else 1)
z=np.zeros(int((t+.8)*SR));last=-1
def put(s,t,r):
    q=np.interp(np.arange(0,len(s)-1,r),np.arange(len(s)),s);i=int(t*SR);z[i:i+len(q)]+=q
for t0,h in T:
    j=last
    while j==last: j=int(rg.integers(len(D)))
    last=j;r=rg.uniform(.985,1.015);v=rg.uniform(.9,1);put(D[j]*v,t0,r);put(U[j]*v,t0+h,r)
z*=.8/np.abs(z).max();w=wave.open('clip.wav','wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR);w.writeframes((z*32767).astype('<i2').tobytes());w.close();print('clip',round(len(z)/SR,1),'s')
