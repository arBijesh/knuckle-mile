"""Small Indian road vehicles for Knuckle Mile: family hatchback, old rounded saloon (taxi and private), mini goods truck.
Own designs. Blender +Y = forward = Godot -Z, +X = right, metres.
  blender -b -P veh_small.py -- <hatch|saloon|mini> <lod 0|1|2> <build|color|orm|normal|export> [size]
build saves work/<kind>_lod<n>.blend, each bake continues from it, export writes assets/models/traffic/<name>*.glb.
All paint is baked white with its share in the red channel of the "orm" picture: the game colours it (small_cars.gd).
The bodies are drawn from three surfaces, all cut by outlines given in metres:
  Plan  walls: a rounded plan curve at every height       Deck  what closes them on top: bonnet, boot, roof
The shapes themselves are in veh_small_<kind>.py."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.dont_write_bytecode = True
from kmlib import *
import kmlib, time, json
A = sys.argv[sys.argv.index('--') + 1:]; KIND = A[0]; LOD = int(A[1]); STEP = A[2]
NAME = {'hatch': 'hatch_small', 'saloon': 'saloon_old', 'mini': 'truck_mini'}[KIND] + ('', '_lod1', '_lod2')[LOD]
WORK = os.path.join(ROOT, 'build', 'small_cars'); os.makedirs(WORK, exist_ok=True); open(WORK + '/.gdignore', 'a').close(); T0 = time.time()
RES = int(A[3]) if len(A) > 3 else (2048, 1024, 512)[LOD]; BLEND = f'{WORK}/{KIND}_lod{LOD}.blend'
log = lambda *a: print('SMALL', KIND, LOD, round(time.time() - T0, 1), *a, flush=True)
Q = (1, .5, .28)[LOD]
def q(n, lo=2): return max(lo, int(round(n * Q)))
WC = V((0, 12., 0))                           # the wheel is made and baked away from the body

# ================================================================== surfaces
S = {'paint': ((.93, .93, .93), 0, .30, 'paint'), 'gap': ((.006, .006, .006), 0, .9, 'flat'), 'black': ((.024, .024, .026), 0, .38, 'enamel'), 'bumper': ((.034, .034, .036), 0, .62, 'plastic'),
     'plastic': ((.030, .030, .032), 0, .52, 'plastic'), 'rubber': ((.024, .023, .023), 0, .72, 'rubber'), 'chrome': ((.76, .76, .77), 1, .11, 'chrome'), 'bowl': ((.80, .81, .82), 1, .09, 'flat'),
     'steel': ((.44, .44, .43), .7, .40, 'enamel'), 'metal_dark': ((.085, .080, .076), .5, .62, 'cast'), 'under': ((.026, .025, .024), 0, .88, 'cast'), 'tyre': ((.024, .023, .023), 0, .86, 'tyre'),
     'liner': ((.30, .285, .25), 0, .85, 'cloth'), 'card': ((.17, .15, .125), 0, .6, 'vinyl'), 'seat': ((.145, .120, .095), 0, .60, 'vinyl'), 'seat2': ((.42, .39, .33), 0, .8, 'cloth'), 'dash': ((.060, .057, .054), 0, .6, 'vinyl'),
     'shirt': ((.50, .56, .62), 0, .88, 'wear'), 'khaki': ((.36, .25, .115), 0, .88, 'wear'), 'trouser': ((.055, .060, .075), 0, .9, 'wear'), 'skin': ((.185, .085, .045), 0, .52, 'skin'), 'hair': ((.010, .009, .009), 0, .42, 'hair'),
     'mirror': ((.80, .82, .84), 1, .03, 'flat'), 'plate': ((.10, .10, .10), .2, .6, 'cast'), 'exhaust': ((.17, .115, .080), .55, .72, 'cast'), 'bed': ((.30, .29, .28), .55, .55, 'worn'),
     'jute': ((.42, .30, .16), 0, .95, 'jute'), 'mesh_g': ((.17, .21, .085), 0, .8, 'jute'), 'net': ((.27, .045, .035), 0, .8, 'jute'), 'green': ((.09, .20, .035), 0, .75, 'veg'), 'tomato': ((.52, .035, .014), 0, .35, 'veg'), 'crate_b': ((.018, .075, .30), 0, .5, 'crate'),
     'crate_r': ((.42, .030, .020), 0, .5, 'crate'), 'crate_g': ((.020, .20, .070), 0, .5, 'crate'), 'can': ((.13, .36, .58), 0, .16, 'can'), 'cap': ((.70, .72, .74), 0, .4, 'plastic'), 'pvc': ((.52, .53, .52), 0, .42, 'plastic'),
     'hole': ((.008, .008, .008), 0, .9, 'flat'), 'rope': ((.40, .32, .18), 0, .95, 'cloth'), 'flag': ((.50, .02, .015), 0, .9, 'cloth'),
     'glass': ((.012, .015, .016), 0, .05, 'flat'), 'light_head': None, 'light_brake': None, 'light_signal': ((.70, .19, .010), 0, .12, 'flat')}
FLAT = {'glass': ('Glass', (.014, .022, .020), 0, .03, .42), 'light_head': ('Lens', (.86, .90, .94), 0, .03, .20), 'light_brake': ('Lens_Red', (.46, .006, .006), 0, .08, 1), 'light_signal': ('Lamp_Amber', (.80, .22, .006), 0, .10, 1)}
KEEP = {0: set(FLAT), 1: set(FLAT), 2: {'light_head', 'light_brake'}}[LOD]      # 5, 5 and 3 materials with the baked one

class G:                                      # tiny node helper
    def __init__(s, nt): s.nt = nt; s.L = nt.links
    def n(s, t, inp=None, **k):
        x = s.nt.nodes.new(t); [setattr(x, a, v) for a, v in k.items()]
        for i, v in (inp or {}).items(): s.put(v, x.inputs[i])
        return x
    def put(s, v, sock):
        if isinstance(v, bpy.types.NodeSocket): s.L.new(v, sock)
        elif isinstance(v, tuple) and len(v) == 3 and sock.type == 'RGBA': sock.default_value = (*v, 1)
        else: sock.default_value = v
    def m(s, op, *a):
        x = s.nt.nodes.new('ShaderNodeMath'); x.operation = op
        for i, v in enumerate(a): s.put(v, x.inputs[i])
        return x.outputs[0]
    def mix(s, f, a, b):
        x = s.nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.clamp_factor = True; s.put(f, x.inputs[0]); s.put(a, x.inputs[6]); s.put(b, x.inputs[7]); return x.outputs[2]
    def ss(s, v, a, b):
        x = s.nt.nodes.new('ShaderNodeMapRange'); x.interpolation_type = 'SMOOTHSTEP'; s.put(v, x.inputs[0]); s.put(a, x.inputs[1]); s.put(b, x.inputs[2]); return x.outputs[0]
    def noise(s, vec, sc, det=3., rough=.55): return s.n('ShaderNodeTexNoise', {'Vector': vec, 'Scale': sc, 'Detail': det, 'Roughness': rough}).outputs[0]
    def scale(s, vec, k): return s.n('ShaderNodeVectorMath', {0: vec, 1: k}, operation='MULTIPLY').outputs[0]

def mymat(name):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); MATS[name] = m; m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
    if name in KEEP:
        nm, c, me, ro, al = FLAT[name]; b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Metallic'].default_value = me; b.inputs['Roughness'].default_value = ro; b.inputs['Alpha'].default_value = al
        m['final'] = nm
        if al < 1: m.surface_render_method = 'BLENDED'
        m.use_backface_culling = nm != 'Glass'; return m
    col, metal, rough, kind = S[name]; m['final'] = 'Coat'; m.use_backface_culling = True; m['base'] = col
    g = G(nt); geo = g.n('ShaderNodeNewGeometry'); P = geo.outputs['Position']; sx = g.n('ShaderNodeSeparateXYZ', {0: P}); X, Y, z = sx.outputs; nz = g.n('ShaderNodeSeparateXYZ', {0: geo.outputs['Normal']}).outputs[2]
    n1 = g.noise(P, 3.0, 4.); n2 = g.noise(P, 17., 5., .65); n3 = g.noise(P, 90., 3., .6); streak = g.noise(g.scale(P, (34., 34., 1.6)), 1., 3.)
    ao = g.n('ShaderNodeAmbientOcclusion', {'Distance': .14}, samples=6).outputs['AO']
    C, Rg, Me, M = g.n('ShaderNodeRGB', name='BASE').outputs[0], g.m('ADD', rough, g.m('MULTIPLY', g.m('SUBTRACT', n2, .5), .14)), metal, None; nt.nodes['BASE'].outputs[0].default_value = (*col, 1); H = g.m('MULTIPLY', n3, .00003); wear = 0.; dusty = .5 if name == 'steel' else 1.
    if kind != 'paint' and kind != 'flat': C = g.mix(g.m('MULTIPLY', g.m('SUBTRACT', n1, .35), .55), col, tuple(x * .70 for x in col))
    low = g.ss(z, .85, .22); up = g.m('MULTIPLY', g.ss(nz, .55, .98), .10 if kind == 'paint' else .40)
    if kind == 'paint':
        M = 1.; H = g.m('ADD', g.m('MULTIPLY', n2, .00006), g.m('MULTIPLY', n1, .0005)); Rg = g.m('ADD', rough, g.m('MULTIPLY', g.m('SUBTRACT', n2, .5), .10)); wear = 1.; dusty = .30
        scr = g.noise(g.scale(P, (9., 5., 150.)), 1., 2.); scr = g.m('MULTIPLY', g.m('MULTIPLY', g.ss(scr, .70, .76), g.ss(n1, .54, .64)), g.ss(z, 1.0, .8))
        C = g.mix(g.m('MULTIPLY', scr, .35), C, (.55, .52, .48)); M = g.m('SUBTRACT', M, g.m('MULTIPLY', scr, .35)); Rg = g.m('ADD', Rg, g.m('MULTIPLY', scr, .25))
        st = g.m('MULTIPLY', g.m('MULTIPLY', g.ss(streak, .56, .76), g.ss(z, .9, .45)), .13); C = g.mix(st, C, (.23, .16, .09)); M = g.m('MULTIPLY', M, g.m('SUBTRACT', 1., st)); Rg = g.m('ADD', Rg, g.m('MULTIPLY', st, .5))
    elif kind == 'cloth':
        w = g.m('ADD', g.m('SINE', g.m('MULTIPLY', g.m('ADD', X, z), 1300.)), g.m('SINE', g.m('MULTIPLY', Y, 1300.))); H = g.m('ADD', g.m('MULTIPLY', w, .00008), g.m('MULTIPLY', n2, .002)); dusty = .3
    elif kind == 'vinyl':
        v = g.n('ShaderNodeTexVoronoi', {'Vector': P, 'Scale': 380.}, feature='DISTANCE_TO_EDGE').outputs[0]; H = g.m('ADD', g.m('MULTIPLY', g.m('MINIMUM', v, .2), .0008), g.m('MULTIPLY', n2, .0015)); dusty = .25
    elif kind == 'wear':
        cr = g.noise(P, 9., 2., .5); H = g.m('ADD', g.m('MULTIPLY', cr, .020), g.m('MULTIPLY', n2, .004)); C = g.mix(g.ss(cr, .60, .36), C, tuple(x * .55 for x in col)); dusty = .1
    elif kind in ('skin', 'hair'):
        H = g.m('MULTIPLY', g.noise(P, 260. if kind == 'skin' else 120., 2.), .0006); dusty = 0.
        if kind == 'skin':                    # eyes and jaw shadow, by place on the head
            hx, hy, hz = HEAD; X_ = g.m('SUBTRACT', X, hx); ex = g.m('SUBTRACT', g.m('ABSOLUTE', X_), .031); ez = g.m('SUBTRACT', z, hz + .018); front = g.ss(Y, hy + .06, hy + .07)
            d = g.m('SQRT', g.m('ADD', g.m('POWER', g.m('MULTIPLY', ex, .62), 2.), g.m('POWER', ez, 2.))); C = g.mix(g.m('MULTIPLY', g.m('LESS_THAN', d, .0064), front), C, (.27, .235, .205))
            d2 = g.m('SQRT', g.m('ADD', g.m('POWER', ex, 2.), g.m('POWER', ez, 2.))); C = g.mix(g.m('MULTIPLY', g.m('LESS_THAN', d2, .0056), front), C, (.010, .006, .004))
            be = g.m('MULTIPLY', g.m('MULTIPLY', g.ss(z, hz - .045, hz - .065), g.ss(z, hz - .125, hz - .11)), g.ss(Y, hy + .0, hy + .04)); C = g.mix(g.m('MULTIPLY', be, .45), C, (.05, .030, .022))
    elif kind == 'tyre':
        dy = g.m('SUBTRACT', Y, WC.y); dz = g.m('SUBTRACT', z, WC.z); an = g.m('ARCTAN2', dz, dy); r = g.m('SQRT', g.m('ADD', g.m('MULTIPLY', dy, dy), g.m('MULTIPLY', dz, dz))); ax = g.m('ABSOLUTE', X); rep = 64 / (2 * PI)
        zig = g.m('MULTIPLY', g.m('PINGPONG', g.m('MULTIPLY', an, rep), .5), .008); gr = None
        for c in (.010, .036): w = g.ss(g.m('ABSOLUTE', g.m('SUBTRACT', ax, g.m('ADD', c, zig))), .0042, .0026); gr = w if gr is None else g.m('MAXIMUM', gr, w)
        sl = g.m('MULTIPLY', g.ss(g.m('PINGPONG', g.m('ADD', g.m('MULTIPLY', an, rep), g.m('MULTIPLY', ax, 9.)), .5), .13, .06), g.ss(ax, .046, .050)); tr = g.ss(r, WR * .925, WR * .955); gr = g.m('MULTIPLY', g.m('MAXIMUM', gr, sl), tr)
        H = g.m('ADD', g.m('MULTIPLY', gr, -.006), g.m('MULTIPLY', g.ss(g.m('PINGPONG', g.m('MULTIPLY', r, 60.), .5), .06, .02), .0010)); C = g.mix(gr, C, (.006, .006, .006)); C = g.mix(g.m('MULTIPLY', g.m('SUBTRACT', 1., gr), g.m('MULTIPLY', tr, .5)), C, (.060, .055, .048))
        dusty = .45; low = 1.
    elif kind == 'worn':                      # load bed: paint scraped down to steel along the length
        sc = g.noise(g.scale(P, (60., 2.5, 60.)), 1., 3.); C = g.mix(g.ss(sc, .45, .62), C, (.13, .075, .045)); C = g.mix(g.ss(sc, .60, .70), C, (.40, .39, .38)); Rg = g.m('ADD', Rg, g.m('MULTIPLY', n1, .2)); dusty = .7; low = .5
    elif kind == 'jute':
        w = g.m('MULTIPLY', g.m('SINE', g.m('MULTIPLY', g.m('ADD', X, Y), 620.)), g.m('SINE', g.m('MULTIPLY', g.m('ADD', z, g.m('MULTIPLY', Y, .4)), 620.))); H = g.m('ADD', g.m('MULTIPLY', w, .0012), g.m('MULTIPLY', g.noise(P, 11., 3.), .030)); C = g.mix(g.ss(w, .1, .7), C, tuple(x * .45 for x in col)); dusty = .2
    elif kind == 'veg':
        v = g.n('ShaderNodeTexVoronoi', {'Vector': P, 'Scale': 15.}); C = g.mix(g.m('MULTIPLY', v.outputs['Distance'], 1.0), C, tuple(x * .25 for x in col)); hue = g.n('ShaderNodeSeparateColor', {0: v.outputs['Color']}).outputs[0]; C = g.mix(g.m('MULTIPLY', hue, .5), C, (min(1, col[0] * 1.6), col[1] * 1.8, col[2])); H = g.m('MULTIPLY', v.outputs['Distance'], -.05); dusty = 0.
    elif kind == 'crate':                     # moulded slots all round
        sl = g.m('MULTIPLY', g.ss(g.m('PINGPONG', g.m('MULTIPLY', g.m('ADD', X, Y), 14.), .5), .20, .24), g.ss(g.m('PINGPONG', g.m('MULTIPLY', z, 11.), .5), .16, .20)); sl = g.m('MULTIPLY', sl, g.m('SUBTRACT', 1., g.ss(nz, .5, .9)))
        C = g.mix(g.m('MULTIPLY', sl, .82), C, (.012, .012, .012)); H = g.m('MULTIPLY', sl, -.004); dusty = .3
    elif kind == 'can':
        C = g.mix(g.ss(z, 1.18, .72), C, tuple(x * .45 for x in col)); dusty = .1
    elif kind == 'cast': H = g.m('MULTIPLY', n3, .0006); dusty = 1.1
    elif kind == 'chrome': dusty = .2; rust = g.m('MULTIPLY', g.ss(n2, .66, .76), .30); C = g.mix(rust, C, (.17, .08, .035)); Rg = g.m('ADD', Rg, rust)
    elif kind == 'flat': dusty = 0.; Rg = rough
    if wear:                                  # stone chips along edges
        bev = g.n('ShaderNodeBevel', {'Radius': .004}, samples=4).outputs[0]; edge = g.m('SUBTRACT', 1., g.n('ShaderNodeVectorMath', {0: bev, 1: geo.outputs['Normal']}, operation='DOT_PRODUCT').outputs['Value'])
        ch = g.m('MULTIPLY', g.m('MULTIPLY', g.ss(edge, .05, .14), g.ss(z, 1.0, .6)), g.ss(g.m('ADD', g.m('MULTIPLY', n2, .6), g.m('MULTIPLY', n3, .4)), .56, .64)); C = g.mix(ch, C, (.16, .080, .042)); M = g.m('MULTIPLY', M, g.m('SUBTRACT', 1., ch)); Rg = g.m('ADD', Rg, g.m('MULTIPLY', ch, .35))
    if kind != 'flat':
        grime = g.m('MULTIPLY', g.ss(ao, .60, .12), .34 if kind == 'paint' else .58)
        if kind == 'paint': C = g.n('ShaderNodeVectorMath', {0: C, 'Scale': g.m('SUBTRACT', 1., grime)}, operation='SCALE').outputs[0]
        else: C = g.mix(grime, C, tuple(x * .16 + .005 for x in col))
        Rg = g.m('ADD', Rg, g.m('MULTIPLY', grime, .30))
    if dusty:
        du = g.m('MINIMUM', .85, g.m('MULTIPLY', g.m('MULTIPLY', g.m('ADD', g.m('MULTIPLY', low, .80), up), g.ss(g.m('ADD', g.m('MULTIPLY', n1, .55), g.m('MULTIPLY', n2, .55)), .28, .80)), .74 * dusty))
        C = g.mix(du, C, (.27, .195, .125)); Rg = g.m('ADD', Rg, g.m('MULTIPLY', du, .6)); Me = g.m('MULTIPLY', Me, g.m('SUBTRACT', 1., du)); M = g.m('MULTIPLY', M, g.m('SUBTRACT', 1., du)) if M is not None else None
    Rg = g.m('MINIMUM', .95, g.m('MAXIMUM', .04, Rg)); M = 0. if M is None else M
    g.put(C, b.inputs['Base Color']); g.put(Rg, b.inputs['Roughness']); g.put(Me, b.inputs['Metallic']); bp = g.n('ShaderNodeBump', {'Height': H, 'Distance': 1., 'Strength': 1.}); g.put(bp.outputs[0], b.inputs['Normal'])
    g.n('ShaderNodeEmission', name='EM'); g.n('NodeReroute', {0: C}, name='COL'); g.n('ShaderNodeCombineColor', {0: M, 1: Rg, 2: Me}, name='ORM'); return m
kmlib.mat = mymat

# ================================================================== shape helpers
def sm(a, b, x): t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def cv(xs, ys):
    if np.isscalar(ys): return lambda x: np.full(np.shape(x), float(ys))
    return lambda x: kmlib._interp(xs, ys, np.atleast_1d(x)).reshape(np.shape(x))
def keep(o, k=1e9): o['keep'] = k; return o
def grid(rows, m, lod=2, ref=(0, 0, .8), den=1., g='Body', smooth=42):
    o = loft(rows, m, g, lod, False, smooth, 'grid', False, False); me = o.data; c = V(ref)
    if sum((p.center - c).dot(p.normal) * p.area for p in me.polygons) < 0: me.flip_normals()
    o['den'] = den; return o
def box_(size, at, m, rot=None, lod=2, bev=.004, seg=1, den=1., g='Body'):
    o = box(size, at, rot, m, g, lod, bev if LOD < 2 else 0, seg if LOD == 0 else 1); o['den'] = den; return o
def pipe(pts, r, m='black', lod=2, n=5, seg=10, den=1., g='Body', **k):
    o = tube(pts, r, m, g, lod, n=q(n, 1 if len(pts) == 2 else 2), seg=q(seg, 4 if LOD == 2 else 5), **k); o['den'] = den; return o
def turn(prof, axis, at, m, seg=28, lod=2, den=1., g='Body', smooth=35): o = lathe(prof, axis, at, q(seg, 8), m, g, lod, smooth=smooth); o['den'] = den; return o
def plate_(outline, th, frame, m, holes=(), lod=1, bev=.002, den=1.): o = plate(outline, th, frame, holes, bev if LOD < 2 else 1e-4, 1 if LOD == 0 else 0, m, 'Body', lod); o['den'] = den; return o
Rx = lambda d: Matrix.Rotation(math.radians(d), 3, 'X')
def round_(P, r, n=6): return np.array([p[:2] for p in fillet(P, r, q(n, 2))])
def dense(P, step, closed=True):
    P = np.asarray(P, float); out = []
    for i in range(len(P) if closed else len(P) - 1):
        a, b = P[i], P[(i + 1) % len(P)]; n = max(1, int(math.ceil(np.linalg.norm(b - a) / step))); out += [a + (b - a) * k / n for k in range(n)]
    return np.array(out if closed else out + [P[-1]])

class Plan:
    """walls: (way round from the front, height) -> point. Way round is metres along the plan curve at height zref."""
    def __init__(s, W, F, R, yc, ef, er, zref, ext=None):
        s.W, s.F, s.R, s.yc, s.ef, s.er, s.ext = W, F, R, yc, ef, er, ext; t = np.linspace(0, 1, 12001); t = t ** 4 / (t ** 4 + (1 - t) ** 4) * PI / 2
        kx = np.concatenate([np.sin(t) ** (2 / ef), (np.cos(t) ** (2 / er))[1:]]); ky = np.concatenate([np.cos(t) ** (2 / ef), -(np.sin(t) ** (2 / er))[1:]])
        w, f, r = float(W(zref)), float(F(zref)), float(R(zref)); x = w * kx; y = np.where(ky > 0, (f - yc) * ky, (yc - r) * ky); s.qq = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(y)))]); s.kx, s.ky = kx, ky; s.Q = s.qq[-1]; s.half = 12001
        N = np.arctan2(np.maximum(kx, 1e-9) ** (ef - 1) / w, np.maximum(np.abs(ky), 1e-9) ** (ef - 1) / f); h = s.half - 1; N2 = np.arctan2(np.maximum(kx[h:], 1e-9) ** (er - 1) / w, np.maximum(-ky[h:], 1e-9) ** (er - 1) / (yc - r))
        s.cols = [] if er < 8 else [float(np.interp(-a, -N2, s.qq[h:])) for a in np.radians((78, 60, 45, 30, 12))]      # a sharp corner needs points of its own
    def raw(s, d):
        d = np.atleast_2d(d); u, z = d[:, 0], d[:, 1]; sg = np.where((u < 0) | (u > s.Q), -1., 1.); u = np.abs(u); u = np.where(u > s.Q, 2 * s.Q - u, u)
        kx = np.interp(u, s.qq, s.kx); ky = np.interp(u, s.qq, s.ky); W, F, R = s.W(z), s.F(z), s.R(z); L = np.where(ky > 0, F - s.yc, s.yc - R); e = np.where(ky > 0, s.ef, s.er)
        n = np.stack([kx ** (e - 1) / W, np.sign(ky) * np.abs(ky) ** (e - 1) / L], -1); n /= np.linalg.norm(n, axis=1)[:, None]; return np.stack([kx * W, s.yc + L * ky, z], -1), n, sg
    def __call__(s, d, off=0.):
        p, n, sg = s.raw(d); o = off + (s.ext(p[:, 0], p[:, 1], p[:, 2]) if s.ext else 0.); p[:, :2] += n * np.broadcast_to(o, len(p))[:, None]; p[:, 0] *= sg; return p
    def side(s, P):
        P = np.atleast_2d(P); y, z = P[:, 0], P[:, 1]; k = np.clip(np.where(y > s.yc, (y - s.yc) / (s.F(z) - s.yc), (y - s.yc) / (s.yc - s.R(z))), -1, 1); return np.stack([np.interp(-k, -s.ky, s.qq), z], -1)
    def front(s, P): P = np.atleast_2d(P); h = s.half; k = np.abs(P[:, 0]) / s.W(P[:, 1]); return np.stack([np.sign(P[:, 0]) * np.interp(np.clip(k, 0, 1), s.kx[:h], s.qq[:h]), P[:, 1]], -1)
    def back(s, P): P = np.atleast_2d(P); h = s.half; k = np.abs(P[:, 0]) / s.W(P[:, 1]); u = np.interp(np.clip(k, 0, 1), s.kx[h - 1:][::-1], s.qq[h - 1:][::-1]); return np.stack([np.where(P[:, 0] < 0, 2 * s.Q - u, u), P[:, 1]], -1)

class Deck:
    """the top: (x, y) stretched near the rim -> point. At the rim it is as steep as the walls it stands on."""
    def __init__(s, W, F, R, yc, ef, er, zs, H, n, add=None): s.W, s.F, s.R, s.yc, s.ef, s.er, s.zs, s.H, s.n, s.add = W, F, R, yc, ef, er, zs, H, n, add
    def m_(s, x, y): f = y > s.yc; e = np.where(f, s.ef, s.er); k = np.where(f, (y - s.yc) / (s.F - s.yc), (s.yc - y) / (s.yc - s.R)); return ((np.abs(x) / s.W) ** e + np.abs(k) ** e) ** (1 / e)
    def z(s, x, y): m = np.clip(s.m_(x, y), 0, 1); return s.zs(y) + s.H(y) * (1 - m ** s.n) ** (1 / s.n) + (s.add(x, y) * sm(1., .93, m) if s.add else 0.)
    def __call__(s, d, off=0.):
        d = np.atleast_2d(d); r = np.maximum(s.m_(d[:, 0], d[:, 1]), 1e-6); m = 1 - (1 - np.clip(r, 0, 1)) ** s.n; k = m / r; x, y = d[:, 0] * k, s.yc + (d[:, 1] - s.yc) * k; return np.stack([x, y, s.z(x, y) + off], -1)
    def at(s, P): P = np.atleast_2d(np.asarray(P, float)); m = np.clip(s.m_(P[:, 0], P[:, 1]), 1e-6, 1); k = (1 - (1 - m) ** (1 / s.n)) / m; return np.stack([P[:, 0] * k, s.yc + (P[:, 1] - s.yc) * k], -1)

def pip(P, poly):
    x, y = P[:, 0:1], P[:, 1:2]; a = poly; b = np.roll(poly, -1, 0); c = (a[:, 1] > y) != (b[:, 1] > y); dy = np.where(b[:, 1] == a[:, 1], 1e-12, b[:, 1] - a[:, 1]); return ((c & (x < (b[:, 0] - a[:, 0]) * (y - a[:, 1]) / dy + a[:, 0])).sum(1) % 2) == 1
def segd(P, lines):
    best = np.full(len(P), 1e9)
    for L in lines:
        a, b = L[:-1], L[1:]; ab = b - a; l2 = np.maximum((ab ** 2).sum(1), 1e-18); t = np.clip(((P[:, None] - a) * ab).sum(2) / l2, 0, 1); best = np.minimum(best, np.sqrt(((P[:, None] - a - t[..., None] * ab) ** 2).sum(2)).min(1))
    return best
def closed_(P): return np.vstack([P, P[:1]])
def normals(f, D, off=0.):
    e = 2e-3; u = f(D + (e, 0), off) - f(D - (e, 0), off); v = f(D + (0, e), off) - f(D - (0, e), off); n = np.cross(u, v); l = np.linalg.norm(n, axis=1); return n / np.maximum(l, 1e-15)[:, None]

def drape(f, outline, m, holes=(), lines=(), h=(.10, .055), off=0., lod=2, sym=True, inside=False, den=1., ref=None, name='panel', w=.0028, deep=.007, gapm='gap', bump=None, steps=True):
    """Cuts a panel out of a surface. outline, holes and lines (shut lines) are in the surface's own two numbers. sym: the other side too."""
    k = (1, 1.9, 4.2)[LOD] if steps else 1; hx, hz = h[0] * k, h[1] * k; sc = np.array((hz / hx, 1.)); outline = np.asarray(outline, float); holes = [np.asarray(x, float) for x in holes]; lines = [np.asarray(x, float) for x in lines] if LOD < 2 else []
    if LOD == 1: w, deep = w * 1.25, .009      # steep sides get a place of their own in the picture
    rails, mids = [], []
    for L in lines:
        t = np.gradient(L, axis=0); nn = np.stack([-t[:, 1], t[:, 0]], -1); nn /= np.linalg.norm(nn, axis=1)[:, None]; e = 1e-3; g = np.linalg.norm(f(L + nn * e) - f(L - nn * e), axis=1) / (2 * e); g2 = np.linalg.norm(t, axis=1); nn = nn * (w / np.maximum(g, .2))[:, None]
        rails.append(np.vstack([L + nn, (L - nn)[::-1]])); mids.append(L)
    vs, es = [], []
    def add(P, loop):
        a = len(vs); vs.extend(P * sc); n = len(P); es.extend((a + i, a + (i + 1) % n) for i in range(n if loop else n - 1))
    add(outline, True); [add(x, True) for x in holes]; [add(x, True) for x in rails]; [add(x, False) for x in mids]
    lo, hi = outline.min(0) * sc, outline.max(0) * sc; gx = np.arange(lo[0] + hz * .5, hi[0], hz); gy = np.arange(lo[1] + hz * .5, hi[1], hz * .866); X, Y = np.meshgrid(gx, gy); X = X + (np.arange(len(gy)) % 2)[:, None] * hz * .5; P = np.stack([X.ravel(), Y.ravel()], -1)
    P = P[pip(P / sc, outline)]; cons = [closed_(outline) * sc] + [closed_(x) * sc for x in holes] + [closed_(x) * sc for x in rails]; P = P[segd(P, cons) > hz * .52]
    if getattr(f, 'cols', None) and lod == 2 and LOD < 2:
        c = np.array(f.cols + [2 * f.Q - x for x in f.cols]); P = P[np.abs(P[:, :1] / sc[0] - c).min(1) > .016]; e = np.array([(x, y) for x in c for y in np.arange(outline[:, 1].min(), outline[:, 1].max(), hz * 1.2)]); e = e[pip(e, outline)] * sc; P = np.vstack([P, e[segd(e, cons) > hz * .3]])
    if rails: P = P[segd(P, [x * sc for x in mids]) > hz * .4]
    vs.extend(P); out = geometry.delaunay_2d_cdt([V(p) for p in vs], es, [], 0, 1e-7); D = np.array([tuple(p) for p in out[0]]) / sc; F = np.array([t for t in out[2] if len(t) == 3]); c = D[F].mean(1); ok = pip(c, outline)
    for x in holes: ok &= ~pip(c, x)
    F = F[ok]; mid = segd(D * sc, [x * sc for x in mids]) < 1e-6 if mids else np.zeros(len(D), bool)
    if mids:                                  # ends of the lines stay level with the panel's edge
        inr = np.zeros(len(D), bool)
        for r in rails: inr |= pip(D, r)
        ga = mid[F].any(1); c = D[F].mean(1); inside_r = np.zeros(len(F), bool)
        for r in rails: inside_r |= pip(c, r)
        ga &= inside_r
    else: ga = np.zeros(len(F), bool)
    P = f(D, off); N = normals(f, D, off)
    c0 = np.array(ref if ref is not None else (0, 0, .7)); Pc = P[F].mean(1); fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); 
    if ((Pc - c0) * N[F].mean(1)).sum() < 0: N = -N
    flip = (fn * N[F].mean(1)).sum(1) < 0; F[flip] = F[flip][:, ::-1]
    if bump is not None: P = P + N * bump(P)[:, None]
    if deep: P = P - N * (deep * mid)[:, None]
    if inside: N = -N; F = F[:, ::-1]
    use = np.unique(F); mp = np.full(len(P), -1); mp[use] = np.arange(len(use)); F = mp[F]; P, N = P[use], N[use]; ga2 = ga
    if sym: n = len(P); P = np.vstack([P, P * (-1, 1, 1)]); N = np.vstack([N, N * (-1, 1, 1)]); F = np.vstack([F, F[:, ::-1] + n]); ga2 = np.concatenate([ga, ga])
    o = obj(name, P, F, m, 'Body', lod, None, 0, recalc=False); me = o.data; o['den'] = den; o['keep'] = 1e9; ln = N[F.ravel()].copy()
    if ga2.any():
        me.materials.append(mymat(gapm)); me.polygons.foreach_set('material_index', ga2.astype(int)); fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); fn /= np.maximum(np.linalg.norm(fn, axis=1), 1e-15)[:, None]
        if deep: ln = ln.reshape(-1, 3, 3); ln[ga2] = fn[ga2][:, None]; ln = ln.reshape(-1, 3)
    me.normals_split_custom_set([tuple(x) for x in ln]); return o

