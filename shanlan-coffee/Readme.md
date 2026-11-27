# 山嵐咖啡 Shanlan Coffee｜一頁式品牌形象網站

為虛構的台中老宅咖啡館製作的一頁式形象網站，涵蓋品牌介紹、菜單、空間照片、營業資訊與線上預約。
作品重點在小型店家最常需要的功能，以及上線品質：響應式設計、無障礙、SEO 與載入速度。

> 「山嵐咖啡」為虛構品牌，地址、電話、評價皆為示意內容。照片來自 Unsplash，拍攝的是其他真實店家，僅作示意。

**線上預覽**：https://easonpan14.github.io/SIdeProject/shanlan-coffee/

---

## 成果

### Lighthouse 分數（Mobile）

| Performance | Accessibility | Best Practices | SEO |
|:---:|:---:|:---:|:---:|
| 99 | 100 | 100 | 100 |

本機測試結果，測試日期 2026-11-26。

### 優化過程

第一次跑分只有 Performance 68、Best Practices 58，經過三輪調整後提升到 99 / 100：

| 次數 | Perf | BP | 發現的問題 | 解法 |
|---|---|---|---|---|
| 1 | 68 | 58 | 中文網頁字型兩套共五種粗細，檔案很大；Google 地圖帶入第三方 cookie 與主控台錯誤 | 內文改用系統字型，只保留標題字型一種粗細；地圖改成點擊才載入（facade） |
| 2 | 76 | 100 | 手機也下載 2000px 的首屏大圖；字型 CSS 擋住首次繪製 | 首屏圖用 `srcset` 提供 800 / 1200 / 2000 三種寬度；字型改為非阻塞載入 |
| 3 | 99 | 100 | — | — |

---

## 功能

- **響應式設計**：mobile-first，768px / 1024px 兩個斷點；手機版使用漢堡選單
- **捲動互動**：導覽列依目前區塊自動高亮，區塊進入畫面時淡入
- **相簿燈箱**：使用原生 `<dialog>`，支援 Esc 關閉、點背景關閉與鍵盤操作
- **線上預約表單**：
  - 中文即時驗證：手機格式、Email、不可選過去日期、公休日（週一、二）
  - 送出中鎖定按鈕，防止重複送出；以 Formspree 寄送通知信
  - 蜜罐欄位阻擋垃圾訊息
- **地圖**：點擊後才載入 Google 地圖，不拖慢首屏

## 技術重點

| 面向 | 做法 |
|---|---|
| 技術 | 純 HTML / CSS / JavaScript，無框架、無建置流程 |
| 樣式 | CSS 變數集中管理色彩與字型，換主色只需改一行 |
| 無障礙 | 語意化標籤、`aria-*` 屬性、跳到主要內容連結、鍵盤焦點外框、文字對比度全數 ≥ 4.5:1、支援「減少動態效果」 |
| SEO | meta description、Open Graph 社群分享資訊、`CafeOrCoffeeShop` 結構化資料（JSON-LD） |
| 效能 | `IntersectionObserver` 取代捲動事件監聽；圖片壓縮、`srcset`、`loading="lazy"`；圖片標示寬高避免版面跳動；JS 使用 `defer` |
| 漸進增強 | 淡入動畫由 JS 加上，JS 未載入時內容照常顯示；字型載入失敗時自動使用系統字型 |

## 檔案結構

```
├── index.html
├── css/style.css
├── js/main.js
├── assets/
│   ├── favicon.svg
│   └── img/                  壓縮後的照片
├── scripts/
│   └── optimize-images.sh    照片壓縮腳本（macOS 內建 sips）
└── 照片來源.md               照片作者與授權紀錄
```

## 本機執行

```bash
python3 -m http.server 8000
```

開啟 `http://localhost:8000`。

## 更換照片

把原始照片依檔名（`hero`、`about`、`gallery-1` ~ `gallery-4`）放進 `assets/img/originals/`，再執行：

```bash
zsh scripts/optimize-images.sh
```
