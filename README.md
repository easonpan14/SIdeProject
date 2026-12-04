# Side Projects 作品集

網頁開發練習作品。每個作品都有獨立的資料夾、說明文件與線上預覽。

**作品集目錄**：https://easonpan14.github.io/SIdeProject/

| # | 作品 | 說明 | 線上預覽 |
|---|---|---|---|
| 1 | [山嵐咖啡｜一頁式品牌形象網站](shanlan-coffee/) | 虛構咖啡館的一頁式形象網站。響應式設計、線上預約表單、Lighthouse 99 / 100 / 100 / 100 | [開啟網站](https://easonpan14.github.io/SIdeProject/shanlan-coffee/) |
| 2 | [格物設計｜多頁式工作室網站](gewu-design/) | 虛構設計工作室。Astro 多頁式網站，作品集與消息由 Markdown 產生；Sveltia CMS 後台＋ Cloudflare Worker，客戶用 GitHub 帳號登入編輯。Lighthouse 100 / 100 / 100 / 100 | [開啟網站](https://easonpan14.github.io/SIdeProject/gewu-design/) |

## 部署

推送到 `main` 後，[GitHub Actions](.github/workflows/deploy.yml) 會自動建置並部署到 GitHub Pages：

1. 建置 `gewu-design`（Astro）
2. 和 `shanlan-coffee`（純 HTML）、根目錄的 `index.html`（作品集目錄頁）組合
3. 部署到 https://easonpan14.github.io/SIdeProject/
