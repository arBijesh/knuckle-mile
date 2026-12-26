"""Painted lorry, paint sheets: every flower, feather, star and border is drawn here by us, as vectors.
  python3 tools/modeling/veh_lorry_art.py       writes cache/lorry_{a,b}.svg, lorry_h.svg (relief), lorry_sign.svg and the PNGs
No god, leader, film star, party mark, maker badge or letter anywhere."""
import math, os, random, subprocess, json
HERE = os.path.dirname(os.path.abspath(__file__)); CACHE = os.path.join(HERE, 'cache')
N = 2048
# name: x, y, w, h in sheet pixels (from the top left)  |  what it covers in metres (a0, b0, a1, b1): a along, b up
RECT = {
    'side':  (24, 16, 2000, 600), 'front': (24, 640, 828, 396), 'tail': (876, 640, 871, 600),
    'cab':   (24, 1060, 601, 720), 'crown': (650, 1264, 850, 223), 'bumper': (650, 1511, 864, 122),
    'visor': (650, 1657, 792, 94), 'plain': (1772, 640, 252, 600), 'hub': (1530, 1264, 250, 250),
    'trim':  (24, 1804, 1000, 224), 'far': (1050, 1804, 974, 224), 'box': (1530, 1540, 494, 240), 'cream': (1800, 1264, 224, 250)}
SPAN = {'side': (-3.70, 1.10, 1.856, 2.767), 'front': (-1.15, .62, 1.15, 1.72), 'tail': (-1.21, 1.10, 1.21, 2.767),
        'cab': (1.95, .62, 3.62, 2.62), 'crown': (-1.18, 2.55, 1.18, 3.17), 'bumper': (-1.2, .45, 1.2, .79),
        'visor': (-1.1, 2.36, 1.1, 2.62)}
TRIMS = ['border1', 'border2', 'main', 'accent', 'cream', 'dark', 'wood', 'bed']     # strips of 28 px in 'trim'
SCHEMES = {
    'a': dict(side='#0f5a63', panel='#0b4550', panel2='#7b1f2b', cab='#d8921f', cab2='#a8321f', rail='#c9381f', edge='#f0c64a', cream='#f1e3c0',
              leaf='#2f8a3c', leaf2='#8fc247', pet=['#e24a2b', '#f6a6b0', '#fbe3dd'], pet2=['#d9268a', '#f39ac7', '#ffe9f4'], pet3=['#f2b01e', '#fbd967', '#fff3c4'],
              blue='#1a53b5', sky=['#f6b24a', '#f7d98c'], bed='#8a2018'),
    'b': dict(side='#8c2119', panel='#6d1712', panel2='#175a3c', cab='#2f7fae', cab2='#e0a32c', rail='#1f6f4a', edge='#efe0b0', cream='#f3e8cf',
              leaf='#1f7a4a', leaf2='#7fc06a', pet=['#f0efe8', '#f7cfd8', '#e88fa6'], pet2=['#f08a1d', '#fbc15c', '#fff0c8'], pet3=['#2f8fd0', '#8accf0', '#e7f7ff'],
              blue='#2456a8', sky=['#7cc0de', '#d5ecec'], bed='#8a2018')}
R = random.Random(7)

def petal(L, w, tip=.5):
    return f'M0 0C{w*.9:.1f} {-L*.25:.1f} {w:.1f} {-L*.7:.1f} 0 {-L:.1f}C{-w:.1f} {-L*.7:.1f} {-w*.9:.1f} {-L*.25:.1f} 0 0Z'
def round_petal(L, w): return f'M0 0C{w*.55:.1f} {-L*.25:.1f} {w*1.35:.1f} {-L:.1f} 0 {-L:.1f}C{-w*1.35:.1f} {-L:.1f} {-w*.55:.1f} {-L*.25:.1f} 0 0Z'
def at(x, y, body, rot=0, s=1): return f'<g transform="translate({x:.1f} {y:.1f}) rotate({rot:.1f}) scale({s:.3f})">{body}</g>'
def rose(r, c, n=8):
    """a layered bloom as a sign painter does it: dark base, mid petals, light strokes"""
    o = ''
    for k, (sc, off, col) in enumerate([(1, 0, c[0]), (.74, 180 / n, c[1]), (.46, 0, c[2])]):
        for i in range(n):
            a = 360 * i / n + off
            o += f'<path d="{round_petal(r*sc, r*sc*.42)}" fill="{col}" stroke="{c[0]}" stroke-width="{r*.035:.2f}" transform="rotate({a:.1f})"/>'
            o += f'<path d="M0 {-r*sc*.35:.1f}Q{r*.03:.1f} {-r*sc*.6:.1f} 0 {-r*sc*.86:.1f}" stroke="{c[min(k+1,2)]}" stroke-width="{r*.05:.2f}" fill="none" stroke-linecap="round" transform="rotate({a:.1f})"/>'
    o += f'<circle r="{r*.17:.1f}" fill="#f3b622"/><circle r="{r*.09:.1f}" fill="#a65310"/>'
    return o
