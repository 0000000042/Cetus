# -*- coding: utf-8 -*-
"""
hud_annotate.py: run a real YOLO detection on each of your empty-scene photos and draw an "AI recognition HUD".

Design choices:
  1. Every box and confidence comes from an actual YOLO11 (COCO, 80 classes) inference. Nothing is faked.
  2. "person: 0.00" is the highest person-class confidence the model actually output for the frame
     (raw inference at a very low threshold), formatted to two decimals. It is a real reading, not a typed-in label.
  3. Style follows a red-orange monitoring UI: thin box + corner marks + centre crosshair + title bar
     (Chinese caption + class: confidence).
  4. Each image also gets a JSON log of the same name, so the archive can be checked later.

Usage (Windows PowerShell; needs Python 3.9+):
  pip install ultralytics
  python hud_annotate.py "D:/拍摄/空镜头原片" --out "D:/拍摄/标注输出" --model yolo11x.pt --title "被替代的我"

Options:
  --labels  label_map.json   map COCO class names to Chinese captions, e.g. {"chair": "空的座位"}
  --conf    0.25             minimum confidence for drawn boxes
  --model   yolo11n.pt       weights; yolo11x.pt is more accurate but slower (downloaded automatically on first run)
  --title   "text"           optional vertical title-card text on the right side, in a Ming/Song serif face
  --font    path             Chinese font; tries Windows SimSun / MS Mincho by default
  --color   "#E8462E"        HUD colour
  --scene   GATE             scene name in the top-left HUD
  --show-person              also draw person boxes (off by default, i.e. empty-scene mode)
License note: Ultralytics YOLO11 is AGPL-3.0; commercial use requires an Enterprise licence from Ultralytics.
"""
import argparse, json, os, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

FONT_CANDIDATES = [
    "C:/Windows/Fonts/simsun.ttc", "C:/Windows/Fonts/msmincho.ttc", "C:/Windows/Fonts/simhei.ttf",
    "C:/Windows/Fonts/msyh.ttc", "/usr/share/fonts/opentype/noto/NotoSerifCJK-Bold.ttc",
    "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc", "/System/Library/Fonts/PingFang.ttc",
]
MONO_CANDIDATES = [
    "C:/Windows/Fonts/consola.ttf", "C:/Windows/Fonts/cour.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf", "/System/Library/Fonts/Menlo.ttc",
]

def pick_font(cands, size, override=None):
    for p in ([override] if override else []) + cands:
        if p and os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except OSError:
                continue
    return ImageFont.load_default()

def hex2rgb(h):
    h = h.lstrip("#"); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

def text_w(draw, s, font):
    l, t, r, b = draw.textbbox((0, 0), s, font=font); return r - l, b - t

