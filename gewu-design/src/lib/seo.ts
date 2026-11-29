// SEO 小工具：完整網址與結構化資料（JSON-LD）
// 結構化資料是給搜尋引擎看的「名片」，用 schema.org 的格式描述這頁是什麼。
// 檢查工具：https://search.google.com/test/rich-results
import site from '../data/site.json';
import { url } from './url';

// 網站正式網域，例如 https://easonpan14.github.io（來自 astro.config.mjs 的 site）
const origin = import.meta.env.SITE;

/** 站內路徑轉成完整網址：absUrl('works/') → https://.../SIdeProject/gewu-design/works/ */
export function absUrl(path = ''): string {
  return new URL(path.startsWith('/') ? path : url(path), origin).href;
}

/** 工作室本身：首頁使用，其他頁面當作作者／發布者引用 */
export function organization() {
  return {
    '@type': 'ProfessionalService',
    '@id': absUrl('#organization'),
    name: `${site.name} ${site.nameEn}`,
    alternateName: site.nameEn,
    description: site.description,
    url: absUrl(),
    logo: absUrl('favicon.svg'),
    image: absUrl('og-default.jpg'),
    email: site.email,
    address: {
      '@type': 'PostalAddress',
      addressLocality: '台北市',
      addressCountry: 'TW',
    },
    sameAs: Object.values(site.social),
  };
}

/** 麵包屑：告訴搜尋引擎這頁在網站裡的位置，例如 首頁 › 作品 › 山嵐咖啡 */
export function breadcrumb(items: { name: string; path: string }[]) {
  return {
    '@type': 'BreadcrumbList',
    itemListElement: items.map((item, index) => ({
      '@type': 'ListItem',
      position: index + 1,
      name: item.name,
      item: absUrl(item.path),
    })),
  };
}

/** 多筆結構化資料包成一份 */
export function graph(...nodes: object[]) {
  return { '@context': 'https://schema.org', '@graph': nodes };
}
