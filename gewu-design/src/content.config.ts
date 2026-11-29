// 內容集合（Content Collections）設定
// 每個作品、每則消息都是一個 Markdown 檔。這裡定義每種內容「必須有哪些欄位」，
// 欄位缺少或型別錯誤時，建置會直接報錯，不會讓壞掉的頁面上線。
import { defineCollection } from 'astro:content';
import { glob } from 'astro/loaders';
import { z } from 'astro/zod';

// 作品分類：對應服務項目。新增分類時改這裡
export const workCategories = ['品牌識別', '包裝設計', '空間設計'] as const;

const works = defineCollection({
  // 讀取 src/content/works/ 底下所有 .md 檔，檔名就是網址，例如 shanlan-coffee.md → works/shanlan-coffee/
  loader: glob({ pattern: '*.md', base: './src/content/works' }),
  // image()：圖片路徑會被 Astro 檢查是否存在，並在建置時自動壓縮、轉成 WebP
  schema: ({ image }) =>
    z.object({
      title: z.string(),
      urlName: z.string().optional(),      // 後台用來決定檔名（網址），網站本身不讀
      client: z.string(),
      category: z.enum(workCategories),
      date: z.coerce.date(),               // 完成日期，用來排序
      summary: z.string(),                 // 列表頁顯示的一句話介紹
      cover: image(),
      coverAlt: z.string(),
      gallery: z
        .array(z.object({ image: image(), alt: z.string() }))
        .default([]),
      featured: z.boolean().default(false), // 是否放在首頁精選
      draft: z.boolean().default(false),    // 草稿不會出現在網站上
    }),
});

const news = defineCollection({
  loader: glob({ pattern: '*.md', base: './src/content/news' }),
  schema: z.object({
    title: z.string(),
    urlName: z.string().optional(),        // 後台用來決定檔名（網址），網站本身不讀
    date: z.coerce.date(),
    summary: z.string(),
    tag: z.enum(['工作室', '得獎', '活動', '徵才']),
    draft: z.boolean().default(false),
  }),
});

export const collections = { works, news };
