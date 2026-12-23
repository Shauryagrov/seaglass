# Makes the link preview (site/img/share.jpg) from the site's own keyboard and stones.
# Usage: python3 tools/share.py <served copy of site/> <address of that copy>, with Google Chrome installed.
import sys, subprocess, os, tempfile
folder, address = sys.argv[1], sys.argv[2].rstrip('/')
h = open(folder + '/index.html').read()
css = '''<style>
html,body{width:1200px;height:630px;overflow:hidden!important;background:#2f7f8f}main,footer,nav,.cta,.lead small,.hint,.orbit{display:none!important}
#top{position:absolute!important;inset:0;height:630px!important;min-height:0!important;padding:0!important;display:block!important;overflow:hidden}
.sea{inset:-4px!important;transform:none!important;opacity:1!important}.sea::before{display:none!important}.sea::after{-webkit-mask:none!important;mask:none!important;background:linear-gradient(rgba(4,44,58,.66),rgba(4,44,58,.30)),url(img/shallows.jpg) center 40%/cover!important}
#name{position:absolute;z-index:3;left:0;right:0;top:36px;display:flex;gap:14px;justify-content:center;align-items:center;color:#fff;font-size:42px;font-weight:600;letter-spacing:-.01em}#name img{width:50px;height:50px;border-radius:12px}
.intro{position:absolute!important;left:0;right:0;top:112px;margin:0!important;padding:0!important}
h1{font-size:92px!important;line-height:1!important;margin:0!important;color:#fff}.lead p{font-size:35px!important;margin:12px auto 0!important;max-width:none!important;color:#fff}
#board{--u:70px!important;position:absolute!important;left:0;right:0;top:322px;margin:0!important}
.pin{position:absolute!important;z-index:4}
</style>'''
js = '''<script>addEventListener('load',()=>{const n=document.createElement('div');n.id='name';n.innerHTML='<img src="img/icon.png" alt="">Seaglass';$('top').append(n);
document.querySelector('.lead p').textContent='Real keyboard sounds for your Mac. Free.';
[['whitecap',-34,150,170],['purser',1068,120,160],['lantern',-26,424,168],['frost',1062,404,176]].forEach(([id,x,y,w])=>{const p=PIECES.find(q=>q.id===id),e=document.createElement('span');e.className='rock pin';e.style.cssText=`left:${x}px;top:${y}px;width:${w}px;height:${w}px`;$('top').append(e);rock(e,p.seed,p.rgb)});frost()})</script>'''
page = folder + '/share-page.html'
open(page, 'w').write(h.replace('</head>', css + '</head>').replace('</body>', js + '</body>'))
with tempfile.TemporaryDirectory() as t:
    try: subprocess.run(['/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '--headless=new', '--user-data-dir=' + t, '--no-first-run', '--hide-scrollbars', '--force-device-scale-factor=2', '--window-size=1200,630', '--virtual-time-budget=5000', '--screenshot=' + t + '/s.png', address + '/share-page.html'], capture_output=True, timeout=45)
    except subprocess.TimeoutExpired: pass
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', t + '/s.png', '-vf', 'scale=1200:630:flags=lanczos', '-q:v', '2', folder + '/img/share.jpg'], check=True)
os.remove(page)
