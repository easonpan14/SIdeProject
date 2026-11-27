// 山嵐咖啡 — 互動腳本

// ---------- Footer 年份自動更新 ----------
document.getElementById('year').textContent = new Date().getFullYear();

// ---------- 手機版漢堡選單 ----------
const navToggle = document.querySelector('.nav-toggle');
const siteNav = document.getElementById('site-nav');

function setMenu(open) {
  siteNav.classList.toggle('is-open', open);           // CSS 靠 is-open 決定顯示
  navToggle.setAttribute('aria-expanded', open);        // 給讀螢幕軟體，也控制 X 動畫
  navToggle.setAttribute('aria-label', open ? '關閉選單' : '開啟選單');
}

// 點漢堡：開 / 關切換
navToggle.addEventListener('click', () => {
  const isOpen = navToggle.getAttribute('aria-expanded') === 'true';
  setMenu(!isOpen);
});

// 點選單裡的連結後自動收起（不然跳到區塊後選單還蓋著畫面）
siteNav.addEventListener('click', (event) => {
  if (event.target.closest('a')) setMenu(false);
});

// 按 Esc 也能關閉（鍵盤使用者友善）
document.addEventListener('keydown', (event) => {
  if (event.key === 'Escape') setMenu(false);
});

// ---------- 捲動高亮：目前看到哪個區塊，導覽就亮哪個 ----------
// IntersectionObserver：瀏覽器幫我們盯著元素「有沒有進入畫面」，
// 比監聽 scroll 事件每捲一下就計算一次省效能。
const navLinks = siteNav.querySelectorAll('a[href^="#"]');
const sections = [...navLinks]
  .map((link) => document.querySelector(link.getAttribute('href')))
  .filter(Boolean);

const spyObserver = new IntersectionObserver((entries) => {
  entries.forEach((entry) => {
    if (!entry.isIntersecting) return;
    navLinks.forEach((link) => {
      const isCurrent = link.getAttribute('href') === `#${entry.target.id}`;
      link.classList.toggle('is-active', isCurrent);
      // aria-current 讓讀螢幕軟體也知道「目前在這裡」
      if (isCurrent) link.setAttribute('aria-current', 'true');
      else link.removeAttribute('aria-current');
    });
  });
}, {
  // 把偵測範圍縮成畫面正中間一條線：區塊跨過畫面中線才算「目前區塊」
  rootMargin: '-50% 0px -50% 0px',
});

sections.forEach((section) => spyObserver.observe(section));

// ---------- 進場淡入動畫 ----------
// 由 JS 加上 reveal，所以 JS 沒載入時內容不會被藏起來
const revealTargets = document.querySelectorAll(
  '.section-title, .card, .news-list, .about-grid > *, .gallery-item, .info-grid > *, .contact-form'
);

const revealObserver = new IntersectionObserver((entries, observer) => {
  entries.forEach((entry) => {
    if (!entry.isIntersecting) return;
    entry.target.classList.add('is-visible');
    observer.unobserve(entry.target); // 出現過一次就不用再盯
  });
}, { threshold: 0.15 }); // 元素露出 15% 時觸發

revealTargets.forEach((el) => {
  el.classList.add('reveal');
  revealObserver.observe(el);
});

// ---------- 相簿燈箱 ----------
const lightbox = document.querySelector('.lightbox');
const lightboxMedia = lightbox.querySelector('.lightbox-media');
const lightboxCaption = lightbox.querySelector('.lightbox-caption');

document.querySelectorAll('.gallery-item').forEach((item) => {
  item.addEventListener('click', () => {
    // 複製按鈕裡的圖片放進燈箱。之後換成 <img> 也一樣能用
    lightboxMedia.replaceChildren(item.firstElementChild.cloneNode(true));
    lightboxCaption.textContent = item.dataset.caption;
    lightbox.showModal(); // showModal：開啟並鎖住背景，Esc 自動關閉
  });
});

lightbox.querySelector('.lightbox-close').addEventListener('click', () => lightbox.close());

// 點黑幕（dialog 本身，而不是裡面的內容）也關閉
lightbox.addEventListener('click', (event) => {
  if (event.target === lightbox) lightbox.close();
});

// ---------- 預約表單：驗證 + 送出 ----------
const form = document.getElementById('booking-form');
const statusEl = form.querySelector('.form-status');
const submitBtn = form.querySelector('button[type="submit"]');
const dateInput = form.elements.date;

// 還沒換成真正的 Formspree ID 時，進入「展示模式」：不真的送出，只模擬成功
const isDemoMode = form.action.includes('YOUR_FORM_ID');

