# Makes the Instagram carousel (7 slides, 1080x1350) from the site's own keyboard and stones.
# Usage: python3 tools/carousel.py <served copy of site/> <address of that copy> <output folder>
import sys, subprocess, os, tempfile
folder, address, out = sys.argv[1], sys.argv[2].rstrip('/'), sys.argv[3]
h = open(folder + '/index.html').read(); a = open(folder + '/app.js').read()
import re
def once(s, x, y): assert s.count(x) == 1, x; return s.replace(x, y)
a = once(a, "cv.width = cv.height = N;\n  const g = cv.getContext('2d')", "cv.width = cv.height = N * 3;\n  const g = cv.getContext('2d')")  # sharper stones, they're shown big
a = once(a, "path = outline(seed);\n  g.save();", "path = outline(seed);\n  g.scale(3, 3); g.save();")
a = once(a, "Enter:'214,130,46'", "Enter:'190,72,64'")
open(folder + '/carousel.js', 'w').write(a)
css = '''<style>
html,body{width:7560px;height:1350px;overflow:hidden!important}body>*:not(#deck){display:none!important}
#deck{position:absolute;left:0;top:0;width:7560px;height:1350px;background:var(--sand);overflow:hidden}#deck *{animation:none!important;transition:none!important}
.sea2{position:absolute;top:0;height:1350px;width:2400px;background:linear-gradient(rgba(4,44,58,.72),rgba(4,44,58,.34) 62%,rgba(4,44,58,.3)),url(img/shallows.jpg) 0 0/2400px 1350px}
#s0{left:0;-webkit-mask:linear-gradient(90deg,#000 1990px,transparent 2260px)}#s6{left:5600px;-webkit-mask:linear-gradient(90deg,transparent 790px,#000 1010px)}
.wash{position:absolute;width:1700px;height:1700px;border-radius:50%}
.t{position:absolute;width:900px;z-index:4}.t h2{font-size:116px;line-height:.98;letter-spacing:-.035em;margin:0;font-weight:600}.t p{font-size:46px;line-height:1.28;margin:30px 0 0;font-weight:400;color:var(--soft);text-wrap:pretty}
.w,.w p{color:#fff!important;text-shadow:0 2px 26px rgba(3,40,48,.4)}.st{position:absolute;filter:drop-shadow(0 26px 24px rgba(20,60,60,.24))}.st canvas{width:100%;height:100%;display:block}
#board{--u:152px!important;position:absolute!important;left:64px;top:640px;margin:0!important;justify-content:start!important;z-index:3}.row{justify-content:center}
.key i{box-shadow:inset 0 0 0 2px rgba(255,255,255,.5),inset 0 -12px 28px rgba(255,255,255,.28),0 16px 30px rgba(3,40,48,.3)!important}
.cell{position:absolute;width:430px;text-align:center;z-index:4}.cell b{display:block;font-size:44px;font-weight:600;line-height:1.1}.cell span{font-size:32px;color:var(--soft);line-height:1.2}
.by2{font-size:34px!important;margin-top:44px!important}.by2 b{font-weight:600;color:var(--ink)}
.pan{position:absolute;z-index:4;width:900px;box-sizing:border-box;background:rgba(255,255,255,.72);border-radius:56px;padding:26px 60px;box-shadow:0 30px 60px rgba(20,60,60,.14)}
.sl{display:flex;align-items:center;height:104px;font-size:44px;font-weight:500}.sl span{width:220px}.sl i{position:relative;flex:1;height:14px;border-radius:9px;background:#cbd9d0}.sl i::before{content:"";position:absolute;left:0;top:0;bottom:0;width:var(--v);background:#0f5a54;border-radius:9px}.sl i::after{content:"";position:absolute;left:var(--v);top:50%;width:46px;height:46px;margin:-23px 0 0 -23px;border-radius:50%;background:#0f5a54}
.url{position:absolute;z-index:4;background:#fff;color:var(--ink);font-weight:600;font-size:56px;padding:30px 56px 34px;border-radius:60px 68px 56px 72px/68px 56px 72px 60px}
.br{position:absolute;z-index:4;display:flex;align-items:center;gap:20px;font-size:46px;font-weight:600}.br img{width:64px;height:64px;border-radius:15px}
</style>'''
js = r'''<script>addEventListener('load',async()=>{await document.fonts.load('600 40px Gabarito');await document.fonts.load('500 40px Gabarito');
const D=document.createElement('div');D.id='deck';const X=n=>n*1080,P=id=>PIECES.find(p=>p.id===id);
const T=(n,y,html,c='',w=900)=>`<div class="t ${c}" style="left:${X(n)+90}px;top:${y}px;width:${w}px">${html}</div>`;
const wash=(n,rgb,y)=>`<div class="wash" style="left:${X(n)-310}px;top:${y}px;background:radial-gradient(closest-side,rgba(${rgb},.55),rgba(${rgb},.3) 50%,rgba(${rgb},0))"></div>`;
const about=id=>ABOUT[id], by=id=>'Sound designers<br><b>'+DESIGNERS[id].join(' and ')+'</b>';
D.innerHTML='<div class="sea2" id="s0"></div><div class="sea2" id="s6"></div>'+wash(3,'242,200,210',-250)+wash(4,'176,202,246',-150)
+`<div class="br w" style="left:90px;top:100px"><img src="img/icon.png">Seaglass</div>`
+T(0,212,'<h2 style="font-size:158px">Your keyboard is too quiet.</h2>','w',930)
+T(1,140,'<h2>Seaglass fixes that.</h2><p>A free Mac app that gives every key a real sound, in every app you type in.</p>','w')
+T(2,110,'<h2>Eight sounds. Pick a stone.</h2>')
+T(3,110,`<h2 style="font-size:190px">Pearl</h2><p style="color:var(--ink);font-weight:500;margin-top:14px">Creamy and cushioned</p>`)+T(3,970,`<p style="margin:0">${about('pearl')}</p><p class="by2">${by('pearl')}</p>`,'',860)
+T(4,110,`<h2 style="font-size:190px">Frost</h2><p style="color:var(--ink);font-weight:500;margin-top:14px">Crisp and glassy</p>`)+T(4,970,`<p style="margin:0">${about('frost')}</p><p class="by2">${by('frost')}</p>`,'',860)
+T(5,110,'<h2>Tune it by ear.</h2><p>Muffled or sharp, close or wide, dry or full of echo.</p>')
+`<div class="pan" style="left:${X(5)+90}px;top:760px">`+[['Volume',66],['Tone',48],['Spread',58],['Reverb',30]].map(([k,v])=>`<div class="sl"><span>${k}</span><i style="--v:${v}%"></i></div>`).join('')+'</div>'
+T(6,170,'<h2 style="font-size:158px">Free for your Mac.</h2><p>Try every sound on the site before you download.</p>','w')
+`<div class="url" style="left:${X(6)+90}px;top:900px">seaglasskeys.web.app</div>`+T(6,1072,'<p style="font-size:36px;margin:0">macOS 14 or later</p>','w');
document.body.append(D);D.append(board);
const stone=(id,x,y,w,an)=>{const e=document.createElement('span'),p=P(id);e.className='st';e.style.cssText=`left:${x}px;top:${y}px;width:${w}px;height:${w}px;z-index:2`;D.append(e);const o=rock(e,p.seed,p.rgb);watch.unobserve(e);o.seen=false;o.angle=an;paint(o,w)};
PIECES.forEach((p,i)=>{const c=i%2,r=i>>1,x=X(2)+90+c*470,y=380+r*228;stone(p.id,x+4,y-16,190,p.seed*.7);const e=document.createElement('div');e.className='cell';e.style.cssText=`left:${x+206}px;top:${y+32}px;width:250px;text-align:left`;e.innerHTML=`<b>${p.name}</b><span>${p.feel}</span>`;D.append(e)});
stone('pearl',X(3)+230,330,640,.5);stone('frost',X(4)+230,330,640,2.5);
stone('whitecap',X(2)-150,1205,260,.4);stone('lantern',X(4)-125,640,250,1.1);stone('kelp',X(5)-135,455,250,.3);
stone('purser',X(5)+640,430,300,2.2);stone('spindrift',X(6)-150,1110,290,1.7);stone('driftwood',X(6)+760,1120,260,.9);
const bp=()=>{board.style.setProperty('--bs','2400px 1350px');for(const k in keys){const b=keys[k].b,q=b.getBoundingClientRect();b.firstChild.style.setProperty('--bx',-q.x+'px');b.firstChild.style.setProperty('--by',-q.y+'px')}};bp();setTimeout(bp,300);
})</script>'''
page = folder + '/carousel.html'
open(page, 'w').write(re.sub(r'app\.js\?v=[0-9a-f]+', 'carousel.js', h).replace('</head>', css + '</head>').replace('</body>', js + '</body>'))
os.makedirs(out, exist_ok=True)
with tempfile.TemporaryDirectory() as t:
    try: subprocess.run(['/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '--headless=new', '--user-data-dir=' + t, '--no-first-run', '--hide-scrollbars', '--force-device-scale-factor=2', '--window-size=7560,1350', '--virtual-time-budget=5000', '--screenshot=' + t + '/s.png', address + '/carousel.html'], capture_output=True, timeout=50)
    except subprocess.TimeoutExpired: pass
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', t + '/s.png', '-vf', 'scale=7560:1350:flags=lanczos', t + '/w.png'], check=True)
    for n in range(7): subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', t + '/w.png', '-vf', f'crop=1080:1350:{n*1080}:0', f'{out}/seaglass-{n+1}.png'], check=True)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', t + '/w.png', '-vf', 'scale=2800:500', out + '/../ig-strip.png'], check=True)
os.remove(page); os.remove(folder + '/carousel.js')