def marigold(r):
    """a round garland marigold, ring on ring of short ruffled petals. No leaves, so that it cannot be read as any party mark."""
    o = f'<circle r="{r*.80:.1f}" fill="#b8480c"/>'
    for sc, n, col, ed in ((1, 16, '#e8730f', '#b8480c'), (.78, 14, '#f28a14', '#c2540d'), (.57, 11, '#f7a11d', '#cf6410'), (.37, 8, '#fbbb35', '#d97a14')):
        q = r * sc; k = q * math.sin(math.pi / n) * 1.12
        for i in range(n): a = 2 * math.pi * (i + .5 * (n % 4 == 2)) / n; o += f'<circle cx="{(q-k)*math.sin(a):.1f}" cy="{-(q-k)*math.cos(a):.1f}" r="{k:.1f}" fill="{col}" stroke="{ed}" stroke-width="{r*.035:.2f}"/>'
        o += f'<circle r="{q-k:.1f}" fill="{col}"/>'
    return o + f'<circle r="{r*.13:.1f}" fill="#c8620f"/>'
def leaf(L, S, flip=1):
    return f'<path d="M0 0C{flip*L*.45:.1f} {-L*.1:.1f} {flip*L*.4:.1f} {-L*.7:.1f} 0 {-L:.1f}C{-flip*L*.12:.1f} {-L*.6:.1f} {-flip*L*.12:.1f} {-L*.3:.1f} 0 0Z" fill="{S["leaf"]}"/><path d="M0 {-L*.08:.1f}Q{flip*L*.14:.1f} {-L*.5:.1f} 0 {-L*.94:.1f}" stroke="{S["leaf2"]}" stroke-width="{L*.055:.1f}" fill="none"/>'
def feather(L, S):
    """peacock feather, root at 0,0, eye at the top"""
    o = f'<path d="M0 0Q{L*.05:.1f} {-L*.4:.1f} 0 {-L*.78:.1f}" stroke="#c89b3a" stroke-width="{L*.018:.1f}" fill="none"/>'
    for i in range(18):
        t = i / 17; y = -L * (.16 + .56 * t); w = L * (.08 + .15 * t)
        for s in (-1, 1): o += f'<path d="M0 {y:.1f}Q{s*w*.55:.1f} {y-L*.02:.1f} {s*w:.1f} {y-L*.13:.1f}" stroke="{"#2c9c58" if i%2 else "#69b84a"}" stroke-width="{L*.014:.1f}" fill="none" stroke-linecap="round"/>'
    e = L * .20; cy = -L * .80
    for sc, col in ((1, '#2f8f4e'), (.84, '#b8c447'), (.68, '#b46a22'), (.52, '#1aa1a8'), (.34, '#142a86')):
        o += f'<path d="M0 {cy+e*sc*1.05:.1f}C{e*sc*1.15:.1f} {cy+e*sc*.6:.1f} {e*sc*.95:.1f} {cy-e*sc:.1f} 0 {cy-e*sc:.1f}C{-e*sc*.95:.1f} {cy-e*sc:.1f} {-e*sc*1.15:.1f} {cy+e*sc*.6:.1f} 0 {cy+e*sc*1.05:.1f}Z" fill="{col}"/>'
    return o + f'<ellipse cx="{-e*.1:.1f}" cy="{cy-e*.12:.1f}" rx="{e*.05:.1f}" ry="{e*.1:.1f}" fill="#bfe8ff"/>'
