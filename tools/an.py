import numpy as np,subprocess,sys,glob
SR=48000
def load(f,dn=False):
    r=subprocess.run(['ffmpeg','-v','error','-i',f,'-ac','1','-ar',str(SR),'-af','highpass=f=50'+(',afftdn=nr=14:nf=-38:tn=1' if dn else ''),'-f','f32le','-'],capture_output=True).stdout
    return np.frombuffer(r,np.float32)
def onsets(x):
    h=SR//500; n=len(x)//h
    e=np.sqrt((x[:n*h].reshape(n,h)**2).mean(1))+1e-7
    floor=np.percentile(e,15); pk=np.percentile(e,99.5)
    out=[];i=5
    while i<n-5:
        prev=e[max(0,i-8):i-1].mean()
        if e[i]>pk*.10 and e[i]>prev*3.0 and e[i]>floor*4:
            p=e[i:i+12].max(); out.append((i*h,p)); i+=16
        else:i+=1
    return out,floor,pk
if __name__=='__main__':
  for f in sorted(glob.glob('raw/*.mp3')):
    x=load(f);o,fl,pk=onsets(x);t=np.array([a/SR for a,_ in o]);g=np.diff(t) if len(t)>1 else np.array([0])
    X=np.abs(np.fft.rfft(x[:SR*20]));fr=np.fft.rfftfreq(len(x[:SR*20]),1/SR)
    print(f,'dur%.1f'%(len(x)/SR),'on',len(o),'snr%.0fdB'%(20*np.log10(pk/fl)),'cent%d'%((X*fr).sum()/X.sum()),'gaps',np.round(np.percentile(g,[10,50,90]),3),[(round(a/SR,2),round(float(p/pk),2)) for a,p in o[:12]])
