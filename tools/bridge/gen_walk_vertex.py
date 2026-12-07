"""Walk-frame candidates via Vertex AI (gemini-3.1-flash-image), per bridge/tasks/walk_frames.md.

usage: python -I tools/bridge/gen_walk_vertex.py <arch> <direction> <count> "<DESC>" [hold_phrase]
  hold_phrase: e.g. "holding a fishing rod naturally" (replaces the arms half-sentence)
Candidates -> tools/art_raw_v2/sprites_walk/_cands/<arch>/<direction>_<ts>_<i>.png
Every successful image is appended to bridge/vertex_spend.csv (est. USD 0.067 per 1K image).
Credentials: gcloud application-default credentials; nothing secret is printed.
"""
import base64, csv, io, json, os, sys, time, urllib.parse, urllib.request
from datetime import datetime
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
WALK = os.path.join(ROOT, 'tools', 'art_raw_v2', 'sprites_walk')
SPEND = os.path.join(ROOT, 'bridge', 'vertex_spend.csv')
PROJECT = os.environ.get('GOOGLE_CLOUD_PROJECT') or 'gen-lang-client-0965932809'
MODEL = os.environ.get('WALK_MODEL', 'gemini-3.1-flash-image')
USD_PER_IMAGE = 0.134 if 'pro' in MODEL else 0.067

VIEW = {
    'front': 'front view, facing the viewer',
    'front_left': 'front-left 3/4 view, body turned toward the left side of the image',
    'left': 'left side profile, facing the left side of the image',
    'back_left': 'back-left 3/4 view, back mostly to the viewer, turned toward the left side of the image',
    'back': 'back view, back to the viewer',
}


def prompt(desc, view, hold):
    act = ('Relaxed everyday walk, ' + (hold + ', ' if hold else 'arms hanging and swinging naturally at the sides, ')
           + 'not a fighting stance.')
    side = (" Frame 2 and frame 4 must step with OPPOSITE legs: in frame 2 the figure's own left leg is forward, "
            "in frame 4 the figure's own right leg is forward, so the two frames are clearly different.")
    if view in ('front_left', 'left', 'back_left'):
        side = (' The character walks toward the LEFT edge of the image in every frame, including frame 1.'
                " Frame 2: the leg NEARER to the viewer steps forward and the far leg is behind."
                " Frame 4: the leg FARTHER from the viewer steps forward and the near leg is behind;"
                " frame 4 must look visibly different from frame 2, never a copy of it.")
    if view == 'back':
        side += ' Show only the back in all 4 frames; the face is never visible.'
    if view == 'back_left':
        side += ' Only a sliver of the cheek shows on the left side of the head in all 4 frames.'
    return (
        f'Pixel art game sprite sheet, HD-2D wuxia RPG, Jiangnan China. One character: {desc}. {act}\n'
        'Exactly 4 frames in one horizontal row, same character, same size, evenly spaced, not touching:\n'
        'idle standing, left foot forward contact, legs passing, right foot forward contact.\n'
        f'All 4 frames face the SAME direction: {VIEW[view]}.{side}\n'
        'About 3.2 heads tall, each figure (including anything held) about 80% of the image height, 1-pixel dark brown ink outline, flat cel shading with 2-3 tones, light from upper left,\n'
        'muted earthy palette, crisp hand-placed pixels. Feet of all 4 frames on the same baseline.\n'
        'Solid flat #FF00FF magenta background, no shadow, no ground, no text, no gradient, no glow, no blur.\n'
        'Match the attached reference character exactly in costume, colors and hairstyle, but NOT its pose. '
        'Keep every part of the figures, including ribbons and hair, well inside the image edges. Leave a clear magenta gap of at least 30 pixels between neighbouring figures: held objects, baskets, sleeves and ribbons must never overlap or touch the next figure. 16:9 image.')


def check(im):
    a = np.asarray(im.convert('RGB')).astype(int)
    mag = (a[..., 0] > 190) & (a[..., 1] < 90) & (a[..., 2] > 190)
    xs = np.where((~mag).sum(0) > 4)[0]
    runs = []
    if len(xs):
        s = p = xs[0]
        for x in xs[1:]:
            if x > p + 6:
                runs.append((s, p)); s = x
            p = x
        runs.append((s, p))
    runs = [r for r in runs if r[1] - r[0] > 40]
    hs = []
    for x0, x1 in runs:
        rows = np.where((~mag[:, x0:x1 + 1]).sum(1) > 2)[0]
        hs.append(int(rows[-1] - rows[0]))
    spread = round((max(hs) - min(hs)) / max(hs) * 100, 2) if hs else None
    edge = float(np.concatenate([mag[:3].ravel(), mag[-3:].ravel(), mag[:, :3].ravel(), mag[:, -3:].ravel()]).mean())
    return {'figures': len(runs), 'heights': hs, 'h_spread_pct': spread, 'edge_magenta': round(edge, 3)}