def star(r, c0, c1, n=8, k=.45):
    o = ''
    for i in range(n):
        a = 2 * math.pi * i / n; b = math.pi / n
        p = lambda q, t: f'{q*math.sin(t):.1f} {-q*math.cos(t):.1f}'
        o += f'<path d="M0 0L{p(r*k,a-b)}L{p(r,a)}Z" fill="{c0}"/><path d="M0 0L{p(r,a)}L{p(r*k,a+b)}Z" fill="{c1}"/>'
    return o
def rect(x, y, w, h, f, rx=0, extra=''): return f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{rx}" fill="{f}" {extra}/>'
def hborder(x, y, w, h, S, kind=0):
    """a painted border strip with its own ground"""
    o = ''
    if kind == 0:      # diamonds and dots between lines
        o += rect(x, y, w, h, S['rail']) + rect(x, y, w, h * .10, S['edge']) + rect(x, y + h * .90, w, h * .10, S['edge']); n = max(1, round(w / (h * 1.1))); p = w / n
        for i in range(n):
            cx = x + p * (i + .5); cy = y + h / 2; a = h * .30
            o += f'<path d="M{cx-p*.36:.1f} {cy:.1f}L{cx:.1f} {cy-a:.1f}L{cx+p*.36:.1f} {cy:.1f}L{cx:.1f} {cy+a:.1f}Z" fill="{S["cream"]}"/><path d="M{cx-p*.2:.1f} {cy:.1f}L{cx:.1f} {cy-a*.56:.1f}L{cx+p*.2:.1f} {cy:.1f}L{cx:.1f} {cy+a*.56:.1f}Z" fill="{S["blue"]}"/><circle cx="{cx+p*.5:.1f}" cy="{cy:.1f}" r="{h*.09:.1f}" fill="{S["edge"]}"/>'
    elif kind == 1:    # hanging scallops
        o += rect(x, y, w, h, S['edge']); n = max(1, round(w / (h * 1.0))); p = w / n
        for i in range(n):
            cx = x + p * (i + .5)
            for r, c in ((.50, S['cab2'] if i % 2 else S['leaf']), (.34, S['cream']), (.18, S['blue'])): o += f'<path d="M{cx-p*r:.1f} {y:.1f}A{p*r:.1f} {h*r*1.75:.1f} 0 0 0 {cx+p*r:.1f} {y:.1f}Z" fill="{c}"/>'
    else:              # running wave with buds
        o += rect(x, y, w, h, S['cream']) + rect(x, y, w, h * .08, S['cab2']) + rect(x, y + h * .92, w, h * .08, S['cab2']); n = max(2, round(w / (h * 2.2))); p = w / n
        d = f'M{x:.1f} {y+h/2:.1f}' + ''.join(f'q{p/4:.1f} {-h*.42:.1f} {p/2:.1f} 0q{p/4:.1f} {h*.42:.1f} {p/2:.1f} 0' for _ in range(n)); o += f'<path d="{d}" stroke="{S["leaf"]}" stroke-width="{h*.07:.1f}" fill="none"/>'
        for i in range(n):
            o += at(x + p * (i + .25), y + h * .60, rose(h * .22, S['pet'], 6)) + at(x + p * (i + .75), y + h * .40, rose(h * .22, S['pet3'], 6))
            for q, a in ((.03, 60), (.5, -60), (.55, 120)): o += at(x + p * (i + q), y + h * .5, leaf(h * .3, S), a)
    return o
