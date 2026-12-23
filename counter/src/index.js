// Counts presses of the Download buttons on seaglasskeys.web.app.
// Stores only totals per day and button: no cookies, addresses or visitor ids.
const SITE = 'https://seaglasskeys.web.app';
const PLACES = {menu:'Top menu', hero:'Opening screen', setup:'Setup section', end:'Bottom of page', again:'Download again'};
const today = () => new Intl.DateTimeFormat('en-CA', {timeZone:'America/Los_Angeles'}).format(new Date());

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    if (req.method === 'POST' && url.pathname === '/press') {
      if (req.headers.get('Origin') !== SITE) return new Response(null, {status:403});
      const [place, first] = (await req.text()).slice(0, 20).split(' ');
      if (!Object.hasOwn(PLACES, place)) return new Response(null, {status:400});
      await env.DB.prepare('INSERT INTO presses (day, place, presses, people) VALUES (?1, ?2, 1, ?3) ON CONFLICT (day, place) DO UPDATE SET presses = presses + 1, people = people + ?3')
        .bind(today(), place, first === 'new' ? 1 : 0).run();
      return new Response(null, {status:204, headers:{'Access-Control-Allow-Origin':SITE}});
    }
    if (req.method === 'GET' && url.pathname === '/' + env.VIEW) {
      const {results} = await env.DB.prepare('SELECT day, place, presses, people FROM presses ORDER BY day DESC').all();
      return new Response(page(results), {headers:{'Content-Type':'text/html;charset=utf-8', 'Cache-Control':'no-store', 'X-Robots-Tag':'noindex', 'Referrer-Policy':'no-referrer'}});
    }
    return new Response('Not found', {status:404});
  }
};
function page(rows) {
  const sum = (list, k) => list.reduce((n, r) => n + r[k], 0), now = rows.filter(r => r.day === today());
  const days = [...new Set(rows.map(r => r.day))].slice(0, 30), table = (head, list) => `<table><tr><th>${head}<th>People<th>Presses</tr>${list.map(([a, r]) => `<tr><td>${a}<td>${sum(r, 'people')}<td>${sum(r, 'presses')}</tr>`).join('')}</table>`;
  return `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Seaglass downloads</title>
<link href="https://fonts.googleapis.com/css2?family=Gabarito:wght@400;600&display=swap" rel="stylesheet">
<style>body{font:18px/1.5 Gabarito,system-ui,sans-serif;background:#eef1e8;color:#0b3035;max-width:640px;margin:0 auto;padding:56px 22px}h1{font-size:1.4rem;margin:0}h2{font-size:1.15rem;margin:40px 0 8px}.n{font-size:6rem;line-height:1;font-weight:600;margin:18px 0 4px}p{color:#3d5f61;margin:4px 0}table{width:100%;border-collapse:collapse}th,td{text-align:right;padding:9px 0;border-bottom:1px solid #cbd6cc;font-variant-numeric:tabular-nums}th:first-child,td:first-child{text-align:left}th{font-weight:400;color:#3d5f61}</style>
<h1>Seaglass downloads</h1><div class="n">${sum(rows, 'people')}</div><p>people pressed Download, ${sum(rows, 'presses')} presses in all</p><p>Today: ${sum(now, 'people')} people, ${sum(now, 'presses')} presses</p>
${rows.length ? `<h2>By day</h2>${table('Day', days.map(d => [d, rows.filter(r => r.day === d)]))}<h2>By button</h2>${table('Button', Object.keys(PLACES).map(k => [PLACES[k], rows.filter(r => r.place === k)]).filter(x => x[1].length))}` : '<h2>No presses yet</h2>'}
<p style="margin-top:36px;font-size:.95rem">“People” counts each browser once. A press starts a download; it doesn’t mean the app was installed.</p></html>`;
}