// 今天的日期字串（用本地時間，避免 toISOString 的時區差造成日期少一天）
function todayString() {
  const d = new Date();
  const pad = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

// 日期欄不能選今天以前
dateInput.min = todayString();

// 每個欄位的檢查規則：回傳錯誤訊息，沒錯回傳空字串
const rules = {
  name(value) {
    if (!value) return '請填寫姓名';
    return '';
  },
  phone(value) {
    if (!value) return '請填寫手機號碼';
    if (!/^09\d{8}$/.test(value)) return '手機格式為 09 開頭共 10 碼，例如 0912345678';
    return '';
  },
  email(value) {
    if (!value) return '請填寫 Email';
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value)) return 'Email 格式不正確';
    return '';
  },
  date(value) {
    if (!value) return '請選擇預約日期';
    if (value < todayString()) return '不能預約今天以前的日期';
    // 加上 T00:00 讓瀏覽器用本地時區解析，getDay() 才不會差一天
    const day = new Date(`${value}T00:00`).getDay(); // 0=週日, 1=週一, 2=週二
    if (day === 1 || day === 2) return '週一、週二公休，請選擇其他日期';
    return '';
  },
  time(value) {
    return value ? '' : '請選擇時段';
  },
  guests(value) {
    return value ? '' : '請選擇人數';
  },
};

// 檢查單一欄位，並更新畫面上的錯誤訊息
function validateField(field) {
  const rule = rules[field.name];
  if (!rule) return true;

  const message = rule(field.value.trim());
  const errorEl = document.getElementById(`${field.id}-error`);

  errorEl.textContent = message;
  if (message) field.setAttribute('aria-invalid', 'true');
  else field.removeAttribute('aria-invalid');

  return !message;
}

// 第一次按送出之後，使用者邊改邊即時檢查（一開始就跳紅字會很煩）
let hasTriedSubmit = false;

form.addEventListener('input', (event) => {
  if (hasTriedSubmit) validateField(event.target);
});

// 離開欄位時，如果有填東西就檢查一次
form.addEventListener('focusout', (event) => {
  if (event.target.value) validateField(event.target);
});

function setStatus(message, type) {
  statusEl.textContent = message;
  statusEl.className = `form-status ${type ? `is-${type}` : ''}`;
}

form.addEventListener('submit', async (event) => {
  event.preventDefault(); // 不讓瀏覽器整頁跳轉，改用 fetch 在背景送出
  hasTriedSubmit = true;

  const fields = Object.keys(rules).map((name) => form.elements[name]);
  const results = fields.map(validateField);
  const firstInvalid = fields[results.indexOf(false)];

  if (firstInvalid) {
    setStatus('有欄位需要修正，請檢查紅字提示。', 'error');
    firstInvalid.focus(); // 直接把游標帶到第一個錯的欄位
    return;
  }

  submitBtn.disabled = true; // 防止連點送出兩次
  submitBtn.textContent = '送出中…';
  setStatus('', '');

  try {
    if (isDemoMode) {
      // 展示模式：等 0.8 秒假裝在送出
      await new Promise((resolve) => setTimeout(resolve, 800));
    } else {
      const response = await fetch(form.action, {
        method: 'POST',
        body: new FormData(form),
        headers: { Accept: 'application/json' }, // 要求 Formspree 回 JSON，而不是跳轉到它的感謝頁
      });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
    }

    form.reset();
    hasTriedSubmit = false;
    setStatus(
      isDemoMode
        ? '（展示模式）預約已送出！實際上線後會寄到店家信箱。'
        : '預約已送出！我們會在一個工作天內以 Email 回覆確認。',
      'success'
    );
  } catch (error) {
    console.error('[booking-form]', error);
    setStatus('送出失敗，請稍後再試，或直接來電 04-0000-0000。', 'error');
  } finally {
    submitBtn.disabled = false;
    submitBtn.textContent = '送出預約';
  }
});

// ---------- 地圖：點按鈕才載入 Google 地圖 ----------
const mapFrame = document.querySelector('.map-frame');

mapFrame.querySelector('.map-load').addEventListener('click', () => {
  const iframe = document.createElement('iframe');
  iframe.src = mapFrame.dataset.mapSrc;
  iframe.title = '山嵐咖啡所在區域地圖：台中市西區';
  iframe.referrerPolicy = 'no-referrer-when-downgrade';
  mapFrame.replaceChildren(iframe); // 用地圖取代按鈕
  iframe.focus();                   // 焦點移到地圖，鍵盤使用者不會迷路
});
