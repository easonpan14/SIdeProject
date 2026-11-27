#!/bin/zsh
# 圖片壓縮腳本：把原始照片縮小、壓縮成適合網頁的 JPEG
# 用法：
#   1. 把原始照片放進 assets/img/originals/，檔名照下面清單命名（副檔名 jpg / jpeg / png / heic 都可以）
#   2. 在專案資料夾執行：zsh scripts/optimize-images.sh
# 使用 macOS 內建的 sips，不需要安裝任何東西。

set -e
cd "$(dirname "$0")/.."

SRC=assets/img/originals
OUT=assets/img
QUALITY=50   # JPEG 品質 0–100（sips 的數字偏保守，50 已經很清楚）
HERO_QUALITY=low  # hero 上面壓了深色遮罩，畫質要求較低，用 low 再省一半

# 檔名 : 最長邊像素
typeset -A SIZES=(
  hero      2000
  about     1200
  gallery-1 1200
  gallery-2 1200
  gallery-3 1200
  gallery-4 1200
)

for name size in ${(kv)SIZES}; do
  # (N)：找不到檔案時回傳空陣列，而不是報錯
  matches=( "$SRC/$name".(jpg|jpeg|JPG|JPEG|png|PNG|heic|HEIC)(N) )
  src=${matches[1]}
  if [[ -z "$src" ]]; then
    echo "⚠️  找不到 $SRC/$name.*，略過"
    continue
  fi
  q=$QUALITY
  [[ $name == hero ]] && q=$HERO_QUALITY
  sips -s format jpeg -s formatOptions $q -Z $size "$src" --out "$OUT/$name.jpg" >/dev/null
  echo "✅ $name.jpg  $(du -h "$OUT/$name.jpg" | cut -f1)"
done

# 社群分享縮圖：從 hero 裁成 1200×630（Facebook / LINE 建議尺寸）
if [[ -f "$OUT/hero.jpg" ]]; then
  sips -s format jpeg -s formatOptions $QUALITY --resampleWidth 1200 "$OUT/hero.jpg" --out "$OUT/og.jpg" >/dev/null
  sips -s formatOptions $QUALITY --cropToHeightWidth 630 1200 "$OUT/og.jpg" >/dev/null  # 裁切也會重新存檔，要再指定品質
  echo "✅ og.jpg  $(du -h "$OUT/og.jpg" | cut -f1)"

  # 響應式圖片：hero 另外做小尺寸版本，手機只下載小張（搭配 HTML 的 srcset）
  for w in 800 1200; do
    sips -s format jpeg -s formatOptions $HERO_QUALITY --resampleWidth $w "$OUT/hero.jpg" --out "$OUT/hero-$w.jpg" >/dev/null
    echo "✅ hero-$w.jpg  $(du -h "$OUT/hero-$w.jpg" | cut -f1)"
  done
fi
