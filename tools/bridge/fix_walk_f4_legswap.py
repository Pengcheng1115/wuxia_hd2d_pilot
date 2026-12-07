"""Hand-fix for side-view walk sheets whose frame 4 repeats frame 2's stride (A3 in bridge/tasks/walk_frames.md).

Profile contact poses share one silhouette; what tells "near leg forward" from "far leg forward" is which leg
carries the dark (far) tone. This rebuilds frame 4 from frame 2 and swaps the two legs' tones: the forward leg
(toward the image left) is shaded as the far leg, the rear leg is lit as the near leg. Outline pixels stay.

usage: python -I tools/bridge/fix_walk_f4_legswap.py <in_sheet.png> <out_sheet.png> [--preview out.png]
The original sheet is never overwritten unless out == in.
"""
import sys
import numpy as np
from PIL import Image

# --strength 0..1 (default 1). Use ~0.45 for bare-skin legs so the far leg reads as shade, not stockings.
STRENGTH = float(sys.argv[sys.argv.index('--strength') + 1]) if '--strength' in sys.argv else 1.0


def runs_of(mask_cols, gap=6, minw=40):
    xs = np.where(mask_cols)[0]
    runs = []; s = p = xs[0]
    for x in xs[1:]:
        if x > p + gap:
            runs.append((s, p)); s = x
        p = x
    runs.append((s, p))
    return [r for r in runs if r[1] - r[0] > minw]


def lum(a):
    return a[..., 0] * 0.299 + a[..., 1] * 0.587 + a[..., 2] * 0.114


def row_runs(row, minw=12):
    xs = np.where(row)[0]
    if not len(xs):
        return []
    runs = []; s = p = xs[0]
    for x in xs[1:]:
        if x > p + 1:
            runs.append((s, p)); s = x
        p = x
    runs.append((s, p))
    return [r for r in runs if r[1] - r[0] + 1 >= minw]   # drop poles, tassels, ribbon tips


def legswap(fig, mag, fwd_dark=True):
    minw = max(12, int(0.10 * (np.where((~mag).any(0))[0].ptp() + 1)))
    """Swap near/far leg tones only where the two legs are separate (below aprons, robe hems and crotch).
    Facing screen-left: the leftmost leg run of a row is the forward leg."""
    H, W, _ = fig.shape
    fg = ~mag
    rows = np.where(fg.sum(1) > 2)[0]
    bot = rows[-1]
    fwd = np.zeros_like(mag); rear = np.zeros_like(mag)
    hgt = bot - rows[0]
    two = [len(row_runs(fg[y], minw)) >= 2 for y in range(H)]
    # bottom-most block of rows (within the lowest 40%) where the legs are separate; one foot may lift off first
    y = bot
    while y > bot - 0.40 * hgt and not two[y]:
        y -= 1
    sep = 0; miss = 0
    while y > bot - 0.40 * hgt:
        rr = row_runs(fg[y], minw)
        if len(rr) >= 2:
            a0, a1 = rr[0]; b0 = rr[1][0]
            fwd[y, a0:a1 + 1] = True; rear[y, b0:rr[-1][1] + 1] = True
            sep += 1; miss = 0
        else:
            miss += 1
            if miss > 2:
                break
        y -= 1
    if sep < 8:
        return fig, None
    ink = lum(fig) < 40
    fwd &= fg & ~ink; rear &= fg & ~ink
    if fwd.sum() < 20 or rear.sum() < 20:
        return fig, None
    lf, lr = lum(fig)[fwd].mean(), lum(fig)[rear].mean()
    light = max(lf, lr) * (1 + 0.06 * STRENGTH)
    dark = max(lf, lr) * (1 - 0.38 * STRENGTH)
    tf, tr = (dark, light) if fwd_dark else (light, dark)
    # feather the top edge of the recoloured band so no straight horizontal seam shows across the thigh
    ys = np.where((fwd | rear).any(1))[0]
    ramp = np.clip((np.arange(H) - ys[0]) / 14.0, 0, 1)[:, None, None]
    scaled = fig.copy()
    scaled[fwd] = fig[fwd] * (tf / max(lf, 1))
    scaled[rear] = fig[rear] * (tr / max(lr, 1))
    out = np.clip(fig + ramp * (scaled - fig), 0, 255)
    return out, {'sep_rows': sep, 'fwd_px': int(fwd.sum()), 'rear_px': int(rear.sum()),
                 'lum_before': (round(lf, 1), round(lr, 1)), 'lum_after': (round(tf, 1), round(tr, 1))}


def main():
    src, dst = sys.argv[1], sys.argv[2]
    im = Image.open(src).convert('RGB')
    a = np.asarray(im).astype(float)
    mag = (a[..., 0] > 190) & (a[..., 1] < 90) & (a[..., 2] > 190)
    r = runs_of((~mag).sum(0) > 4)
    if len(r) != 4:   # ribbons/props bridge columns: fall back to even quarters (sheets are evenly spaced)
        q = a.shape[1] // 4
        r = [(i * q, (i + 1) * q - 1) for i in range(4)]
        print('NOTE quarter split', src)
    (a2, b2), (a4, b4) = r[1], r[3]
    f2 = a[:, a2:b2 + 1]; m2 = mag[:, a2:b2 + 1].copy()
    new2, info2 = legswap(f2, m2, fwd_dark=False)   # frame 2: near leg forward
    new4, info = legswap(f2, m2, fwd_dark=True)     # frame 4: far leg forward
    if info is None or info2 is None:
        print('SKIP', src, 'could not isolate legs'); sys.exit(2)
    out = a.copy()
    blk = out[:, a2:b2 + 1]; blk[~m2] = new2[~m2]; out[:, a2:b2 + 1] = blk
    # clear old frame 4 and paste the fixed frame 2 centred on frame 4's old centre, same baseline
    out[:, a4:b4 + 1] = [255, 0, 255]
    w = b2 - a2 + 1
    c4 = (a4 + b4) // 2
    x = max(0, min(out.shape[1] - w, c4 - w // 2))
    region = out[:, x:x + w]
    keep = ~m2
    region[keep] = new4[keep]
    out[:, x:x + w] = region
    Image.fromarray(out.astype(np.uint8)).save(dst)
    print('OK', src, '->', dst, info)
    if '--preview' in sys.argv:
        pv = sys.argv[sys.argv.index('--preview') + 1]
        Image.fromarray(out.astype(np.uint8)).save(pv)


if __name__ == '__main__':
    main()
