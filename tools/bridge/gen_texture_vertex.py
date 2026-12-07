"""Scene texture redo via Vertex AI, per bridge/tasks/textures.md.

generate: python -I tools/bridge/gen_texture_vertex.py gen <key> <count> ["extra prompt"]
          -> tools/art_raw_v2/textures/_cands/<key>/raw_<ts>_<i>.png (spend logged to bridge/vertex_spend.csv)
post:     python -I tools/bridge/gen_texture_vertex.py post <key> <raw.png> [--save]
          256x256, mean-colour match to the current texture, seamless edges, <=28 colours no dither,
          height map from luminance, 512 tile2x2 preview. Without --save writes to _cands/<key>/post_<name>_*.png;
          with --save writes <key>_{albedo,height,tile2x2_preview}.png (old ones renamed <key>_prev_<time>_*).
"""
import base64, io, json, os, sys, time, urllib.request
from datetime import datetime
import numpy as np
from PIL import Image, ImageFilter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_walk_vertex as g

ROOT = g.ROOT
ORIG = os.path.join(ROOT, 'godot_project', 'assets', 'textures', 'qingxi_pbr')
OUT = os.path.join(ROOT, 'tools', 'art_raw_v2', 'textures')
COLORS = 28

WHAT = {
    'ground_b_jiangnan_alley_cobble':
        'a weathered Jiangnan alley ground surface of small cobbles and gravel: grain, tiny pits, mud stains and damp patches. '
        'NO joints, NO grout lines, NO stone outlines, NO grid of any kind: only the surface detail (a shader draws the joints later). '
        'Ignore the streaks and lines in the reference; keep only its colour and overall value.',
    'jiangnan_stucco_wall':
        'an old whitewashed lime-plaster wall: faint trowel marks, yellowish water stains, greyer damp near the bottom, '
        'a few small flakes peeled off showing the grey base coat. NO bricks.',
    'jiangnan_slate_tile':
        'grey-blue Chinese roof tiles laid in vertical rows: keep EXACTLY the same number of tile rows and columns, the same direction '
        'and the same spacing as the reference; individual tiles vary slightly in value.',
    'jiangnan_embankment_stone':
        'a river embankment wall of dressed stone blocks: keep EXACTLY the same number of courses, the same staggered bond and the same '
        'block sizes and positions as the reference; damp stone, a little moss in the joints.',
    'interior_wood_wall':
        'an interior wall of vertical wooden boards: keep EXACTLY the same number of boards and the same direction as the reference; '
        'LOW-contrast wood grain (it gets tinted gold, walnut and black lacquer, so strong grain looks dirty).',
    'interior_timber_floor':
        'an interior floor of horizontal timber planks: keep EXACTLY the same number of planks, the same direction and the same staggered '
        'end joints as the reference; light wear, old varnish colour.',
    'interior_cellar_stone':
        'a cellar wall of rough-hewn irregular stone blocks: keep EXACTLY the same block sizes and layout as the reference; '
        'damp, cool grey, deep dark joints.',
}


def prompt(key, extra=''):
    return ('Repaint the attached seamless game texture as a pixel art texture for an HD-2D wuxia RPG set in Jiangnan, China. '
            f'Subject: {WHAT[key]} '
            'Keep the layout of the reference so it lines up with the same UV mapping, and keep its overall colour and brightness. '
            'Replace the photographic, over-sharpened, plastic, streaky-noise look with clean hand-placed pixel art: '
            'a limited palette of about 24-32 colours, no dithering, crisp clusters. '
            'Flat and evenly lit: no light direction, no cast shadows, no highlights, no vignette, no text, no border. '
            'Seamless: it must tile on all four edges. Fill the whole square image edge to edge, viewed straight on. ' + extra)


def orig(key):
    return Image.open(os.path.join(ORIG, key + '.png')).convert('RGB')


def lum(a):
    return a[..., 0] * 0.299 + a[..., 1] * 0.587 + a[..., 2] * 0.114