def along(f, D, r, m, off=0., lod=1, closed=True, seg=8, den=1., sym=True, step=1):
    """a cord that follows a line on a surface: seals, beads, chrome strips"""
    P = f(np.asarray(D)[::step], off); L = []
    for s in ((1, -1) if sym else (1,)): o = tube([V((p[0] * s, p[1], p[2])) for p in P], r, m, 'Body', lod, n=1, seg=q(seg, 4), smooth_path=False, closed=closed); o['den'] = den; L.append(o)
    return L
def window(f, P, glass_off=-.006, seal=.007, grow=.012, sym=True, h=(.16, .10), lod=2, seal_m='rubber'):
    """P: outline in the surface's numbers. Returns the hole; adds the pane and the rubber round it."""
    c = P.mean(0); G_ = c + (P - c) * (1 + grow / np.abs(P - c).max(0)); drape(f, G_, 'glass', off=glass_off if LOD < 2 else .003, sym=sym, h=h, den=.4, name='pane', lod=lod); along(f, P, seal, seal_m, .001, 1, True, 8, .7, sym); return P

def band(f, prof, line, m, lod=2, sym=True, den=1., smooth=40, caps=True, g='Body'):
    """a strip with a profile [(out, up)] along a line on the wall surface: bumpers, rub strips, sills"""
    line = np.asarray(line, float); rows = []
    for u, v in prof:
        r = f(line + (0, v), u); rows.append(r)
    R_ = np.stack(rows, 1); L = []
    if sym: R_ = np.vstack([(R_ * (-1, 1, 1))[::-1], R_[1:] if abs(R_[0, 0, 0]) < 1e-6 else R_])
    o = loft([[V(p) for p in r] for r in R_], m, g, lod, caps, smooth, 'band'); o['den'] = den; return o