def scene(x, y, w, h, S, k):
    """a small painted view: palms, water, hills and a boat"""
    i = f's{k}{int(x)}'; o = f'<clipPath id="{i}"><rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{h*.08:.0f}"/></clipPath><g clip-path="url(#{i})">'
    for q in range(8): o += rect(x, y + h * .6 * q / 8, w, h * .6 / 8 + 1, mix(S['sky'][0], S['sky'][1], q / 7))
    o += f'<path d="M{x+w*.52:.1f} {y+h*.16:.1f}q{w*.05:.1f} {-h*.05:.1f} {w*.10:.1f} 0q{w*.05:.1f} {-h*.05:.1f} {w*.10:.1f} 0" stroke="#4a3a34" stroke-width="{h*.012:.1f}" fill="none"/><path d="M{x+w*.70:.1f} {y+h*.27:.1f}q{w*.035:.1f} {-h*.035:.1f} {w*.07:.1f} 0q{w*.035:.1f} {-h*.035:.1f} {w*.07:.1f} 0" stroke="#4a3a34" stroke-width="{h*.010:.1f}" fill="none"/>'
    o += f'<path d="M{x} {y+h*.6}L{x+w*.18:.1f} {y+h*.36:.1f}L{x+w*.36:.1f} {y+h*.56:.1f}L{x+w*.55:.1f} {y+h*.42:.1f}L{x+w*.8:.1f} {y+h*.58:.1f}L{x+w} {y+h*.48:.1f}V{y+h*.66:.1f}H{x}Z" fill="#46688c"/><path d="M{x} {y+h*.62}Q{x+w*.3:.1f} {y+h*.5:.1f} {x+w*.6:.1f} {y+h*.6:.1f}T{x+w} {y+h*.56:.1f}V{y+h*.7:.1f}H{x}Z" fill="#3c7d4a"/>'
    o += rect(x, y + h * .64, w, h * .36, '#2b86a8')
    for q in range(9): o += f'<path d="M{x+R.random()*w*.8:.1f} {y+h*(.68+.028*q):.1f}h{w*(.08+.1*R.random()):.1f}" stroke="#bfe6ea" stroke-width="{h*.012:.1f}"/>'
    o += f'<path d="M{x+w*.50:.1f} {y+h*.78:.1f}q{w*.12:.1f} {h*.12:.1f} {w*.28:.1f} 0l{-w*.02:.1f} {h*.09:.1f}h{-w*.23:.1f}Z" fill="#6e2f1b"/><path d="M{x+w*.63:.1f} {y+h*.76:.1f}V{y+h*.46:.1f}Q{x+w*.76:.1f} {y+h*.6:.1f} {x+w*.75:.1f} {y+h*.75:.1f}Z" fill="#f4ead2"/>'
    o += f'<path d="M{x} {y+h*.86:.1f}Q{x+w*.25:.1f} {y+h*.72:.1f} {x+w*.5:.1f} {y+h}H{x}Z" fill="#d6b06a"/>'
    for px, ph, ln in ((.14, .62, .04), (.27, .48, .07)):
        bx, by = x + w * px, y + h * .9; tx, ty = bx + w * ln, by - h * ph; o += f'<path d="M{bx:.1f} {by:.1f}Q{bx:.1f} {by-h*ph*.6:.1f} {tx:.1f} {ty:.1f}" stroke="#5b3a20" stroke-width="{h*.028:.1f}" fill="none"/>'
        for a in range(-150, 160, 38): o += f'<g transform="translate({tx:.1f} {ty:.1f}) rotate({a})"><path d="M0 0Q{h*.06:.1f} {-h*.17:.1f} {h*.015:.1f} {-h*.24:.1f}Q{-h*.03:.1f} {-h*.12:.1f} 0 0Z" fill="{"#2e7a35" if a%2 else "#1f5f2d"}"/></g>'
    return o + '</g>' + rect(x, y, w, h, 'none', round(h * .08), f'stroke="{S["edge"]}" stroke-width="{h*.035:.1f}"')
def mix(a, b, t):
    A = [int(a[i:i + 2], 16) for i in (1, 3, 5)]; B = [int(b[i:i + 2], 16) for i in (1, 3, 5)]; return '#%02x%02x%02x' % tuple(round(p + (q - p) * t) for p, q in zip(A, B))
def frame(x, y, w, h, S, fill):
    r = min(w, h) * .13; c = lambda q, col, wd: f'<path d="M{x+q+r:.1f} {y+q:.1f}H{x+w-q-r:.1f}Q{x+w-q-r:.1f} {y+q+r:.1f} {x+w-q:.1f} {y+q+r:.1f}V{y+h-q-r:.1f}Q{x+w-q-r:.1f} {y+h-q-r:.1f} {x+w-q-r:.1f} {y+h-q:.1f}H{x+q+r:.1f}Q{x+q+r:.1f} {y+h-q-r:.1f} {x+q:.1f} {y+h-q-r:.1f}V{y+q+r:.1f}Q{x+q+r:.1f} {y+q+r:.1f} {x+q+r:.1f} {y+q:.1f}Z" fill="{col}" stroke="{S["edge"]}" stroke-width="{wd}"/>'
    return c(5, fill, 4.5) + c(13, 'none', 1.6)