def gen(key, n, extra=''):
    ref = Image.open(os.environ['TEX_REF']).convert('RGB') if os.environ.get('TEX_REF') else orig(key)
    ref = ref.resize((1024, 1024), Image.NEAREST if ref.width < 1024 else Image.LANCZOS)
    buf = io.BytesIO(); ref.save(buf, 'PNG')
    url = (f'https://aiplatform.googleapis.com/v1/projects/{g.PROJECT}/locations/global/'
           f'publishers/google/models/{g.MODEL}:generateContent')
    body = {'contents': [{'role': 'user', 'parts': [
        {'text': prompt(key, extra)},
        {'inline_data': {'mime_type': 'image/png', 'data': base64.b64encode(buf.getvalue()).decode()}}]}],
        'generationConfig': {'responseModalities': ['IMAGE'], 'imageConfig': {'aspectRatio': '1:1', 'imageSize': '1K'}}}
    out = os.path.join(OUT, '_cands', key); os.makedirs(out, exist_ok=True)
    made = i = tries = 0
    while i < n:
        req = urllib.request.Request(url, data=json.dumps(body).encode(), headers={
            'Authorization': 'Bearer ' + g.token(), 'x-goog-user-project': g.PROJECT, 'Content-Type': 'application/json'})
        try:
            resp = json.load(urllib.request.urlopen(req, timeout=180))
        except Exception as e:
            print(key, i, 'ERR', getattr(e, 'code', ''), flush=True)
            if tries < 6:   # per-minute rate limit: back off, retry the same slot
                tries += 1; time.sleep(20 * tries); continue
            i += 1; continue
        tries = 0
        for c in resp.get('candidates', []):
            for p in c.get('content', {}).get('parts', []):
                blob = p.get('inlineData') or p.get('inline_data')
                if blob:
                    im = Image.open(io.BytesIO(base64.b64decode(blob['data']))).convert('RGB')
                    name = os.path.join(out, f'raw_{int(time.time())}_{i}.png')
                    im.save(name); made += 1; print(key, i, os.path.basename(name), im.size, flush=True)
        i += 1
    if made:
        g.log_spend(key, 'texture', made)
    print('IMAGES_MADE', key, made, flush=True)


def seamless(a, band=12):
    """Make opposite edges meet: the mismatch at each edge is split and faded out over `band` pixels."""
    a = a.copy()
    H, W, _ = a.shape
    r = (1 - np.arange(band) / band)[:, None]            # 1 at the edge -> 0 inside
    d = (a[:, -1] - a[:, 0]) / 2                          # per-row mismatch (H,3)
    a[:, :band] += (d[:, None, :] * r[None, :, :])        # left edge up toward the middle value
    a[:, -band:] -= (d[:, None, :] * r[::-1][None, :, :])
    d = (a[-1] - a[0]) / 2
    a[:band] += d[None, :, :] * r[:, :, None]
    a[-band:] -= d[None, :, :] * r[::-1][:, :, None]
    return a


def detrend(a, k=32):
    """Remove the overall top-to-bottom and left-to-right slope (damp bands, lighting) so the tile repeats evenly."""
    H, W, _ = a.shape
    dy = a[-k:].mean((0, 1)) - a[:k].mean((0, 1))
    dx = a[:, -k:].mean((0, 1)) - a[:, :k].mean((0, 1))
    ty = (np.arange(H) / (H - 1) - 0.5)[:, None, None]
    tx = (np.arange(W) / (W - 1) - 0.5)[None, :, None]
    return a - ty * dy[None, None, :] - tx * dx[None, None, :]