def lamp(f, P, m, bowl=.05, bulb=None, sym=True, dome=.006, seal='plastic', lod=2):
    """a lamp let into the wall: chrome dish behind, lens in front. P in the wall's numbers. Returns the hole."""
    c = P.mean(0); ext = np.abs(P - c).max(0); d = lambda p: dome
    n = len(P)
    if LOD < 2 and bowl:
        rows = [f(c + (P - c) * k, -o_) for k, o_ in ((1., 0.), (.93, bowl * .55), (.70, bowl), (.02, bowl * 1.12))]
        for s in ((1, -1) if sym else (1,)): o = grid([[V((p[0] * s, p[1], p[2])) for p in np.vstack([r, r[:1]])] for r in rows], 'bowl', 1, (0, 0, 0), .8); fc(o, f(c[None], .3)[0] * (s, 1, 1))
    drape(f, c + (P - c) * 1.01, m, off=dome * .4, sym=sym, h=(.05, .04), den=1., name='lens', lod=lod, bump=None); along(f, P, .0045, seal, .002, 1, True, 6, .7, sym); return P
def fc(o, to):
    """turn an open dish so that it faces a point"""
    me = o.data; to = V(to)
    if sum((to - p.center).dot(p.normal) * p.area for p in me.polygons) < 0: me.flip_normals()
    return o