def bunch(x, y, s, S, c):
    o = ''
    for a in (-120, -60, 0, 60, 120, 180): o += at(x, y, leaf(s * 1.28, S, 1 if a > 0 else -1), a + 30)
    for a in (90, 210, 330): o += at(x + s * .62 * math.cos(math.radians(a)), y + s * .62 * math.sin(math.radians(a)), rose(s * .42, S['pet3'], 6))
    return o + at(x, y, rose(s * .80, c, 9))
def fan(x, y, L, S, angs=(-50, -25, 25, 50, 0), box=None):
    o = ''.join(at(x, y, feather(L * (1 if a == 0 else .90 + .0 * a), S), a) for a in angs)
    if not box: return o
    bx, by, w, h = box; i = f'f{int(x)}_{int(y)}'; return f'<clipPath id="{i}"><rect x="{bx+15}" y="{by+15}" width="{w-30}" height="{h-30}" rx="8"/></clipPath><g clip-path="url(#{i})">{o}</g>'
def vine(x, y, w, h, S, flip=1):
    """corner scroll"""
    o = f'<path d="M0 0C{w*.5:.1f} 0 {w*.9:.1f} {-h*.2:.1f} {w*.8:.1f} {-h*.6:.1f}C{w*.7:.1f} {-h*.9:.1f} {w*.4:.1f} {-h*.7:.1f} {w*.55:.1f} {-h*.45:.1f}" stroke="{S["edge"]}" stroke-width="{w*.05:.1f}" fill="none" stroke-linecap="round"/>'
    for t, a in ((.3, 40), (.55, 110), (.7, 10)): o += at(w * t, -h * .08 * (t * 4 - 1), leaf(w * .26, S), a)
    return f'<g transform="translate({x:.1f} {y:.1f}) scale({flip} 1)">{o}</g>'

