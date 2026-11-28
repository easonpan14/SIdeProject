// Astro 設定檔
import { defineConfig } from 'astro/config';

export default defineConfig({
  // 正式網址（用來產生 canonical、sitemap 等完整網址）
  site: 'https://easonpan14.github.io',
  // 網站放在子路徑底下：easonpan14.github.io/SIdeProject/gewu-design/
  // 所有內部連結都要加上這段，見 src/lib/url.ts
  base: '/SIdeProject/gewu-design',
  // 網址統一結尾加斜線，例如 /about/，避免同一頁有兩種網址
  trailingSlash: 'always',
});