def arch(f, y, z, R, deep=.27, a0=None):
    """wheel house, its lip and the wall behind the wheel"""
    a0 = .02 if a0 is None else a0; T = np.linspace(a0, PI - a0, q(22, 8)); L = np.stack([y + R * np.cos(T), z + R * np.sin(T)], -1); D = f.side(L); P = f(D, -.004)
    for s in (1, -1):
        rows = [[V((s * x, p[1], p[2])) for x in (p[0], p[0] - deep * .5, p[0] - deep)] for p in P]; o = grid(rows, 'under', 2, (0, 0, 0), .35); fc(o, (s * (P[0][0] - .1), y, z)); keep(o, 60)
        me = [V((s * (p[0] - deep), p[1], p[2])) for p in P]; o = obj('back', me, [tuple(range(len(me)))], 'under', 'Body', 2, None, 35, False); fc(o, (s * 2, y, z)); o['den'] = .35
    if LOD < 2: along(f, D, .006, 'paint', .001, 1, False, 8)
    return D

def wheel(R, half, rim, style, x_in=-.02):
    """one wheel at WC, outer face to +X"""
    c = WC; n = q(72, 14); h = half
    p = [(rim - .002, h * .74), (rim + .012, h * .84), (rim + (R - rim) * .45, h), (R - (R - rim) * .28, h * .97), (R - .016, h * .84), (R - .005, h * .66), (R - .001, h * .35), (R, 0)]
    if LOD == 1: p = [p[0], p[2], p[4], p[5], p[7]]
    if LOD == 2: p = [p[0], p[3], p[5]]
    prof = p + [(r, -x) for r, x in (p[-2::-1] if LOD < 2 else p[::-1])]; o = lathe(prof, (1, 0, 0), c, n, 'tyre', 'Wheel', 2, smooth=60)
    w = lambda pr, m, seg=36, lod=2, at=(0, 0, 0): turn(pr, (1, 0, 0), c + V(at), m, seg, lod, 1., 'Wheel')
    o = w([(rim - .001, -h * .74), (rim - .012, -h * .66), (rim - .02, -.01), (rim * .5, .0), (0, .0)], 'metal_dark', 30, 1); fc(o, c + V((-3, 0, 0))); e = h * .74
    if style == 'cover':                      # pressed plastic cover with round-ended slots
        face = [(rim + .002, e + .002), (rim - .004, e + .007), (rim - .016, e + .004), (rim * .82, e - .001), (rim * .55, e + .006), (rim * .34, e + .013), (rim * .30, e + .009), (rim * .27, e + .014), (0, e + .017)]; face = face if LOD == 0 else [face[0], face[3], face[5], face[8]]; o = w(face, 'steel', 40)
        fc(o, c + V((3, 0, 0)))
        if LOD < 2:
            for k in range(9):
                a = 2 * PI * k / 9; d = V((0, math.cos(a), math.sin(a))); t = V((0, -math.sin(a), math.cos(a))); r0, r1 = rim * .60, rim * .88; pts = [V((e + .0065 - .002 * (abs(r - rim * .74) / (rim * .14)) , 0, 0)) + d * r + t * tt for r, tt in [(r0, -.008), (r0 - .004, 0), (r0, .008), (r1 - .004, .017), (r1, 0), (r1 - .004, -.017)]]
                o = obj('slot', [c + x for x in pts], [tuple(range(6))], 'hole', 'Wheel', 1, None, 35, False); fc(o, c + V((3, 0, 0)))
    else:                                     # pressed steel, holes, chrome cap (saloon) or bare hub (truck)
        m = 'steel'; face = [(rim, e), (rim + .006, e + .004), (rim + .002, e + .001), (rim - .012, e - .010), (rim * .80, e - .030), (rim * .70, e - .012), (rim * .52, e - .006), (rim * .30, e - .010), (0, e - .010)]; face = face if LOD == 0 else [face[1], face[4], face[6], face[8]]; o = w(face, m, 40); fc(o, c + V((3, 0, 0)))
        if LOD < 2:
            for k in range(10):
                a = 2 * PI * k / 10; r = rim * .755; o = obj('hole', [c + V((e - .0195, (r + .011 * math.cos(b)) * math.cos(a) - .017 * math.sin(b) * math.sin(a), (r + .011 * math.cos(b)) * math.sin(a) + .017 * math.sin(b) * math.cos(a))) for b in np.linspace(0, 2 * PI, 9)[:-1]], [tuple(range(8))], 'hole', 'Wheel', 1, None, 35, False); fc(o, c + V((3, 0, 0)))
        if style == 'cap': w([(rim * .52, e - .008), (rim * .52, e + .004), (rim * .47, e + .016), (rim * .32, e + .028), (rim * .15, e + .033), (0, e + .034)] if LOD == 0 else [(rim * .52, e - .008), (rim * .47, e + .016), (0, e + .034)], 'chrome', 32)
        else:
            w([(rim * .27, e - .012), (rim * .26, e + .020), (rim * .20, e + .026), (0, e + .026)], 'metal_dark', 20, 1)
            if LOD == 0:
                for k in range(5): a = 2 * PI * k / 5; w([(.009, -.004), (.009, .010), (.005, .016), (0, .016)], 'metal_dark', 7, 0, (e - .006, rim * .40 * math.cos(a), rim * .40 * math.sin(a)))
    if LOD == 0: tube([c + V((e + .004, rim * .90, .0)), c + V((e + .020, rim * .82, 0))], .0035, 'rubber', 'Wheel', 0, n=1, seg=6)