def sheet(S):
    o = rect(0, 0, N, N, S['side'])
    # ---- side: ten bays of 200 px, ribs on the bay lines
    x, y, w, h = RECT['side']; o += rect(x - 24, y - 16, w + 48, h + 28, S['side'])
    o += hborder(x, y, w, 46, S, 1)
    for i in range(10):
        bx = x + 200 * i; up = (bx + 20, y + 60, 160, 258); lo = (bx + 20, y + 372, 160, 160)
        o += frame(*up, S, S['panel'] if i % 2 else S['panel2']); k = i % 5
        cx = bx + 100; cy = up[1] + up[3] / 2
        if k in (0, 4): o += fan(cx, up[1] + up[3] - 26, 196, S, (-24, 24, -12, 12, 0), up) + at(cx, up[1] + up[3] - 34, marigold(26))
        elif k == 1 or k == 3: o += bunch(cx, cy, 66, S, S['pet'] if k == 1 else S['pet2']) + ''.join(at(cx, cy + s * 98, marigold(20), 0 if s < 0 else 180) for s in (-1, 1))
        else: o += scene(bx + 32, up[1] + 40, 136, 178, S, i)
        if k == 2:
            for s in (0, 1): o += at(cx, up[1] + (24 if not s else up[3] - 22), star(13, S['edge'], S['cream'], 6))
        o += frame(*lo, S, S['panel2'] if i % 2 else S['panel']) + at(cx, lo[1] + 80, star(58, S['edge'], mix(S['edge'], '#7a4a10', .45), 8)) + at(cx, lo[1] + 80, rose(31, S['pet'] if i % 2 else S['pet2'], 8))
        for a, b in ((-1, -1), (1, -1), (-1, 1), (1, 1)): o += at(cx + a * 52, lo[1] + 80 + b * 52, star(9, S['cream'], S['edge'], 4, .4))
    o += hborder(x, y + 326, w, 38, S, 0) + hborder(x, y + 540, w, 60, S, 2)
    for i in range(11): o += rect(x + 200 * i - 9, y + 46, 18, 494, S['rail']) + ''.join(rect(x + 200 * i - 9, y + 46 + 38 * j, 18, 19, S['edge']) for j in range(13))
    # ---- front of the cab, below the windscreen. Its middle carries the grille
    x, y, w, h = RECT['front']; o += rect(x - 14, y - 14, w + 28, h + 28, S['cab'])
    o += hborder(x, y + 6, w, 34, S, 0) + rect(x, y + h - 26, w, 26, S['cab2'])
    for s in (-1, 1):
        cx = x + w / 2 + s * 290
        o += f'<path d="M{cx-s*110:.1f} {y+56}H{cx+s*122:.1f}V{y+h-40}H{cx-s*110:.1f}Q{cx-s*60:.1f} {y+h/2:.1f} {cx-s*110:.1f} {y+56}Z" fill="{S["cab2"]}" stroke="{S["edge"]}" stroke-width="5"/>'
        o += at(cx, y + 226, ''.join(f'<path d="{petal(86, 20)}" fill="{S["edge"] if q%2 else S["cream"]}" stroke="{S["rail"]}" stroke-width="2" transform="rotate({q*18})"/>' for q in range(20))) + f'<circle cx="{cx}" cy="{y+226}" r="62" fill="{S["cream"]}"/>'
        o += at(cx, y + 96, marigold(38)) + vine(cx + 8, y + 122, 70, 54, S) + vine(cx - 8, y + 122, 70, 54, S, -1) + at(cx, y + 338, rose(22, S['pet3'], 8)) + vine(cx + 20, y + 352, 60, 34, S) + vine(cx - 20, y + 352, 60, 34, S, -1)
    # ---- tail gate
    x, y, w, h = RECT['tail']; o += rect(x - 12, y - 12, w + 24, h + 24, S['side']) + hborder(x, y, w, 46, S, 1) + hborder(x, y + 540, w, 60, S, 2)
    for i, (a, b) in enumerate(((18, 270), (300, 271), (583, 270))):
        o += frame(x + a, y + 60, b, 258, S, S['panel2'] if i != 1 else S['panel'])
        if i == 1: o += scene(x + a + 24, y + 86, b - 48, 206, S, 77)
        else: o += fan(x + a + b / 2, y + 296, 205, S, (-48, -32, 48, 32, -16, 16, 0), (x + a, y + 60, b, 258)) + at(x + a + b / 2, y + 290, marigold(34))
        o += frame(x + a, y + 372, b, 160, S, S['panel']) + bunch(x + a + b / 2, y + 452, 46, S, S['pet'])
        for s in (-1, 1): o += at(x + a + b / 2 + s * 92, y + 452, star(26, S['edge'], S['cream'], 8))
    o += hborder(x, y + 326, w, 38, S, 0)
    for a in (0, 294, 577, w): o += rect(x + a - 9, y + 46, 18, 494, S['rail']) + ''.join(rect(x + a - 9, y + 46 + 38 * j, 18, 19, S['edge']) for j in range(13))
    # ---- side of the cab: y 1.95 (left) to 3.62 (right), 360 px a metre
    x, y, w, h = RECT['cab']; o += rect(x - 16, y - 12, w + 28, h + 24, S['cab']); o += hborder(x, y + 312, w, 36, S, 0) + hborder(x, y, w, 24, S, 0)
    o += f'<path d="M{x} {y+470}H{x+w}V{y+h}H{x}Z" fill="{S["cab2"]}"/>' + rect(x, y + 466, w, 7, S['edge']) + rect(x, y + 480, w, 2.5, S['edge'])
    o += at(x + 55, y + 440, feather(84, S), -14) + at(x + 85, y + 440, feather(84, S), 14) + at(x + 70, y + 432, rose(20, S['pet2'], 8))
    o += bunch(x + 545, y + 408, 26, S, S['pet']) + vine(x + 420, y + 560, 80, 60, S) + vine(x + 412, y + 560, 80, 60, S, -1) + at(x + 416, y + 566, rose(24, S['pet'], 8))
    o += at(x + 74, y + 566, star(34, S['edge'], S['cream'], 8)) + at(x + 74, y + 566, rose(17, S['pet3'], 6))
    # ---- crown board
    x, y, w, h = RECT['crown']; o += rect(x - 12, y - 11, w + 26, h + 22, S['cab2']); o += rect(x, y, w, h, S['side'])
    for s in (-1, 1):
        cx = x + w / 2; o += fan(cx + s * 352, y + 196, 128, S, (-44, -22, 22, 44, 0)) + at(cx + s * 352, y + 194, marigold(24))
        o += bunch(cx + s * 60, y + 42, 24, S, S['pet']) + bunch(cx + s * 175, y + 58, 20, S, S['pet3'])
    o += bunch(x + w / 2, y + 40, 32, S, S['pet2']) + hborder(x, y + h - 18, w, 18, S, 0)
    # ---- bumper: broad slanted bands, eased in the middle for the plate
    x, y, w, h = RECT['bumper']; o += rect(x - 12, y - 10, w + 24, h + 20, S['cream']) + f'<clipPath id="bp"><rect x="{x-12}" y="{y-10}" width="{w+24}" height="{h+20}"/></clipPath><g clip-path="url(#bp)">'
    for i in range(-2, 13):
        for s in (-1, 1): cx = x + w / 2 + s * (150 + 58 * i); o += f'<path d="M{cx:.1f} {y-10}h{s*29}l{s*70} {h+20}h{-s*29}Z" fill="{S["rail"] if i%2 else S["blue"]}"/>'
    o += '</g>' + rect(x + w / 2 - 170, y - 10, 340, h + 20, S['cab2']) + rect(x + w / 2 - 172, y - 10, 5, h + 20, S['edge']) + rect(x + w / 2 + 167, y - 10, 5, h + 20, S['edge'])
    # ---- visor
    x, y, w, h = RECT['visor']; o += rect(x - 10, y - 10, w + 20, h + 20, S['cab2']) + hborder(x, y + h - 44, w, 44, S, 1) + ''.join(at(x + w * (i + .5) / 9, y + 26, rose(17, S['pet'] if i % 2 else S['pet3'], 7)) for i in range(9))
    # ---- plain cab colour, roundel for the hubs, boxes, cream
    x, y, w, h = RECT['plain']; o += rect(x - 8, y - 8, w + 16, h + 16, S['cab'])
    x, y, w, h = RECT['hub']; c = (x + w / 2, y + h / 2); o += rect(x - 6, y - 6, w + 12, h + 12, S['rail'])
    for r, col in ((125, S['rail']), (108, S['edge']), (96, S['blue']), (80, S['cream']), (70, S['cab2'])): o += f'<circle cx="{c[0]}" cy="{c[1]}" r="{r}" fill="{col}"/>'
    o += at(*c, star(68, S['edge'], S['cream'], 10, .5)) + at(*c, rose(30, S['pet'], 8))
    x, y, w, h = RECT['box']; o += rect(x - 6, y - 8, w + 6, h + 16, S['rail']) + frame(x + 6, y + 6, w - 12, h - 12, S, S['panel']) + bunch(x + w / 2, y + h / 2, 62, S, S['pet']) + ''.join(at(x + w / 2 + s * 150, y + h - 34, fan(0, 0, 170, S, (-26, 26, 0))) for s in (-1, 1))
    x, y, w, h = RECT['cream']; o += rect(x - 6, y - 6, w + 6, h + 12, S['cream'])
    x, y, w, h = RECT['trim']; cols = dict(border1=S['rail'], border2=S['edge'], main=S['side'], accent=S['cab2'], cream=S['cream'], dark='#22211f', wood='#7a5836', bed=S['bed'])
    o += rect(x - 24, y - 14, w + 36, h + 28, S['rail'])
    for i, t in enumerate(TRIMS): o += rect(x - 24, y + 28 * i, w + 36, 28, cols[t])
    # ---- far model: small swatches of what the livery does not hold
    x, y, w, h = RECT['far']; o += rect(x - 12, y - 12, w + 36, h + 36, '#2b2a28')
    c = (x + 112, y + 112)
    for r, col in ((112, '#24211f'), (60, '#8d877b'), (50, '#575249'), (44, '#7d766a'), (24, '#7c2a1e'), (12, '#8f3524')): o += f'<circle cx="{c[0]}" cy="{c[1]}" r="{r}" fill="{col}"/>'
    for i in range(8): a = i * math.pi / 4; o += f'<circle cx="{c[0]+36*math.cos(a):.1f}" cy="{c[1]+36*math.sin(a):.1f}" r="3.2" fill="#4a2a20"/>'
    for i, col in enumerate(('#1d1c1b', '#33302c', '#1b2226', '#4c5c4f', '#6f6b62', '#e9b61c')): o += rect(x + 240 + 120 * i, y, 118, h, col)
    return f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{N}" height="{N}" viewBox="0 0 {N} {N}">{o}</svg>'

