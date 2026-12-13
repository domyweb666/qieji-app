#!/usr/bin/env python3
"""把成就貼紙縮成 App 用的大小，放進 ios-native/Qieji/Assets.xcassets/Stickers/<代號>.imageset。

用法（在 repo 根目錄跑）：
    python -I design/stickers/make_sticker_assets.py [邊長像素]

- 貼紙在 design/stickers/<代號>.png（1024px、透明、含白邊，由 make_sticker.py 做出來），不改原檔。
- 代號就是 Core/Achievements.swift 裡每個成就的 id（line1、strike30、folder…），共 16 張。
- 預設縮成 480px（詳情頁貼紙約 160～220pt，豆鍵實測 480px 夠清楚）；加起來超過 3 MB 就依序改 448、416px。
- Stickers 資料夾 provides-namespace，App 裡用 Image("Stickers/line1") 取圖。做法照豆鍵 docs/make_sticker_assets.py。
"""
from __future__ import annotations

import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "design", "stickers")
DST = os.path.join(ROOT, "ios-native", "Qieji", "Assets.xcassets", "Stickers")
LIMIT = 3 * 1024 * 1024
IDS = [
    "line1", "line10", "line100", "line500", "line1000", "long30",
    "strike1", "strike30", "strike300", "clearAll",
    "note3", "note10", "color", "glyph", "pin", "folder",
]


def write_json(path: str, data: dict) -> None:
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(data, ensure_ascii=False, indent=2) + "\n")


def build(size: int) -> int:
    os.makedirs(DST, exist_ok=True)
    write_json(
        os.path.join(DST, "Contents.json"),
        {"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": True}},
    )
    total = 0
    for code in IDS:
        folder = os.path.join(DST, f"{code}.imageset")
        os.makedirs(folder, exist_ok=True)
        image = Image.open(os.path.join(SRC, f"{code}.png")).convert("RGBA")
        image = image.resize((size, size), Image.LANCZOS)
        out = os.path.join(folder, f"{code}.png")
        image.save(out, format="PNG", optimize=True)
        write_json(
            os.path.join(folder, "Contents.json"),
            {"images": [{"filename": f"{code}.png", "idiom": "universal"}], "info": {"author": "xcode", "version": 1}},
        )
        total += os.path.getsize(out)
    return total


def main() -> None:
    first = int(sys.argv[1]) if len(sys.argv) > 1 else 480
    missing = [c for c in IDS if not os.path.exists(os.path.join(SRC, f"{c}.png"))]
    if missing:
        sys.exit(f"[make_sticker_assets] 少了這幾張：{missing}")
    for size in [s for s in (first, 448, 416) if s <= first]:
        total = build(size)
        if total <= LIMIT:
            break
        print(f"[make_sticker_assets] {size}px 共 {total / 1048576:.2f} MB，超過 3 MB，再縮一級")
    print(f"[make_sticker_assets] {len(IDS)} 張、{size}px、共 {total / 1048576:.2f} MB")


if __name__ == "__main__":
    main()