# ================================================================== people and furniture
def cushion(w, d, h, at, R=None, pleats=6, m='seat', lod=2, den=.6):
    n, k = q(22, 6), q(9, 3); R = R or Matrix.Identity(3); at = V(at); rows = []
    for i in range(n + 1):
        u = -1 + 2 * i / n; u = math.copysign(abs(u) ** .75, u); e = (1 - abs(u) ** 7) ** .4 if abs(u) < 1 else 0; row = []; pl = .008 * abs(math.sin(u * pleats * PI / 2)) ** .5 if LOD == 0 else .006
        for v, t in [(-1, 0), (-1, .55)] + [(-math.cos(PI * j / k) * .98, .82 + .18 * math.sin(PI * j / k) ** .5) for j in range(k + 1)] + [(1, .55), (1, 0)]: row.append(at + R @ V((u * w / 2, v * d / 2 * (.92 + .08 * e), h * t * (.60 + .40 * e) + (pl * math.sin(max(0, t - .8) / .2 * PI / 2) if t > .8 else 0))))
        rows.append(row)
    o = loft(rows, m, 'Body', lod, True, 42, 'cushion'); o['den'] = den; return o
def seat(x, y, z, w=.48, back=.56, m='seat', head=True, lean=74):
    """z: the top of the cushion, y: where back and cushion meet"""
    box_((w * .8, .36, .10), (x, y + .24, z - .14), 'plastic', lod=1, den=.3); cushion(w, .50, .13, (x, y + .23, z - .12), Rx(5), 3, m); a = math.radians(lean); up = V((0, -math.cos(a), math.sin(a)))
    cushion(w, back, .12, V((x, y - .10, z - .06)) + up * back * .5, Rx(lean), 3, m)
    if head: cushion(w * .56, .17, .09, V((x, y - .08, z - .06)) + up * (back + .10), Rx(lean + 4), 1, m, 1)