def relief():
    """height of the sheet in grey: 50 % is flat, plank joints dark, rivets light"""
    o = rect(0, 0, N, N, '#808080')
    def seams(x, y, w, h, n):
        q = ''
        for i in range(1, n): q += rect(x, y + h * i / n - 1.8, w, 3.6, '#404040') + rect(x, y + h * i / n + 1.8, w, 1.6, '#959595')
        return q
    x, y, w, h = RECT['side']; o += seams(x, y, w, h, 8)
    for i in range(11):
        for j in range(16): o += f'<circle cx="{x+200*i}" cy="{y+20+38*j}" r="4.2" fill="#d0d0d0"/>'
    x, y, w, h = RECT['tail']; o += seams(x, y, w, h, 8)
    for a in (0, 294, 577, w):
        for j in range(16): o += f'<circle cx="{x+a}" cy="{y+20+38*j}" r="4.2" fill="#d0d0d0"/>'
    x, y, w, h = RECT['front']; 
    for i in range(22): o += f'<circle cx="{x+20+i*37.5}" cy="{y+h-13}" r="3.4" fill="#c8c8c8"/><circle cx="{x+20+i*37.5}" cy="{y+48}" r="3" fill="#c4c4c4"/>'
    x, y, w, h = RECT['cab']
    for i in range(16): o += f'<circle cx="{x+20+i*37.5}" cy="{y+356}" r="3" fill="#c4c4c4"/>'
    x, y, w, h = RECT['crown']
    for i in range(20): o += f'<circle cx="{x+20+i*42.6}" cy="{y+h-24}" r="3" fill="#c8c8c8"/>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{N}" height="{N}" viewBox="0 0 {N} {N}">{o}</svg>'

