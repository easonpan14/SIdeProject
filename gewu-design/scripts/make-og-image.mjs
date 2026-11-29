// 產生社群分享預設縮圖 public/og-default.jpg（1200 × 630）
// 分享到 Facebook、LINE、Slack 時顯示的圖片。改了網站名稱或標語後重新執行：
//   node scripts/make-og-image.mjs
// 使用 Astro 內建的 sharp 套件：左邊文字、右邊一張作品照片
import sharp from 'sharp';
import { readFile } from 'node:fs/promises';

const site = JSON.parse(await readFile(new URL('../src/data/site.json', import.meta.url), 'utf8'));

const W = 1200;
const H = 630;
const PHOTO_W = 480;
const photoPath = new URL('../src/content/works/images/slowread-1.jpg', import.meta.url).pathname;

const colors = { ink: '#1c1c1a', bg: '#f4f1ea', accent: '#b04a30', muted: '#a8a297' };

// 把 & < > 換成 XML 能接受的寫法，避免標語裡的符號弄壞 SVG
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

const font = "'PingFang TC', 'Heiti TC', 'Noto Sans TC', sans-serif";
const text = `
<svg width="${W}" height="${H}" xmlns="http://www.w3.org/2000/svg">
  <rect x="80" y="150" width="56" height="6" fill="${colors.accent}"/>
  <text x="80" y="128" font-family="${font}" font-size="26" letter-spacing="6" fill="${colors.muted}">${esc(site.nameEn.toUpperCase())}</text>
  <text x="76" y="300" font-family="${font}" font-size="112" font-weight="700" letter-spacing="12" fill="${colors.bg}">${esc(site.name)}</text>
  <text x="80" y="390" font-family="${font}" font-size="36" fill="${colors.bg}">${esc(site.tagline)}</text>
  <text x="80" y="540" font-family="${font}" font-size="24" letter-spacing="2" fill="${colors.muted}">品牌識別 ・ 包裝設計 ・ 空間設計</text>
</svg>`;

const photo = await sharp(photoPath).resize(PHOTO_W, H, { fit: 'cover' }).toBuffer();

await sharp({ create: { width: W, height: H, channels: 3, background: colors.ink } })
  .composite([
    { input: photo, left: W - PHOTO_W, top: 0 },
    { input: Buffer.from(text), left: 0, top: 0 },
  ])
  .jpeg({ quality: 80, mozjpeg: true })
  .toFile(new URL('../public/og-default.jpg', import.meta.url).pathname);

console.log('已產生 public/og-default.jpg');
