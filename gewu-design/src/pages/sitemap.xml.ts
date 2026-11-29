// 網站地圖 sitemap.xml：列出所有公開頁面，讓搜尋引擎更快找到新內容
// 建置時自動產生；新增作品或消息後不需要手動更新
// 網址：https://easonpan14.github.io/SIdeProject/gewu-design/sitemap.xml
import type { APIRoute } from 'astro';
import { getWorks, getNews } from '../lib/content';
import { absUrl } from '../lib/seo';

const day = (date: Date) => date.toISOString().slice(0, 10);

export const GET: APIRoute = async () => {
  const works = await getWorks();
  const news = await getNews();

  const pages: { path: string; lastmod?: string }[] = [
    { path: '' },
    { path: 'about/' },
    { path: 'services/' },
    { path: 'works/', lastmod: works[0] && day(works[0].data.date) },
    { path: 'news/', lastmod: news[0] && day(news[0].data.date) },
    { path: 'contact/' },
    ...works.map((w) => ({ path: `works/${w.id}/`, lastmod: day(w.data.date) })),
    ...news.map((n) => ({ path: `news/${n.id}/`, lastmod: day(n.data.date) })),
  ];

  const body = `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
${pages
  .map((p) => `  <url><loc>${absUrl(p.path)}</loc>${p.lastmod ? `<lastmod>${p.lastmod}</lastmod>` : ''}</url>`)
  .join('\n')}
</urlset>
`;

  return new Response(body, { headers: { 'Content-Type': 'application/xml; charset=utf-8' } });
};