# ---- lettering panels: x, y, w, h in a 1024 x 1024 sheet, size in metres
SIGN = {'Sign_Side_R': (12, 12, 1000, 155, 2.20, .341), 'Sign_Side_L': (12, 179, 1000, 155, 2.20, .341), 'Sign_Crown': (12, 346, 1000, 140, 1.50, .21),
        'Sign_Tail_Upper': (12, 498, 760, 152, 1.50, .30), 'Sign_Tail_Lower': (12, 662, 600, 120, 1.10, .22),
        'Sign_Door_R': (12, 794, 330, 165, .56, .28), 'Sign_Door_L': (354, 794, 330, 165, .56, .28),
        'Plate_Front': (696, 794, 316, 76, .50, .12), 'Plate_Rear': (784, 498, 228, 134, .34, .20)}
def signs():
    o = rect(0, 0, 1024, 1024, '#8f1d17')
    for k, (x, y, w, h, *_) in SIGN.items():
        if k.startswith('Plate'): o += rect(x - 4, y - 4, w + 8, h + 8, '#151515') + rect(x + 2, y + 2, w - 4, h - 4, '#e7b31a', 6)
        else:
            c = {'Sign_Crown': '#f0ddb0', 'Sign_Tail_Upper': '#e9c13a'}.get(k, '#8f1d17'); e = '#8f1d17' if c != '#8f1d17' else '#efc64c'
            o += rect(x - 5, y - 5, w + 10, h + 10, e) + rect(x + 5, y + 5, w - 10, h - 10, c, 8) + rect(x + 11, y + 11, w - 22, h - 22, 'none', 7, f'stroke="{e}" stroke-width="2.5"')
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">{o}</svg>'

if __name__ == '__main__':
    os.makedirs(CACHE, exist_ok=True)
    for n, s in (('lorry_a', sheet(SCHEMES['a'])), ('lorry_b', sheet(SCHEMES['b'])), ('lorry_h', relief()), ('lorry_sign', signs())):
        p = os.path.join(CACHE, n); open(p + '.svg', 'w').write(s); subprocess.run(['sips', '-s', 'format', 'png', p + '.svg', '--out', p + '.png'], check=True, stdout=subprocess.DEVNULL)
    json.dump({'sheet': [1024, 1024], 'panels': {k: dict(x=v[0], y=v[1], w=v[2], h=v[3], metres=[v[4], v[5]]) for k, v in SIGN.items()}}, open(os.path.join(CACHE, 'lorry_sign_layout.json'), 'w'), indent=1)