def draw_box(d, xyxy, color, w, label_cn, label_en, f_cn, f_mono, W, H):
    x1, y1, x2, y2 = [int(v) for v in xyxy]
    d.rectangle([x1, y1, x2, y2], outline=color + (150,), width=max(1, w // 2))
    L = max(12, int(min(x2 - x1, y2 - y1) * 0.12))            # corner marks
    for (cx, cy, dx, dy) in [(x1, y1, 1, 1), (x2, y1, -1, 1), (x1, y2, 1, -1), (x2, y2, -1, -1)]:
        d.line([cx, cy, cx + dx * L, cy], fill=color + (255,), width=w)
        d.line([cx, cy, cx, cy + dy * L], fill=color + (255,), width=w)
    mx, my = (x1 + x2) // 2, (y1 + y2) // 2; c = max(8, L // 2)  # centre crosshair
    d.line([mx - c, my, mx + c, my], fill=color + (220,), width=max(1, w // 2))
    d.line([mx, my - c, mx, my + c], fill=color + (220,), width=max(1, w // 2))
    pad = max(6, w * 3)                                          # title bar
    cw, ch = text_w(d, label_cn, f_cn) if label_cn else (0, 0)
    ew, eh = text_w(d, label_en, f_mono)
    bar_h = max(ch, eh) + pad * 2
    bar_w = (cw + pad * 3 if label_cn else pad) + ew + pad
    bx, by = x1, y1 - bar_h - w
    if by < 0: by = y1 + w
    bx = min(bx, W - bar_w)
    d.rectangle([bx, by, bx + bar_w, by + bar_h], fill=color + (235,))
    x = bx + pad
    if label_cn:
        d.text((x, by + (bar_h - ch) // 2 - 2), label_cn, font=f_cn, fill=(255, 255, 255, 255)); x += cw + pad * 2
    d.text((x, by + (bar_h - eh) // 2 - 2), label_en, font=f_mono, fill=(255, 235, 225, 255))

def vertical_title(d, text, font, W, H, color):
    x = int(W * 0.78); y = int(H * 0.17); step = font.size + 4
    d.line([x - int(font.size * 0.5), y, x - int(font.size * 0.5), y + step * len(text)], fill=color + (255,), width=3)
    for ch in text:
        d.text((x, y), ch, font=font, fill=(245, 245, 240, 255)); y += step

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src"); ap.add_argument("--out", default="hud_out")
    ap.add_argument("--model", default="yolo11n.pt"); ap.add_argument("--conf", type=float, default=0.25)
    ap.add_argument("--labels", default=None); ap.add_argument("--title", default=None)
    ap.add_argument("--font", default=None); ap.add_argument("--color", default="#E8462E")
    ap.add_argument("--scene", default="GATE")
    ap.add_argument("--show-person", action="store_true", help="also draw person boxes (off by default: empty-scene mode)")
    a = ap.parse_args()
    from ultralytics import YOLO
    model = YOLO(a.model)
    names = model.names
    person_id = [k for k, v in names.items() if v == "person"][0]
    cmap = json.load(open(a.labels, encoding="utf-8")) if a.labels else {}
    color = hex2rgb(a.color)
    src = Path(a.src); out = Path(a.out); out.mkdir(parents=True, exist_ok=True)
    files = [src] if src.is_file() else sorted(p for p in src.iterdir() if p.suffix.lower() in (".jpg", ".jpeg", ".png", ".webp", ".tif", ".tiff"))
    for p in files:
        im = Image.open(p).convert("RGB"); W, H = im.size
        # 1) raw inference at a very low threshold: highest real confidence for the person class
        raw = model.predict(str(p), conf=0.001, verbose=False)[0]
        cls = raw.boxes.cls.tolist(); cf = raw.boxes.conf.tolist(); xy = raw.boxes.xyxy.tolist()
        person_max = max([c for k, c in zip(cls, cf) if int(k) == person_id], default=0.0)
        dets = [(names[int(k)], c, b) for k, c, b in zip(cls, cf, xy) if c >= a.conf]
        # 2) drawing
        s = max(W, H) / 1600
        w = max(2, int(3 * s))
        f_cn = pick_font(FONT_CANDIDATES, max(14, int(26 * s)), a.font)
        f_mono = pick_font(MONO_CANDIDATES, max(12, int(20 * s)))
        f_title = pick_font(FONT_CANDIDATES, max(24, int(64 * s)), a.font)
        ov = Image.new("RGBA", im.size, (0, 0, 0, 0)); d = ImageDraw.Draw(ov)
        for name, c, b in dets:
            if name == "person" and not a.show_person: continue
            lab = f"person: {c:.2f}" if name == "person" else f"{name}: {c:.2f} | person: {person_max:.2f}"
            draw_box(d, b, color, w, cmap.get(name, ""), lab, f_cn, f_mono, W, H)
        hud = f"YOLO11 // {a.scene}  |  OBJ: {len([x for x in dets if x[0] != 'person'])}  "
        hw, hh = text_w(d, hud, f_mono); pw, _ = text_w(d, f"person: {person_max:.2f}", f_mono)
        pad = int(10 * s) + 4
        d.rectangle([pad, pad, pad + hw + pw + pad * 4, pad + hh + pad * 2], fill=(10, 14, 22, 200), outline=(200, 210, 225, 160), width=max(1, w // 2))
        d.text((pad * 2, pad * 2 - 2), hud, font=f_mono, fill=(220, 228, 240, 255))
        rx = pad * 2 + hw + pad
        d.rectangle([rx - pad // 2, pad + 3, rx + pw + pad // 2, pad + hh + pad * 2 - 3], fill=color + (240,))
        d.text((rx, pad * 2 - 2), f"person: {person_max:.2f}", font=f_mono, fill=(255, 255, 255, 255))
        if a.title: vertical_title(d, a.title, f_title, W, H, color)
        res = Image.alpha_composite(im.convert("RGBA"), ov).convert("RGB")
        res.save(out / (p.stem + "_HUD.jpg"), quality=95)
        log = {"file": p.name, "model": a.model, "conf_threshold": a.conf, "person_max_conf": round(person_max, 4),
               "detections": [{"class": n, "conf": round(c, 4), "xyxy": [round(v, 1) for v in b]} for n, c, b in dets]}
        json.dump(log, open(out / (p.stem + "_HUD.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        print(f"{p.name}: {len(dets)} boxes, person_max={person_max:.3f}")

if __name__ == "__main__":
    main()
