// 產生站內連結：自動加上 base 路徑（/SIdeProject/gewu-design）
// 用法：url('about/') → /SIdeProject/gewu-design/about/
// 為什麼需要：網站放在子路徑，直接寫 href="/about/" 會連到 easonpan14.github.io/about/，變成 404
export function url(path = ''): string {
  const base = import.meta.env.BASE_URL.replace(/\/$/, '');
  const clean = path.replace(/^\//, '');
  return `${base}/${clean}`;
}