def steering(c, tilt, r=.185):
    c = V(c); ax = V((0, -math.sin(tilt), math.cos(tilt))); u, w, a = basis(ax); pipe([c + (u * math.cos(t) + w * math.sin(t)) * r for t in np.linspace(0, 2 * PI, 25)[:-1]], .0125, 'plastic', 2, n=1, seg=8, closed=True, smooth_path=False, den=.7)
    if LOD < 2:
        for t in (.3, PI - .3, -PI / 2): pipe([c - a * .02, c + (u * math.cos(t) + w * math.sin(t)) * r], .011, 'plastic', 1, seg=6, den=.6)
        turn([(0, .012), (.035, .010), (.045, -.01), (.040, -.04)], a, c, 'plastic', 18, 1); pipe([c, c - a * .45], .026, 'plastic', 1, seg=8, den=.4)

def capsule(P, a, b, ra, rb): a, b = np.array(a, float), np.array(b, float); ab = b - a; t = np.clip(((P - a) @ ab) / (ab @ ab), 0, 1); return np.linalg.norm(P - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)
def ell(P, c, r): r = np.array(r, float); k = np.linalg.norm((P - np.array(c)) / r, axis=-1); return (k - 1) * r.min() * (.6 + .4 * np.minimum(k, 1))
def blend(ds, k):
    d = ds[0]
    for e in ds[1:]: h = np.clip(.5 + .5 * (e - d) / k, 0, 1); d = e * (1 - h) + d * h - k * h * (1 - h)
    return d
