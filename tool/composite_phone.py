"""يحط سكرين شوت حقيقي على شاشة الموبايل جوه صورة بوز.

الاستخدام:
  python3 tool/composite_phone.py --pose pose.png --screen shot.png \
      --quad 303,347 441,345 413,645 272,648 --out out.png

--quad: الأركان الأربعة لشاشة الموبايل في صورة البوز، بالترتيب
        شمال-فوق، يمين-فوق، يمين-تحت، شمال-تحت (بكسل في الصورة الأصلية).
الصورة الناتجة بتحافظ على شفافية البوز.
"""
import argparse
from PIL import Image


def find_coeffs(dst, src):
    """معاملات التحويل المنظوري من src (مستطيل) لـ dst (رباعي)."""
    import numpy as np  # noqa: F401  (مش مستخدم، الاحتياج هنا رياضي فقط)
    raise SystemExit('numpy not used')


def coeffs(src_pts, dst_pts):
    # حل معادلات 8x8 بدون numpy
    a = []
    b = []
    for (sx, sy), (dx, dy) in zip(src_pts, dst_pts):
        a.append([dx, dy, 1, 0, 0, 0, -sx * dx, -sx * dy]); b.append(sx)
        a.append([0, 0, 0, dx, dy, 1, -sy * dx, -sy * dy]); b.append(sy)
    n = 8
    for i in range(n):
        p = max(range(i, n), key=lambda r: abs(a[r][i]))
        a[i], a[p] = a[p], a[i]; b[i], b[p] = b[p], b[i]
        piv = a[i][i]
        if abs(piv) < 1e-12:
            raise SystemExit('quad منحل — الأركان مش رباعي صالح')
        for r in range(n):
            if r == i:
                continue
            f = a[r][i] / piv
            if f:
                for c in range(i, n):
                    a[r][c] -= f * a[i][c]
                b[r] -= f * b[i]
    return [b[i] / a[i][i] for i in range(n)]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--pose', required=True)
    ap.add_argument('--screen', required=True)
    ap.add_argument('--quad', nargs=4, required=True,
                    help='x,y x,y x,y x,y  (TL TR BR BL)')
    ap.add_argument('--out', required=True)
    ap.add_argument('--feather', type=int, default=0)
    a = ap.parse_args()

    pose = Image.open(a.pose).convert('RGBA')
    shot = Image.open(a.screen).convert('RGB')
    W, H = pose.size

    quad = [tuple(int(v) for v in q.split(',')) for q in a.quad]
    xs = [p[0] for p in quad]; ys = [p[1] for p in quad]
    x0, y0, x1, y1 = min(xs), min(ys), max(xs), max(ys)
    bw, bh = x1 - x0, y1 - y0
    if bw < 8 or bh < 8:
        raise SystemExit('الأركان قريبة أوي من بعض')

    # الشاشة بتتحول لمستطيل بحجم الرباعي، وبعدين تتحط في مكانها
    shot = shot.resize((bw, bh), Image.LANCZOS)
    src = [(0, 0), (bw, 0), (bw, bh), (0, bh)]
    local = [(p[0] - x0, p[1] - y0) for p in quad]
    c = coeffs(src, local)          # من المستطيل للرباعي
    warped = shot.transform((bw, bh), Image.PERSPECTIVE, c, Image.BICUBIC)

    layer = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    layer.paste(warped, (x0, y0))

    out = pose.copy()
    out.alpha_composite(layer)
    out.save(a.out)
    print('saved', a.out, out.size)


if __name__ == '__main__':
    main()