_TOK = {}
def token():
    if _TOK.get('exp', 0) > time.time() + 60:
        return _TOK['t']
    c = json.load(open(os.path.join(os.environ['APPDATA'], 'gcloud', 'application_default_credentials.json')))
    data = urllib.parse.urlencode({'client_id': c['client_id'], 'client_secret': c['client_secret'],
                                   'refresh_token': c['refresh_token'], 'grant_type': 'refresh_token'}).encode()
    r = json.load(urllib.request.urlopen('https://oauth2.googleapis.com/token', data=data, timeout=30))
    _TOK['t'] = r['access_token']; _TOK['exp'] = time.time() + int(r.get('expires_in', 3000))
    return _TOK['t']


def log_spend(arch, view, n):
    new = not os.path.exists(SPEND)
    with open(SPEND, 'a', newline='', encoding='utf-8') as f:
        w = csv.writer(f)
        if new:
            w.writerow(['time', 'asset', 'view', 'model', 'images', 'est_usd'])
        w.writerow([datetime.now().isoformat(timespec='seconds'), arch, view, MODEL, n, round(n * USD_PER_IMAGE, 3)])


EDIT = ('Edit this 4-frame pixel art walk-cycle sprite sheet. Keep frames 1, 2 and 3 exactly as they are, pixel for pixel, '
        'and keep the magenta background. Redraw ONLY frame 4 (the rightmost figure) as the opposite contact pose of frame 2: '
        'the leg that is behind in frame 2 is now stepping forward, and the leg that is forward in frame 2 is now behind. '
        'Same character, same facing direction, same size, same baseline, same costume and held object as frame 2. {extra}')


def main():
    # edit mode: gen_walk_vertex.py --edit <arch> <view> <n> <src.png> [extra]
    edit = sys.argv[1] == '--edit'
    if edit:
        arch, view, n, src = sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5]
        text = EDIT.format(extra=sys.argv[6] if len(sys.argv) > 6 else '')
        img = src
    else:
        arch, view, n, desc = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]
        hold = sys.argv[5] if len(sys.argv) > 5 else ''
        text = prompt(desc, view, hold)
        img = os.path.join(WALK, '_refs', arch, f'{view}_ref.png')
    out = os.path.join(WALK, '_cands', arch); os.makedirs(out, exist_ok=True)
    url = (f'https://aiplatform.googleapis.com/v1/projects/{PROJECT}/locations/global/'
           f'publishers/google/models/{MODEL}:generateContent')
    body = {'contents': [{'role': 'user', 'parts': [
                {'text': text},
                {'inline_data': {'mime_type': 'image/png', 'data': base64.b64encode(open(img, 'rb').read()).decode()}}]}],
            'generationConfig': {'responseModalities': ['IMAGE'], 'imageConfig': {'aspectRatio': os.environ.get('WALK_ASPECT', '16:9'), 'imageSize': '1K'}}}
    made = 0
    i = 0
    while i < n:
        req = urllib.request.Request(url, data=json.dumps(body).encode(), headers={
            'Authorization': 'Bearer ' + token(), 'x-goog-user-project': PROJECT, 'Content-Type': 'application/json'})
        try:
            resp = json.load(urllib.request.urlopen(req, timeout=180))
        except Exception as e:
            code = getattr(e, 'code', '')
            print(arch, view, i, 'ERR', code, (e.read()[:120] if hasattr(e, 'read') else e), flush=True)
            tries = getattr(main, '_tries', 0)
            if tries < 6:  # 429 here is a per-minute rate limit: back off and retry the same slot
                main._tries = tries + 1; time.sleep(20 * (tries + 1)); continue
            i += 1; continue
        for c in resp.get('candidates', []):
            for p in c.get('content', {}).get('parts', []):
                blob = p.get('inlineData') or p.get('inline_data')
                if blob:
                    im = Image.open(io.BytesIO(base64.b64decode(blob['data']))).convert('RGB')
                    name = os.path.join(out, f'{view}_{"edit_" if edit else ""}{int(time.time())}_{i}.png')
                    im.save(name); made += 1
                    print(arch, view, i, os.path.basename(name), im.size, check(im), flush=True)
        main._tries = 0
        i += 1
    if made:
        log_spend(arch, view + (' (edit)' if edit else ''), made)
    print('IMAGES_MADE', arch, view, made, flush=True)


if __name__ == '__main__':
    main()