def surf(f, lo, hi, vox, m, target, at, den=.8):
    import openvdb as vdb
    n = np.ceil((np.array(hi) - np.array(lo)) / vox).astype(int) + 1; ax = [lo[i] + vox * np.arange(n[i]) for i in range(3)]; P = np.stack(np.meshgrid(*ax, indexing='ij'), -1); d = f(P)
    gr = vdb.FloatGrid(1.0); gr.copyFromArray(d.astype(np.float32)); pts, tri, quad = gr.convertToPolygons(0., 0.); pts = pts * vox + np.array(lo) + np.array(at); fs = [tuple(t) for t in tri] + [tuple(t) for t in quad]
    o = obj('driver', pts, fs, m, 'Body', 2, None, 60); o['den'] = den; o['keep'] = target * .6 * (1, .14, .02)[LOD]; decimate([o], int(target * (1, .26, .09)[LOD])); o.data.shade_smooth(); return o
def driver(hip, hand, shirt_m='shirt', scale=1.):
    """sits with his hip at `hip`; hand: where his right hand holds the wheel, seen from the hip"""
    at = hip; v = .010 if LOD < 2 else .018; hx, hy, hz = hand; sh = lambda s: (s * .180, -.06, .42); wr = lambda s: (s * hx, hy - .075, hz - .02); el = lambda s: (s * .285, (hy - .1) * .45, .17)
    def shirt(P):
        d = [ell(P, (0, 0, .06), (.170, .140, .115)), ell(P, (0, -.012, .17), (.152, .122, .130)), ell(P, (0, -.045, .315), (.172, .122, .165)), capsule(P, (-.135, -.06, .42), (.135, -.06, .42), .062, .062), capsule(P, (0, -.055, .435), (0, -.045, .498), .062, .054)]
        for s in (-1, 1): d.append(capsule(P, sh(s), np.array(sh(s)) * .2 + np.array(el(s)) * .8, .064, .056))
        d = blend(d, .035)
        for s in (-1, 1): a = np.array(sh(s)); ax = np.array(el(s)) - a; L = np.linalg.norm(ax); ax /= L; pl = (P - a) @ ax - L * .78; near = np.linalg.norm(P - np.array(el(s)), axis=-1) < .12; d = np.where(near, np.maximum(d, pl), d)
        return np.maximum(d, P[..., 2] - .507) + .003 * np.sin(P[..., 2] * 70 + 9 * P[..., 0])
    def pants(P):
        d = [ell(P, (0, 0, .02), (.172, .145, .098))]
        for s in (-1, 1): d += [capsule(P, (s * .085, .02, 0), (s * .150, .43, .075), .088, .066), capsule(P, (s * .150, .43, .075), (s * .13, .70, -.20), .066, .055)]
        return blend(d, .03)
    def limbs(P):
        out = None
        for s in (-1, 1):
            g = np.array((s * hx, hy, hz)); a = [capsule(P, np.array(sh(s)) * .4 + np.array(el(s)) * .6, el(s), .046, .041), capsule(P, el(s), wr(s), .041, .027), ell(P, g, (.038, .040, .040)), capsule(P, wr(s), g, .027, .030)]; d = blend(a, .018)
            for k in range(4): d = np.minimum(d, capsule(P, g + (s * .010 - s * .001 * k, .018, .030 - .020 * k), g + (-s * .030, .030, .026 - .020 * k), .0115, .0105))
            out = d if out is None else np.minimum(out, d)
        return out
    to = np.array((0, .172, 1.470)) - np.array((0, -.035, .655)); h = lambda x, y, z: (x, .172 + y, 1.470 + z)
    def head(P):
        P = P + to; X = np.abs(P[..., 0]); Q_ = np.stack([X, P[..., 1], P[..., 2]], -1)
        d = blend([ell(P, h(0, -.012, .022), (.076, .094, .092)), ell(P, h(0, .034, -.030), (.060, .062, .074)), ell(P, h(0, .062, -.080), (.034, .030, .026)), ell(Q_, h(.040, .056, -.022), (.026, .024, .024))], .028)
        d = blend([d, ell(P, h(0, .083, .034), (.054, .012, .011))], .014); d = blend([d, capsule(P, h(0, .092, .020), h(0, .112, -.016), .0085, .0125), ell(Q_, h(.012, .099, -.022), (.010, .010, .008))], .010)
        eye = ell(Q_, h(.031, .098, .018), (.020, .016, .011)); d = -blend([-d, eye], .008); d = blend([d, ell(Q_, h(.031, .076, .018), (.0165, .0145, .012))], .003)
        d = blend([d, ell(P, h(0, .092, -.051), (.024, .009, .0065)), ell(P, h(0, .090, -.061), (.020, .010, .007))], .006); d = blend([d, ell(Q_, h(.078, -.008, .002), (.010, .020, .032))], .006); return blend([d, capsule(P, (0, .146, 1.24), (0, .160, 1.40), .049, .046)], .022)
    def hair(P):
        P = P + to; X = np.abs(P[..., 0]); d = blend([ell(P, (0, .160, 1.497), (.086, .103, .094)), ell(P, (0, .215, 1.553), (.062, .050, .034))], .02); fr = (P[..., 1] - .232) + (1.520 - P[..., 2]) * 1.1; lo = 1.440 - P[..., 2] + np.clip(P[..., 1] - .10, 0, 1) * .45
        ed = np.maximum(fr, lo); cap = np.maximum(d + .0065 * np.clip(1 + ed / .030, 0, 1), ed) + .0016 * np.sin(P[..., 0] * 260 + 40 * P[..., 2]); Q_ = np.stack([X, P[..., 1], P[..., 2]], -1); mo = capsule(Q_, (.002, .277, 1.434), (.030, .262, 1.426), .0078, .0045); br = capsule(Q_, (.016, .268, 1.508), (.046, .253, 1.508), .0036, .0028); return np.minimum(np.minimum(cap, mo), br)
    surf(shirt, (-.42, -.22, -.10), (.42, .45, .54), v, shirt_m, 1700, at); surf(pants, (-.32, -.22, -.28), (.32, .80, .22), v, 'trouser', 700, at, .5)
    surf(limbs, (-.42, -.05, -.05), (.42, hy + .10, .50), .0065 if LOD < 2 else .014, 'skin', 1700, at); surf(head, (-.11, -.17, .36), (.11, .12, .80), .0045 if LOD < 2 else .011, 'skin', 2300, at, 1.4); surf(hair, (-.11, -.18, .50), (.11, .12, .80), .0042 if LOD < 2 else .011, 'hair', 1000, at, 1.1)

