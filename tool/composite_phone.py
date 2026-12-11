"""يحط سكرين شوت حقيقي على شاشة الموبايل جوه صورة بوز.

الاستخدام:
  python3 tool/composite_phone.py --pose pose.png --screen shot.png \
      --quad 303,347 441,345 413,645 272,648 --out out.png

--quad: الأركان الأربعة لشاشة الموبايل في صورة البوز، بالترتيب
        شمال-فوق، يمين-فوق، يمين-تحت، شمال-تحت (بكسل في الصورة الأصلية).
الصورة الناتجة بتحافظ على شفافية البوز.

الجودة: كل الشغل بيتعمل على ٣ أضعاف المقاس (supersampling) وبعدين بيتصغّر
لحجمه الأصلي، فالحواف بتطلع نضيفة من غير تعرّج ولا هالة بيضا. وبيتقصّ
حواف الشاشة جوه الموبايل بكسر بكسل عشان ما يبانش خط أبيض على البيزل.
"""
import argparse
from PIL import Image, ImageDraw, ImageFilter

SS = 3          # معامل التكبير للجودة
INSET = 1.2     # بكسل (بمقاس الشاشة الأصلي) بيتقص من حدود الشاشة


def coeffs(src_pts, dst_pts):
    """حل معادلات التحويل المنظوري 8×8 من غير مكتبات خارجية."""
    a, b = [], []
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

    # كل حاجة على ٣ أضعاف المقاس
    big = pose.resize((W * SS, H * SS), Image.LANCZOS)
    bw_s, bh_s = bw * SS, bh * SS
    shot_s = shot.resize((bw_s, bh_s), Image.LANCZOS)
    local = [((p[0] - x0) * SS, (p[1] - y0) * SS) for p in quad]
    src = [(0, 0), (bw_s, 0), (bw_s, bh_s), (0, bh_s)]
    warped = shot_s.transform((bw_s, bh_s), Image.PERSPECTIVE,
                              coeffs(src, local), Image.BICUBIC)

    # قناع بحدود الشاشة، متقصّر شوية ومضبّب عشان الحواف تندمج من غير هالة
    mask = Image.new('L', (bw_s, bh_s), 0)
    ImageDraw.Draw(mask).polygon(local, fill=255)
    inset = max(1, int(INSET * SS))
    mask = mask.filter(ImageFilter.MinFilter(inset * 2 + 1))
    mask = mask.filter(ImageFilter.GaussianBlur(SS * 0.6))

    layer = Image.new('RGBA', (W * SS, H * SS), (0, 0, 0, 0))
    warped = warped.convert('RGBA')
    warped.putalpha(mask)
    layer.paste(warped, (x0 * SS, y0 * SS), warped)
    big.alpha_composite(layer)

    out = big.resize((W, H), Image.LANCZOS)
    out.save(a.out)
    print('saved', a.out, out.size)


if __name__ == '__main__':
    main()