def xfade(a, band=56):
    """Blend toward a half-offset copy near the borders: the copy's centre is continuous across the wrap."""
    H, W, _ = a.shape
    sh = np.roll(a, (H // 2, W // 2), (0, 1))
    d = np.minimum.outer(np.minimum(np.arange(H), H - 1 - np.arange(H)), np.minimum(np.arange(W), W - 1 - np.arange(W)))
    w = np.clip(d / band, 0, 1)[..., None]
    return a * w + sh * (1 - w)


# height-map spread (grey levels per std); low for surfaces that get tinted and reused on furniture
HEIGHT_AMP = {'interior_wood_wall': 10, 'interior_timber_floor': 24}
CONTRAST = {'interior_wood_wall': 0.8}   # allowed contrast vs the current texture, per key (default 1.0)
STOCHASTIC = {'ground_b_jiangnan_alley_cobble', 'jiangnan_stucco_wall'}


def seam_score(a):
    """edge-to-wrapped-edge step vs the typical neighbouring-pixel step (1.0 = invisible)."""
    L = lum(a.astype(float))
    inner = (np.abs(np.diff(L, axis=1)).mean() + np.abs(np.diff(L, axis=0)).mean()) / 2
    # step across the wrap at 8 px in from the edge band vs the same step inside: compares the band, not the edge pixel
    wrap = (np.abs(L[:, 0] - L[:, -1]).mean() + np.abs(L[0] - L[-1]).mean()) / 2
    lowband = abs(L[:32].mean() - L[-32:].mean()) + abs(L[:, :32].mean() - L[:, -32:].mean())
    return round(wrap / max(inner, 1e-6), 2), round(lowband, 1)


def post(key, raw, save=False):
    o = np.asarray(orig(key)).astype(float)
    target = o.reshape(-1, 3).mean(0)
    im = Image.open(raw).convert('RGB')
    s = min(im.size); im = im.crop(((im.width - s) // 2, (im.height - s) // 2, (im.width + s) // 2, (im.height + s) // 2))
    a = np.asarray(im.resize((256, 256), Image.Resampling.BOX)).astype(float)
    a = detrend(a)
    # never more contrasty than the current texture (blotches read as repeats when tiled)
    ostd, nstd = lum(o).std(), lum(a).std()
    if nstd > ostd * CONTRAST.get(key, 1.0):
        m = a.reshape(-1, 3).mean(0); a = m + (a - m) * (ostd * CONTRAST.get(key, 1.0) / nstd)
    a = xfade(a) if key in STOCHASTIC else seamless(a, band=24)
    for _ in range(3):   # quantising moves the mean a little: re-match and re-quantise
        a = np.clip(a * (target / np.maximum(a.reshape(-1, 3).mean(0), 1)), 0, 255)
        q = Image.fromarray(a.astype(np.uint8)).quantize(COLORS, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert('RGB')
        a = np.asarray(q).astype(float)
    alb = a.astype(np.uint8)
    L = lum(a)
    hb = np.asarray(Image.fromarray(L.astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))).astype(float)
    std = max(hb.std(), 1)
    h = np.clip(150 + (hb - np.median(hb)) / std * HEIGHT_AMP.get(key, 38), 0, 255).astype(np.uint8)
    prev = Image.new('RGB', (512, 512))
    for x in (0, 256):
        for y in (0, 256):
            prev.paste(Image.fromarray(alb), (x, y))
    stats = {'colors': len(np.unique(alb.reshape(-1, 3), axis=0)),
             'mean_rgb': alb.reshape(-1, 3).mean(0).round(1).tolist(), 'orig_mean': target.round(1).tolist(),
             'lum_diff_pct': round((lum(a).mean() - lum(o).mean()) / lum(o).mean() * 100, 2),
             'seam_score': seam_score(alb)}
    if save:
        stamp = datetime.now().strftime('%Y%m%d_%H%M%S')
        for kind in ('albedo', 'height', 'tile2x2_preview'):
            p = os.path.join(OUT, f'{key}_{kind}.png')
            if os.path.exists(p):
                os.rename(p, os.path.join(OUT, f'{key}_prev_{stamp}_{kind}.png'))
        base = os.path.join(OUT, key)
    else:
        base = os.path.join(OUT, '_cands', key, 'post_' + os.path.splitext(os.path.basename(raw))[0])
    Image.fromarray(alb).save(base + '_albedo.png')
    Image.fromarray(h).convert('RGB').save(base + '_height.png')
    prev.save(base + '_tile2x2_preview.png')
    print('POST', key, os.path.basename(raw), stats, '->', base, flush=True)
    return stats


if __name__ == '__main__':
    cmd = sys.argv[1]
    if cmd == 'gen':
        gen(sys.argv[2], int(sys.argv[3]), sys.argv[4] if len(sys.argv) > 4 else '')
    elif cmd == 'post':
        post(sys.argv[2], sys.argv[3], '--save' in sys.argv)