class Shell:
    """the whole way round a Plan as one sheet, cut open on the left side at height-line seam_y"""
    def __init__(s, B, seam_y, z): s.B = B; s.u0 = -float(B.side([(seam_y, z)])[0, 0]); s.Q = B.Q
    def left(s, D): L = np.asarray(D, float) * (-1, 1); return L + (2 * s.Q, 0) if L[:, 0].mean() < s.u0 else L
    def both(s, D): return [D, s.left(D)]
    def row(s, z, step=.05):
        u = np.linspace(s.u0, s.u0 + 2 * s.Q, int(2 * s.Q / (step * (1, 1.9, 3.6)[LOD]))); c = np.array(s.B.cols + [2 * s.Q - x for x in s.B.cols]); u = np.array([x for x in u if not len(c) or np.abs(c - x).min() > .012]); u = np.unique(np.concatenate([u, [0., s.Q], c])); return np.stack([u, z(s.B(np.stack([u, np.full(len(u), .8)], -1))[:, 1]) if callable(z) else np.full(len(u), z)], -1)
    def outline(s, zb, zt, arches=()):
        low = s.row(zb); cut = []
        for y, z, R in arches:
            a = math.asin((zb - z) / R); T = np.linspace(a, PI - a, q(26, 9)); D = s.B.side(np.stack([y + R * np.cos(T), z + R * np.sin(T)], -1)); cut += [D, s.left(D)[::-1]]
        for D in cut: low = low[(low[:, 0] < D[0, 0] - .012) | (low[:, 0] > D[-1, 0] + .012)]
        low = np.vstack([low] + cut); 
        rest = low[np.argsort(low[:, 0], kind='stable')]; return np.vstack([rest, (zt if isinstance(zt, np.ndarray) else s.row(zt))[::-1]])
def side_line(B, P, step=.05): return B.side(dense(P, step * (1, 2.2, 4)[LOD], False))
def side_hole(B, P, r=.03, step=.07): return B.side(dense(round_(P, r), step * (1, 1.8, 4)[LOD]))
def front_hole(B, P, r=.03, step=.07): return B.front(dense(round_(P, r), step * (1, 1.8, 4)[LOD]))
def back_hole(B, P, r=.03, step=.07): return B.back(dense(round_(P, r), step * (1, 1.8, 4)[LOD]))
def symm(P): return [(x, z) for x, z in P] + [(-x, z) for x, z in P[::-1]]

def bumper(B, prof, y_end, z, m, front, seg=46, taper=.35, lod=2, den=1.):
    """a bumper round one end, from wheel arch to wheel arch, closing in to the body at its ends. prof: [(out, height)]"""
    u = B.side([(y_end, z)])[0, 0]; n = q(seg, 14); us = np.linspace(-u, u, n) if front else np.linspace(u, 2 * B.Q - u, n); t = 1 - np.abs((us - (0 if front else B.Q)) / (u if front else B.Q - u)); k = taper + (1 - taper) * sm(0, .14, t)
    return band(lambda D_, off: B(D_, off * k), prof, np.stack([us, np.zeros(n)], -1), m, lod, False, den, 50, False)
PANELS = []
def number(c, n, w, h):
    """a blank number plate, and its place for vehicle_signs.gd"""
    c, n = V(c), V(n).normalized(); r = V((0, 0, 1)).cross(n).normalized(); u = n.cross(r); plate_(round_([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], .010, 3), .006, (c, r, u), 'plate', (), 2, .0015); place('plate', c + n * .0035, n, w * .97, h * .95)
def place(what, c, n, w, h): f = lambda v: 'Vector3(%.3f, %.3f, %.3f)' % (v.x, v.z, -v.y); c, n = V(c), V(n); PANELS.append(f'["{what}", {f(c)}, {f(n)}, Vector2({w:.3f}, {h:.3f})]')
def mirror_(at, base, big=1., m='black'):
    for s in (1, -1):
        a = V((s * at[0], at[1], at[2])); b = V((s * base[0], base[1], base[2])); n = V((-s * .30, -1, .04)).normalized(); r = V((1, 0, 0)); r = (r - n * r.dot(n)).normalized(); u = r.cross(n); u = u if u.z > 0 else -u; ol = rrect(.150 * big, .100 * big, .028, q(4, 1))
        o = loft([[a + r * x * k + u * y_ * k + n * d for x, y_ in ol] for d, k in ((0, 1), (-.010, 1.02), (-.030, .92), (-.050, .55))], m, 'Body', 2); o = loft([[a + r * x * .90 + u * y_ * .88 + n * d for x, y_ in ol] for d in (-.001, .0015)], 'mirror', 'Body', 1); pipe([b, a - n * .030], .012, m, 1, seg=6)
def wiper(f, a, b, lod=1):
    p = f(np.array([a, b]), .012); q0, q1 = V(p[0]), V(p[1]); pipe([q0, q0.lerp(q1, .5) + V((0, .010, .008)), q1], .0045, 'black', lod, n=3, seg=6); d = (np.array(b) - a); d = np.array((-d[1], d[0])) / max(1e-6, np.linalg.norm(d)) * .0; pts = f(np.linspace(np.array(a) + (np.array(b) - a) * .45, np.array(b) + (np.array(b) - a) * .35, 6), .007); pipe([V(x) for x in pts], .005, 'rubber', lod, n=1, seg=5)

def cabin(zf, yd, zd, hip, yr, mir, W=.66, bench=True, long=2.5, lean=74):
    """floor, dash, wheel and seats"""
    x = hip[0]; box_((W * 2.03, long, .02), (0, yd - .07 - long / 2, zf + .03), 'card', lod=1, den=.25); cx = np.linspace(-W, W, q(12, 5))
    grid([[V((a, y - .05 * (a / W) ** 2, z)) for a in cx] for y, z in ((yd, zd + .040), (yd - .22, zd + .060), (yd - .33, zd + .045), (yd - .37, zd - .01), (yd - .34, zd - .12), (yd - .30, zd - .28), (yd - .1, zd - .40))], 'dash', 1, (0, yd, zd - .3), .6)
    c = V((x, hip[1] + .43, hip[2] + .275)); steering(c, math.radians(62)); 
    if LOD < 2: box_((.30, .12, .07), (x, yd - .30, zd + .065), 'dash', lod=1, bev=.02); box_((.05, .40, .10), (0, hip[1] + .45, zf + .12), 'plastic', lod=1, bev=.01, den=.4)
    for s in (1, -1): seat(s * x, hip[1] - .10, hip[2] - .07, lean=lean)
    if LOD < 2: box_((.20, .015, .050), mir, 'plastic', lod=1, bev=.006)
    if not bench: return
    cushion(1.22, .50, .14, (0, yr + .52, hip[2] - .22), Rx(6), 6); cushion(1.22, .56, .12, V((0, yr + .30, hip[2] + .15)), Rx(76), 6)
    if LOD < 2: box_((1.20, .35, .012), (0, yr + .06, hip[2] + .36), 'card', lod=1, den=.3)

exec(compile(open(os.path.join(HERE, f'veh_small_{KIND}.py')).read(), f'veh_small_{KIND}.py', 'exec'))
exec(compile(open(os.path.join(HERE, 'veh_small_out.py')).read(), 'veh_small_out.py', 'exec'))
