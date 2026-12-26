"""Three-wheeler (passenger auto) for Knuckle Mile. Own design. Blender +Y = forward = Godot -Z, +X = right, metres.
blender -b -P veh_auto.py -- <lod 0|1|2> <build|color|orm|normal|export> [size]
build saves work/auto_lod<n>.blend, every bake continues from it, export writes assets/models/traffic/auto_passenger*.glb"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
from kmlib import *
import kmlib, kmparts, time, json
A = sys.argv[sys.argv.index('--') + 1:]; LOD = int(A[0]); STEP = A[1]
WORK = os.path.join(ROOT, 'work'); os.makedirs(WORK, exist_ok=True); T0 = time.time()
RES = int(A[2]) if len(A) > 2 else (2048, 1024, 512)[LOD]
NAME = 'auto_passenger' + ('', '_lod1', '_lod2')[LOD]; BLEND = f'{WORK}/auto_lod{LOD}.blend'
log = lambda *a: print('AUTO', LOD, round(time.time() - T0, 1), *a, flush=True)
Q = (1, .52, .30)[LOD]
def q(n, lo=2): return max(lo, int(round(n * Q)))
SC = lambda: bpy.context.scene
WY, WZ, R0 = (1.03, -.93), .205, .205        # axle positions fore and aft, axle height, tyre radius

# ================================================================== surfaces
# label: base colour, metallic, roughness, kind
S = {'yellow': ((.80, .40, .012), 0, .24, 'paint'), 'black': ((.022, .022, .024), 0, .34, 'enamel'), 'canvas': ((.040, .040, .043), 0, .80, 'cloth'),
     'binding': ((.020, .020, .021), 0, .62, 'cloth'), 'seat': ((.115, .020, .018), 0, .46, 'vinyl'), 'piping': ((.55, .50, .40), 0, .5, 'vinyl'), 'rubber': ((.026, .025, .024), 0, .78, 'rubber'),
     'metal': ((.50, .50, .50), 1, .36, 'metal'), 'metal_dark': ((.19, .185, .18), .75, .52, 'cast'), 'chrome': ((.78, .78, .79), 1, .10, 'chrome'), 'plastic': ((.030, .030, .032), 0, .52, 'plastic'),
     'liner': ((.30, .29, .26), 0, .8, 'cloth'), 'mat': ((.030, .029, .028), 0, .85, 'mat'), 'tyre': ((.024, .023, .023), 0, .86, 'tyre'), 'silver': ((.42, .42, .41), .6, .42, 'enamel'), 'dial': ((.75, .75, .70), 0, .3, 'plastic'),
     'khaki': ((.36, .25, .115), 0, .88, 'wear'), 'trouser': ((.20, .135, .070), 0, .9, 'wear'), 'skin': ((.175, .080, .042), 0, .52, 'skin'), 'hair': ((.010, .009, .009), 0, .42, 'hair'), 'sandal': ((.05, .025, .013), 0, .6, 'vinyl'),
     'exhaust': ((.17, .115, .080), .55, .72, 'cast'), 'mirror': ((.80, .82, .84), 1, .03, 'chrome'),
     # flat ones, never baked
     'glass': None, 'light_head': None, 'light_brake': None, 'light_signal': None, 'sign': None}
for a, b in (('paint_primary', 'black'), ('paint_secondary', 'silver'), ('plate', 'sign')): S[a] = S[b]
FLAT = {'glass': ('Glass', (.020, .028, .026), 0, .03, .16), 'light_head': ('Lens', (.86, .90, .94), 0, .03, .16), 'light_brake': ('Lens_Red', (.50, .006, .006), 0, .08, 1), 'light_signal': ('Lamp_Amber', (.80, .22, .006), 0, .10, 1), 'sign': ('Sign_Panels', (.8, .8, .8), 0, .42, 1)}
KEEP = ({'glass', 'light_head', 'light_brake', 'light_signal', 'sign'}, {'glass', 'light_head', 'light_brake', 'light_signal', 'sign'}, {'light_head', 'light_brake'})[LOD]
if LOD == 2: S['light_signal'] = ((.80, .22, .006), 0, .2, 'plastic'); S['sign'] = ((.05, .05, .05), 0, .4, 'enamel'); S['plate'] = S['yellow']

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

def srgb(c): return tuple(12.92 * x if x < .0031308 else 1.055 * x ** (1 / 2.4) - .055 for x in c)
def mymat(name):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); MATS[name] = m; m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
    key = 'sign' if name == 'plate' else name
    if key in KEEP:
        nm, c, me, ro, al = FLAT[key]; b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Metallic'].default_value = me; b.inputs['Roughness'].default_value = ro; b.inputs['Alpha'].default_value = al
        m['final'] = nm
        if al < 1: m.surface_render_method = 'BLENDED'
        m.use_backface_culling = nm not in ('Glass',); return m
    col, metal, rough, kind = S[name]; m['final'] = 'Auto_Body' if name == 'yellow' or LOD else 'Auto_Trim'; m.use_backface_culling = True
    g = G(nt); geo = g.n('ShaderNodeNewGeometry'); P = geo.outputs['Position']; sx = g.n('ShaderNodeSeparateXYZ', {0: P}); z = sx.outputs[2]; nz = g.n('ShaderNodeSeparateXYZ', {0: geo.outputs['Normal']}).outputs[2]
    n1 = g.noise(P, 3.2, 4.); n2 = g.noise(P, 17., 5., .65); n3 = g.noise(P, 90., 3., .6)
    streak = g.noise(g.n('ShaderNodeVectorMath', {0: P, 1: (38., 38., 1.6)}, operation='MULTIPLY').outputs[0], 1., 3.)
    ao = g.n('ShaderNodeAmbientOcclusion', {'Distance': .16}, samples=6).outputs['AO']
    bev = g.n('ShaderNodeBevel', {'Radius': .005}, samples=4).outputs[0]; edge = g.m('SUBTRACT', 1., g.n('ShaderNodeVectorMath', {0: bev, 1: geo.outputs['Normal']}, operation='DOT_PRODUCT').outputs['Value'])
    C = g.mix(g.m('MULTIPLY', g.m('SUBTRACT', n1, .35), .55), col, tuple(x * .72 for x in col)); Rg = g.m('ADD', rough, g.m('MULTIPLY', g.m('SUBTRACT', n2, .5), .16)); Me = metal; H = g.m('MULTIPLY', n3, .00004)
    low = g.ss(z, .80, .22); up = g.m('MULTIPLY', g.ss(nz, .55, .98), .55); dust = g.m('MULTIPLY', g.m('ADD', g.m('MULTIPLY', low, .80), up), g.ss(g.m('ADD', g.m('MULTIPLY', n1, .55), g.m('MULTIPLY', n2, .55)), .28, .78)); wearf = 1.
    if kind == 'paint':
        fade = g.m('MULTIPLY', up, .5); C = g.mix(fade, C, (.84, .53, .10)); dust = g.m('MULTIPLY', dust, .62)
        H = g.m('ADD', g.m('MULTIPLY', n2, .00025), g.m('MULTIPLY', n1, .0012))
        # pressed swage on the tub flanks and shut lines, all in the normal map
        X, Y = g.m('ABSOLUTE', sx.outputs[0]), sx.outputs[1]; sw = g.m('MULTIPLY', g.m('MULTIPLY', g.ss(z, .590, .602), g.ss(z, .668, .656)), g.m('MULTIPLY', g.ss(Y, -.450, -.462), g.m('MULTIPLY', g.ss(X, .60, .62), g.ss(Y, -1.17, -1.15)))); H = g.m('ADD', H, g.m('MULTIPLY', sw, .006))
        def line(v, at, w=.0022): return g.ss(g.m('ABSOLUTE', g.m('SUBTRACT', v, at)), w * 1.6, w)
        fr = g.m('GREATER_THAN', Y, .95); seam = g.m('MULTIPLY', fr, g.m('MAXIMUM', g.m('MULTIPLY', line(X, .232), g.m('LESS_THAN', z, .868)), g.m('MULTIPLY', line(z, .868), g.m('LESS_THAN', X, .2342))))
        dd = g.m('SQRT', g.m('ADD', g.m('POWER', g.m('ADD', Y, 1.045), 2.), g.m('POWER', g.m('SUBTRACT', z, .80), 2.))); seam = g.m('MAXIMUM', seam, g.m('MULTIPLY', line(dd, .062), g.m('LESS_THAN', sx.outputs[0], -.6)))
        H = g.m('ADD', H, g.m('MULTIPLY', seam, -.004)); shut = seam
        scr = g.noise(g.n('ShaderNodeVectorMath', {0: P, 1: (9., 5., 150.)}, operation='MULTIPLY').outputs[0], 1., 2.); scr = g.m('MULTIPLY', g.ss(scr, .69, .74), g.ss(n1, .52, .62)); C = g.mix(g.m('MULTIPLY', scr, .55), C, (.83, .66, .36)); Rg = g.m('ADD', Rg, g.m('MULTIPLY', scr, .25))
        st = g.m('MULTIPLY', g.m('MULTIPLY', g.ss(streak, .54, .74), g.ss(z, 1.0, .6)), .35); C = g.mix(st, C, (.22, .13, .045)); Rg = g.m('ADD', Rg, g.m('MULTIPLY', st, .5))
    elif kind == 'cloth':
        w = g.m('MULTIPLY', g.m('ADD', g.m('SINE', g.m('MULTIPLY', g.m('ADD', sx.outputs[0], z), 1500.)), g.m('SINE', g.m('MULTIPLY', sx.outputs[1], 1500.))), .5)
        H = g.m('ADD', g.m('ADD', g.m('MULTIPLY', w, .00016), g.m('MULTIPLY', n2, .0028)), g.m('MULTIPLY', n1, .008)); fade = g.ss(g.m('ADD', g.m('MULTIPLY', n1, .6), g.m('MULTIPLY', n2, .4)), .38, .70)
        C = g.mix(g.m('MULTIPLY', fade, g.m('ADD', .26, g.m('MULTIPLY', up, .45))), C, tuple(min(1, x * 2.6 + .03) for x in col)); C = g.mix(g.m('MULTIPLY', g.ss(streak, .55, .75), .30), C, (.13, .115, .09)); wearf = 0.; dust = g.m('MULTIPLY', dust, .55)
    elif kind in ('vinyl',):
        v = g.n('ShaderNodeTexVoronoi', {'Vector': P, 'Scale': 420.}, feature='DISTANCE_TO_EDGE').outputs[0]; H = g.m('ADD', g.m('MULTIPLY', g.m('MINIMUM', v, .2), .0010), g.m('MULTIPLY', n2, .002)); wearf = .4
    elif kind == 'wear':
        cr = g.noise(P, 9., 2., .5); H = g.m('ADD', g.m('MULTIPLY', cr, .022), g.m('MULTIPLY', n2, .004)); C = g.mix(g.ss(cr, .60, .36), C, tuple(x * .55 for x in col)); wearf = 0.; dust = g.m('MULTIPLY', dust, .25)
    elif kind in ('skin', 'hair'):
        H = g.m('MULTIPLY', g.noise(P, 260. if kind == 'skin' else 120., 2.), .0006); wearf = 0.; dust = 0.
        if kind == 'skin':       # jaw shadow and eyes, by place on the head
            ex = g.m('SUBTRACT', g.m('ABSOLUTE', sx.outputs[0]), .031); d = g.m('SQRT', g.m('ADD', g.m('POWER', g.m('MULTIPLY', ex, .62), 2.), g.m('POWER', g.m('SUBTRACT', z, 1.408), 2.))); front = g.ss(sx.outputs[1], .235, .245)
            C = g.mix(g.m('MULTIPLY', g.m('LESS_THAN', d, .0064), front), C, (.27, .235, .205)); d2 = g.m('SQRT', g.m('ADD', g.m('POWER', ex, 2.), g.m('POWER', g.m('SUBTRACT', z, 1.408), 2.))); C = g.mix(g.m('MULTIPLY', g.m('LESS_THAN', d2, .0056), front), C, (.010, .006, .004))
            beard = g.m('MULTIPLY', g.m('MULTIPLY', g.ss(z, 1.345, 1.325), g.ss(z, 1.265, 1.28)), g.ss(sx.outputs[1], .17, .21)); C = g.mix(g.m('MULTIPLY', beard, .45), C, (.05, .030, .022))
    elif kind == 'mat':
        H = g.m('MULTIPLY', g.m('ABSOLUTE', g.m('SINE', g.m('MULTIPLY', sx.outputs[0], 210.))), .003)
    elif kind == 'tyre':         # rib and lug pattern, wheel baked at the front axle
        dy = g.m('SUBTRACT', sx.outputs[1], WY[0]); dz = g.m('SUBTRACT', z, WZ); an = g.m('ARCTAN2', dz, dy); r = g.m('SQRT', g.m('ADD', g.m('MULTIPLY', dy, dy), g.m('MULTIPLY', dz, dz))); ax = g.m('ABSOLUTE', sx.outputs[0])
        zig = g.m('MULTIPLY', g.m('PINGPONG', g.m('MULTIPLY', an, 7.32), .5), .008); gr = None
        for c in (.0, .019): w = g.ss(g.m('ABSOLUTE', g.m('SUBTRACT', ax, g.m('ADD', c, zig))), .0036, .0020); gr = w if gr is None else g.m('MAXIMUM', gr, w)
        sl = g.m('MULTIPLY', g.ss(g.m('PINGPONG', g.m('ADD', g.m('MULTIPLY', an, 7.32), g.m('MULTIPLY', ax, 12.)), .5), .13, .06), g.ss(ax, .026, .030)); tr = g.ss(r, .176, .184); gr = g.m('MULTIPLY', g.m('MAXIMUM', gr, sl), tr)
        rings = g.m('MULTIPLY', g.ss(g.m('PINGPONG', g.m('MULTIPLY', r, 60.), .5), .06, .02), g.m('SUBTRACT', 1., tr)); H = g.m('ADD', g.m('MULTIPLY', gr, -.006), g.m('ADD', g.m('MULTIPLY', rings, .0012), g.m('MULTIPLY', n3, .0003))); C = g.mix(gr, C, (.006, .006, .006)); C = g.mix(g.m('MULTIPLY', g.m('SUBTRACT', 1., gr), g.m('MULTIPLY', tr, .5)), C, (.060, .055, .048)); wearf = 0.
        dust = g.m('MULTIPLY', g.m('SUBTRACT', 1., g.m('MULTIPLY', tr, .6)), g.m('MULTIPLY', g.ss(n2, .25, .75), .55))
    elif kind in ('cast', 'rubber'): H = g.m('MULTIPLY', n3, .0006); wearf = .5 if kind == 'cast' else 0.
    elif kind == 'metal': rust = g.m('MULTIPLY', g.ss(n2, .56, .72), .6); C = g.mix(rust, C, (.14, .058, .024)); Me = g.m('SUBTRACT', 1., rust); Rg = g.m('ADD', Rg, g.m('MULTIPLY', rust, .35))
    if kind in ('chrome', 'plastic', 'enamel', 'skin', 'hair') and name != 'black': wearf = 0.
    if kind == 'chrome': dust = g.m('MULTIPLY', dust, .25)
    if wearf:                    # chipped edges: primer, then rust
        ch = g.m('MULTIPLY', g.ss(edge, .035, .10), g.ss(g.m('ADD', g.m('MULTIPLY', n2, .6), g.m('MULTIPLY', n3, .4)), .50, .60)); ch = g.m('MULTIPLY', ch, wearf); C = g.mix(ch, C, g.mix(g.ss(n3, .45, .6), (.34, .30, .24), (.13, .050, .020))); Rg = g.m('ADD', Rg, g.m('MULTIPLY', ch, .35))
    grime = g.m('MULTIPLY', g.ss(ao, .72, .15), .62 if kind not in ('skin',) else .40); C = g.mix(grime, C, tuple(x * .16 + .006 for x in col)); Rg = g.m('ADD', Rg, g.m('MULTIPLY', grime, .30))
    C = g.mix(g.m('MULTIPLY', dust, .74), C, (.30, .205, .125))
    if kind == 'paint': C = g.mix(shut, C, (.018, .012, .006))
    if True: Rg = g.m('MINIMUM', .95, g.m('MAXIMUM', .05, g.m('ADD', Rg, g.m('MULTIPLY', dust, .5)))); Me = g.m('MULTIPLY', Me, g.m('SUBTRACT', 1., g.m('MULTIPLY', dust, .8)))
    b.inputs['Metallic'].default_value = metal; g.put(C, b.inputs['Base Color']); g.put(Rg, b.inputs['Roughness']); bp = g.n('ShaderNodeBump', {'Height': H, 'Distance': 1., 'Strength': 1.}); g.put(bp.outputs[0], b.inputs['Normal'])
    em = g.n('ShaderNodeEmission', name='EM'); r1 = g.n('NodeReroute', {0: C}, name='COL'); cc = g.n('ShaderNodeCombineColor', {0: 1., 1: Rg, 2: Me}, name='ORM')
    m['base'] = col; return m
kmlib.mat = mymat; kmparts.mat = mymat

# ================================================================== shape helpers
def fin(o, th=.004, bev=.0014, ref=None, solid=True, seg=1, den=1.):
    """orient an open grid away from ref, give it thickness and rolled edges"""
    me = o.data; c = V(ref) if ref is not None else V((0, 0, .8))
    if sum((p.center - c).dot(p.normal) * p.area for p in me.polygons) < 0: me.flip_normals()
    if solid:
        m = o.modifiers.new('s', 'SOLIDIFY'); m.thickness = th; m.offset = -1; m.use_even_offset = False; apply_mods(o)
        if bev and LOD < 2: bevel(o, bev, 1, 60)
    o['den'] = den; return o
def grid(rows, m, lod=2, **k): return fin(loft(rows, m, 'Body', lod, False, 42, 'grid', False, False), **k)
def box_(size, at, m, rot=None, lod=2, bev=.004, seg=1, den=1.):
    o = box(size, at, rot, m, 'Body', lod, bev if LOD < 2 else 0, seg if LOD == 0 else 1); o['den'] = den; return o
def pipe(pts, r, m='black', lod=2, n=5, seg=10, den=1., **k): o = tube(pts, r, m, 'Body', lod, n=q(n, 1 if len(pts) == 2 else 2), seg=q(seg, 4 if LOD == 2 else 5), **k); o['den'] = den; return o
def turn(prof, axis, at, m, seg=28, lod=2, den=1., g='Body', smooth=35): o = lathe(prof, axis, at, q(seg, 8), m, g, lod, smooth=smooth); o['den'] = den; return o
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def cv(xs, ys): return lambda x: float(kmlib._interp(xs, ys, [x])[0])
def sp(v, p): return math.copysign(abs(v) ** p, v)

# ---- front cowl
cW = cv([.28, .6, .85, 1.], [.560, .622, .634, .606]); cN = cv([.28, .55, .80, 1.], [1.185, 1.232, 1.185, 1.090]); cB = cv([.28, .6, .8, 1.], [.60, .595, .665, .860]); KE = .27
def cowl(a, z, off=0.):
    s, c = math.sin(a), math.cos(a); e = 2 / 2.45; W, N, B = cW(z), cN(z), cB(z); x = W * sp(s, e); y = B + (N - B) * abs(c) ** e; keel = .015 * (1 - sm(KE - .035, KE + .004, abs(a))) * sm(.50, .56, z); n = V((s * .8, c, 0)).normalized() * (keel + off); return V((x, y, z)) + n
def cowl_a(x, z): return math.asin(max(-1, min(1, sp(x / cW(z), 2.45 / 2))))
def cowl_n(a, z):
    d = .02; u = cowl(a + d, z) - cowl(a - d, z); v = cowl(a, z + .02) - cowl(a, z - .02); n = v.cross(u).normalized(); return n if n.y > 0 else -n
def cbot(x): return .305 + .215 * (1 - sm(.15, .34, abs(x)))
# ---- windscreen
ST = 1.572
def scr(x, z): return 1.072 - (z - 1.035) * .27 - .50 * x * x
def sedge(z): return .578 - (z - 1.035) * .055
# ---- rear tub
tW = cv([.30, .62, .97], [.636, .650, .632]); tR = cv([.30, .62, .97], [-1.250, -1.288, -1.248]); YF = -.42
def tub_side(y, z): return tW(z) - .02 * sm(-.70, YF, y) ** 2 * 0
def tub_rear(x, z): return tR(z) - .018 * (1 - (x / .65) ** 2)
def upath(W, yf, rear, r, ns, nc, nr, crown=0.):
    """half plan path (right side to centre rear) as [(x, y)]"""
    out = [(W, y) for y in ns(yf, rear + r)]
    for i in range(1, nc + 1): t = PI / 2 * i / nc; out.append((W - r + r * math.cos(t), rear + r - r * math.sin(t)))
    for i in range(1, nr + 1): x = (W - r) * (1 - i / nr); out.append((x, rear))
    return [(x, y - (crown * (1 - (x / W) ** 2) if y < rear + r * .7 else 0)) for x, y in out]
# ---- roof
rZ = cv([-1.16, -.95, -.30, .45, .85, 1.0], [1.715, 1.742, 1.770, 1.758, 1.715, 1.692]); rE = cv([-1.16, -.2, 1.0], [1.555, 1.580, 1.588]); rW = cv([-1.16, -.6, .4, 1.0], [.630, .640, .632, .600])
BOWS = (.90, .26, -.44, -1.08)
def sag(y):
    for a, b in zip(BOWS[:-1], BOWS[1:]):
        if b <= y <= a: return .013 * math.sin(PI * (a - y) / (a - b)) ** 2
    return 0
def roof(y, b, dz=0.):
    """b 0..pi across, from right to left"""
    W, zc, ze = rW(y), rZ(y) - sag(y) * abs(math.sin(b)), rE(y); return V((W * sp(math.cos(b), .62), y, ze + (zc - ze) * abs(math.sin(b)) ** .80 + dz))

def cushion(w, d, h, at, R=None, pleats=6, m='seat', lod=2, den=.7):
    n, k = q(26, 8), q(9, 4); R = R or Matrix.Identity(3); at = V(at); rows = []
    for i in range(n + 1):
        u = -1 + 2 * i / n; u = sp(u, .75); e = (1 - abs(u) ** 7) ** .4 if abs(u) < 1 else 0; row = []; pl = .010 * abs(math.sin(u * pleats * PI / 2)) ** .5 if LOD == 0 else .008
        for v, t in [(-1, 0), (-1, .55)] + [(-math.cos(PI * j / k) * .98, .82 + .18 * math.sin(PI * j / k) ** .5) for j in range(k + 1)] + [(1, .55), (1, 0)]:
            row.append(at + R @ V((u * w / 2, v * d / 2 * (.92 + .08 * e), h * t * (.60 + .40 * e) + (pl * math.sin(max(0, t - .8) / .2 * PI / 2) if t > .8 else 0))))
        rows.append(row)
    o = loft(rows, m, 'Body', lod, True, 42, 'cushion'); o['den'] = den; return o
Rx = lambda d: Matrix.Rotation(math.radians(d), 3, 'X')

# ================================================================== blank panels for lettering: picture places in one 1024 x 1024 sheet
SIGNS = {'Sign_Front': (16, 16, 992, 136), 'Sign_Rear': (16, 168, 992, 184), 'Sign_Side_R': (16, 368, 488, 180), 'Sign_Side_L': (520, 368, 488, 180), 'Sign_Cowl_R': (16, 564, 240, 180), 'Sign_Cowl_L': (272, 564, 240, 180),
         'Sign_Flap_R': (528, 564, 232, 180), 'Sign_Flap_L': (776, 564, 232, 180), 'Plate_Rear': (16, 760, 480, 240), 'Plate_Front': (512, 760, 480, 240)}
SIZES = {}
def panel_(name, f, nu=10, nv=3, lod=1):
    """f(u, v) -> point; u left to right as read from outside, v bottom to top"""
    if LOD == 2 and not name.startswith(('Plate', 'Sign_Rear', 'Sign_Front')): return
    nu, nv = q(nu), q(nv, 1); X, Y, W, H = SIGNS[name]; vs = [f(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)]; uv = [((X + W * i / nu) / 1024, 1 - (Y + H * (1 - j / nv)) / 1024) for j in range(nv + 1) for i in range(nu + 1)]
    fs = [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i) for j in range(nv) for i in range(nu)]
    o = obj(name, vs, fs, 'sign' if LOD < 2 or not name.startswith('Plate') else 'plate', 'Body', 2, uv, 40, recalc=False); o['den'] = .5
    SIZES[name] = {'pixels': [X, Y, W, H], 'metres': [round((f(0, .5) - f(1, .5)).length, 3), round((f(.5, 0) - f(.5, 1)).length, 3)], 'centre': [round(x, 3) for x in (f(.5, .5).x, f(.5, .5).z, -f(.5, .5).y)]}

exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'veh_auto_parts.py')).read(), 'veh_auto_parts.py', 'exec'))
