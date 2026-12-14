// FitDesk yasal sayfaları: Markdown metinlerden Firebase Hosting için HTML üretir.
// Kullanım (fitdesk_app klasöründe): node legal_site/build.js
// Kaynaklar: assets/legal/*.md (uygulama da bunları gösterir) + legal_site/hesap-silme.md
// Çıktı: legal_site/public/

const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const out = path.join(__dirname, 'public');

const pages = [
  { slug: 'gizlilik', src: 'assets/legal/gizlilik-politikasi.md', nav: 'Gizlilik' },
  { slug: 'kosullar', src: 'assets/legal/kullanim-kosullari.md', nav: 'Kullanım Koşulları' },
  { slug: 'saglik', src: 'assets/legal/saglik-uyarisi.md', nav: 'Sağlık Uyarısı' },
  { slug: 'hesap-silme', src: 'legal_site/hesap-silme.md', nav: 'Hesap Silme' },
];

const esc = (s) =>
  s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

// Satır içi: **kalın**, [metin](bağlantı), e-posta adresleri.
function inline(text) {
  let s = esc(text);
  s = s.replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>');
  s = s.replace(/\[(.+?)\]\((.+?)\)/g, '<a href="$2">$1</a>');
  s = s.replace(/(^|[\s(>])([\w.+-]+@[\w-]+\.[\w.]+)/g, '$1<a href="mailto:$2">$2</a>');
  return s;
}

// Metinlerde kullanılan küçük Markdown alt kümesi: #, ##, paragraf, - liste, 1. liste.
function markdown(md) {
  const html = [];
  let title = '';
  let para = [];
  let list = null; // { tag, items }

  const flushPara = () => {
    if (para.length) html.push(`<p>${para.map(inline).join('<br>')}</p>`);
    para = [];
  };
  const flushList = () => {
    if (list) html.push(`<${list.tag}>${list.items.map((i) => `<li>${inline(i)}</li>`).join('')}</${list.tag}>`);
    list = null;
  };

  for (const raw of md.split(/\r?\n/)) {
    const line = raw.trimEnd();
    let m;
    if (!line.trim()) {
      flushPara();
      flushList();
    } else if ((m = line.match(/^# (.+)/))) {
      flushPara(); flushList();
      title = m[1];
      html.push(`<h1>${inline(m[1])}</h1>`);
    } else if ((m = line.match(/^## (.+)/))) {
      flushPara(); flushList();
      html.push(`<h2>${inline(m[1])}</h2>`);
    } else if ((m = line.match(/^(-|\d+\.) (.+)/))) {
      flushPara();
      const tag = m[1] === '-' ? 'ul' : 'ol';
      if (list && list.tag !== tag) flushList();
      if (!list) list = { tag, items: [] };
      list.items.push(m[2]);
    } else {
      flushList();
      para.push(line);
    }
  }
  flushPara();
  flushList();
  return { title, body: html.join('\n') };
}

const logo = fs.readFileSync(path.join(root, 'assets/brand/logo_mark.svg'), 'utf8');
const css = fs.readFileSync(path.join(__dirname, 'style.css'), 'utf8');

function layout({ title, description, body, active }) {
  const nav = pages
    .map((p) => `<a href="/${p.slug}"${p.slug === active ? ' aria-current="page"' : ''}>${p.nav}</a>`)
    .join('');
  return `<!doctype html>
<html lang="tr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title)}</title>
<meta name="description" content="${esc(description)}">
<link rel="icon" href="/logo.svg" type="image/svg+xml">
<style>${css}</style>
</head>
<body>
<header class="top">
  <a class="brand" href="/"><img src="/logo.svg" alt="" width="28" height="28"><span>FitDesk</span></a>
  <nav>${nav}</nav>
</header>
<main>
${body}
</main>
<footer>FitDesk · Samet Arslan · <a href="mailto:fitdesktr@gmail.com">fitdesktr@gmail.com</a></footer>
</body>
</html>
`;
}

fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(out, { recursive: true });
fs.writeFileSync(path.join(out, 'logo.svg'), logo);

for (const p of pages) {
  const { title, body } = markdown(fs.readFileSync(path.join(root, p.src), 'utf8'));
  fs.writeFileSync(
    path.join(out, `${p.slug}.html`),
    layout({ title: `${title} · FitDesk`, description: `FitDesk ${p.nav}`, body, active: p.slug }),
  );
}

const index = `<h1>FitDesk</h1>
<p>Masa başı çalışanlar için mola hatırlatıcısı ve kısa esneme, postür ve nefes egzersizleri.</p>
<ul class="cards">
${pages.map((p) => `<li><a href="/${p.slug}">${p.nav}</a></li>`).join('\n')}
</ul>
<p>Soruların ve destek için: fitdesktr@gmail.com</p>`;
fs.writeFileSync(
  path.join(out, 'index.html'),
  layout({ title: 'FitDesk', description: 'FitDesk yasal metinler ve destek', body: index.replace('fitdesktr@gmail.com', '<a href="mailto:fitdesktr@gmail.com">fitdesktr@gmail.com</a>'), active: '' }),
);

const notFound = `<h1>Sayfa bulunamadı</h1><p><a href="/">Ana sayfaya dön</a></p>`;
fs.writeFileSync(path.join(out, '404.html'), layout({ title: 'Sayfa bulunamadı · FitDesk', description: '', body: notFound, active: '' }));

console.log(`${pages.length + 2} sayfa üretildi → ${path.relative(root, out)}`);
