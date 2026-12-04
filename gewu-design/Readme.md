# 格物設計 Gewu Design｜多頁式工作室網站

為虛構的台北品牌與空間設計工作室製作的多頁式網站，包含作品集、最新消息、服務介紹與專案詢問表單。
這個作品的重點是**交付後客戶可以自己維護**：作品、消息、聯絡資訊與服務項目都能在網頁後台修改。客戶不需要碰程式碼，按下「發布」後網站約 1 分鐘自動更新。

> 「格物設計」為虛構品牌，人物、地址、案例皆為示意內容。照片來自 Unsplash，僅作示意，來源見 [照片來源.md](照片來源.md)。

**線上預覽**：https://easonpan14.github.io/SIdeProject/gewu-design/
**內容後台**：https://easonpan14.github.io/SIdeProject/gewu-design/admin/（需要 repo 的編輯權限才能登入）

---

## 成果

### Lighthouse 分數（Mobile）

| 頁面 | Performance | Accessibility | Best Practices | SEO |
|---|:---:|:---:|:---:|:---:|
| 首頁 | 100 | 100 | 100 | 100 |
| 作品內頁 | 99 | 100 | 100 | 100 |

線上網站實測（Chrome 無痕視窗），測試日期 2026-12-04。首頁 FCP / LCP 1.1 秒；作品內頁 FCP 0.9 秒、LCP 1.0 秒。

第一次跑分就達到 99 以上，不需要額外優化。主要原因：

- 只用系統字型，不下載網頁字型
- Astro 輸出純靜態 HTML，只有選單、篩選與表單驗證用到少量 JavaScript
- 圖片建置時自動轉 WebP 並提供多種尺寸，首屏圖片優先載入

### 客戶怎麼更新網站

```
客戶在後台修改內容 → 按「發布」
  → 後台把修改 commit 到 GitHub
  → GitHub Actions 自動建置 Astro 網站
  → 部署到 GitHub Pages（約 1 分鐘）
```

客戶用自己的 GitHub 帳號登入，不需要管理密碼或 token。每一次修改都留在 Git 紀錄裡，改錯了可以回復到任何一個版本。

---

## 功能

- **8 種頁面**：首頁、關於、服務、作品列表、作品內頁、消息列表、消息內頁、聯絡，加上 404 頁
- **作品集**：
  - 依分類篩選（品牌識別／包裝設計／空間設計），沒有 JavaScript 時顯示全部作品
  - 內頁有專案資訊、封面、內文、相簿，以及上一件／下一件導覽
  - 勾選「精選」的作品自動出現在首頁
- **最新消息**：依日期排序，首頁自動顯示最新 3 則；草稿不會公開
- **專案詢問表單**：即時驗證、可複選服務項目、防垃圾訊息欄位（honeypot），透過 Formspree 寄信
- **內容後台**（Sveltia CMS）：
  - 編輯作品與消息，上傳照片
  - 編輯聯絡資訊、服務項目、團隊成員與合作流程
  - 欄位有格式檢查，例如網址代稱只能用小寫英文，避免客戶誤填導致網站壞掉

---

## 技術重點

| 項目 | 做法 |
|---|---|
| 框架 | [Astro](https://astro.build)，建置成純靜態 HTML，瀏覽器幾乎不需要執行 JavaScript |
| 內容管理 | 作品與消息是 Markdown 檔（Content Collections），網站資料是 JSON 檔；欄位規則用 zod 定義，格式錯誤時建置失敗，壞掉的頁面不會上線 |
| 圖片 | Astro `<Image>` 在建置時自動轉 WebP，並產生 480 / 800 / 1200 三種寬度（`srcset`），手機不會下載大圖 |
| 後台 | [Sveltia CMS](https://github.com/sveltia/sveltia-cms)：Git-based CMS，不需要資料庫或伺服器，內容直接存在 repo |
| 登入 | [sveltia-cms-auth](https://github.com/sveltia/sveltia-cms-auth) 部署在 Cloudflare Workers，透過 GitHub App 讓編輯者用 GitHub 帳號登入；GitHub App 只安裝在這個 repo，只有讀寫內容的權限；密鑰只存在 Cloudflare，不在網站或 repo 裡 |
| 部署 | GitHub Actions 建置後部署到 GitHub Pages，同時組合 repo 裡的其他作品 |
| SEO | 每頁獨立的 title、description、canonical；Open Graph 分享縮圖（作品頁自動用封面裁成 1200 × 630）；`sitemap.xml` 自動產生；結構化資料（JSON-LD）：首頁 `ProfessionalService`、作品 `CreativeWork`、消息 `NewsArticle`，內頁加上麵包屑 `BreadcrumbList` |
| 無障礙 | 語意化 HTML、跳到主要內容連結、導覽列 `aria-current`、篩選按鈕 `aria-pressed`、表單錯誤訊息與欄位關聯、所有照片都有說明文字 |

---

## 檔案結構

```
gewu-design/
├── public/
│   ├── admin/
│   │   ├── index.html        # 後台頁面（載入 Sveltia CMS）
│   │   └── config.yml        # 後台設定：可編輯的內容與欄位
│   ├── favicon.svg
│   └── og-default.jpg        # 預設分享縮圖
├── scripts/
│   └── make-og-image.mjs     # 產生 og-default.jpg
├── src/
│   ├── components/           # 頁首、頁尾、作品卡片等共用元件
│   ├── content/
│   │   ├── works/            # 作品（Markdown）與照片 images/
│   │   └── news/             # 最新消息（Markdown）
│   ├── content.config.ts     # 作品與消息的欄位規則
│   ├── data/                 # site.json、services.json、about.json
│   ├── layouts/BaseLayout.astro
│   ├── lib/                  # 網址、內容排序、SEO 小工具
│   ├── pages/                # 每個檔案對應一個網址；sitemap.xml.ts 產生網站地圖
│   └── styles/global.css     # 色彩、字級等設計變數
└── astro.config.mjs          # 網域與子路徑設定
```

---

## 本機執行

需要 Node.js 22.23 以上（Astro 7 的要求）。

```bash
cd gewu-design
npm install
npm run dev       # 開發模式：http://localhost:4321/SIdeProject/gewu-design/
npm run build     # 建置到 dist/
npm run preview   # 預覽建置結果
```

修改網站名稱或標語後，重新產生分享縮圖：

```bash
node scripts/make-og-image.mjs
```

---

## 交付給客戶時

1. 把 repo 移轉到客戶的 GitHub 帳號，或把客戶加為協作者
2. 把 GitHub App 安裝到客戶的 repo，並更新 Cloudflare Worker 的 `ALLOWED_DOMAINS` 為客戶網域
3. 修改 `astro.config.mjs` 的 `site`、`base`，以及 `public/admin/config.yml` 的 `repo`、`site_url`
4. 建立客戶自己的 Formspree 表單，填到後台的「聯絡表單送出網址」
5. 教客戶登入後台、新增一則消息並發布

---

## 備註

- GitHub Pages 的專案網站無法放自己的 `robots.txt`（只有網域根目錄的才有效），所以後台頁用 `<meta name="robots" content="noindex">` 避免被搜尋引擎收錄。
- 聯絡表單目前是展示模式，會模擬送出但不會真的寄信。
