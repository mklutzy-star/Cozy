"""Small modelling kit for the game's characters. Everything is written in the
game's own axes (metres, Y up, facing -Z, joints named like the detective's)."""
import math, random
import bpy, numpy as np
from mathutils import Vector as V
from PIL import Image, ImageDraw

def rgb(h): return tuple(int(h[i:i+2], 16) / 255 for i in (0, 2, 4))
def mix(a, b, t): return tuple(x + (y - x) * t for x, y in zip(a, b))
def lin(c): return tuple(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c)
WHITE = (1, 1, 1)

class Part:
    def __init__(s, name, parent, pos=(0, 0, 0)):
        s.name, s.parent, s.pos = name, parent, pos
        s.v, s.f = [], []            # f: (indices, uvs, colours, material, smooth)
    def add(s, pts):
        i = len(s.v); s.v += [V(p) for p in pts]; return i
    def face(s, idx, uvs, cols, mat, smooth=False): s.f.append((idx, uvs, cols, mat, smooth))

    def rings(s, rings, mat, rect, cols, smooth=True, top=False, bottom=False, closed=True, twist=(0, 1)):
        """Joins rings of points, bottom to top, first point at the back."""
        n = len(rings[0]); base = s.add([p for r in rings for p in r]); R = len(rings)
        ys = [sum(p[1] for p in r) / n for r in rings]
        span = (ys[-1] - ys[0]) or 1
        col = lambda r, k: cols[r][k] if isinstance(cols[r], list) else cols[r]
        for r in range(R - 1):
            for k in range(n if closed else n - 1):
                j = (k + 1) % n; m = n if closed else n - 1
                u0, u1 = k / m, (k + 1) / m
                v0, v1 = (ys[r] - ys[0]) / span, (ys[r + 1] - ys[0]) / span
                s.face([base + r*n + k, base + r*n + j, base + (r+1)*n + j, base + (r+1)*n + k],
                       [rect(u0, v0), rect(u1, v0), rect(u1, v1), rect(u0, v1)],
                       [col(r, k), col(r, j), col(r+1, j), col(r+1, k)], mat, smooth)
        if top: s.face([base + (R-1)*n + k for k in range(n)], [rect(.5, 1)] * n, [col(R-1, k) for k in range(n)], mat)
        if bottom: s.face([base + k for k in reversed(range(n))], [rect(.5, 0)] * n, [col(0, k) for k in reversed(range(n))], mat)

    def lock(s, pts, w, mat, rect, c0, c1, out=(0, 0, -1), depth=.55, inner=.25):
        """A chunky faceted lock of hair, fold or fin with a diamond section."""
        pts = [V(p) for p in pts]; out = V(out); R = []
        for i, p in enumerate(pts):
            d = (pts[min(i+1, len(pts)-1)] - pts[max(i-1, 0)]).normalized()
            side = d.cross(out).normalized(); o = side.cross(d).normalized(); x = w[i]
            R.append([p - side*x, p + o*x*depth, p + side*x, p - o*x*inner])
        base = s.add([q for r in R for q in r]); L = len(R)
        def f(idx, cen):
            a, b, c = (s.v[i] for i in idx[:3]); n = (b - a).cross(c - a)
            if n.dot(sum((s.v[i] for i in idx), V()) / len(idx) - cen) < 0: idx = idx[::-1]
            cs = [mix(c0, c1, ((i - base) // 4) / (L - 1)) for i in idx]
            # The two front planes differ a little, as if cut from a block.
            s.face(idx, [rect(((i - base) % 4) / 3, 1 - ((i - base) // 4) / (L - 1)) for i in idx], cs, mat)
        for r in range(L - 1):
            cen = sum(R[r] + R[r+1], V()) / 8
            for k in range(4):
                j = (k + 1) % 4; q = [base+r*4+k, base+r*4+j, base+(r+1)*4+j, base+(r+1)*4+k]
                f(q[:3], cen) if w[r+1] < 1e-4 else f(q, cen)
        f([base + k for k in range(4)], sum(R[0] + R[1], V()) / 8)

    def ball(s, c, r, mat, rect, col, n=6):
        c = V(c); r = r if isinstance(r, tuple) else (r, r, r); R = []
        for a in (-60, 0, 60):
            y, k = math.sin(math.radians(a)), math.cos(math.radians(a))
            R.append([c + V((math.sin(t*math.tau/n)*k*r[0], y*r[1], math.cos(t*math.tau/n)*k*r[2])) for t in range(n)])
        s.rings(R, mat, rect, [mix(col, (.25, .15, .35), .3), col, col], False, True, True)

    def tube(s, a, b, ra, rb, mat, rect, c0, c1, n=6, smooth=False, caps=True):
        a, b = V(a), V(b); d = (b - a).normalized(); x = d.cross(V((0, 0, 1)) if abs(d.z) < .9 else V((0, 1, 0))).normalized(); z = x.cross(d)
        s.rings([[p + (x*math.sin(t*math.tau/n) + z*math.cos(t*math.tau/n))*r for t in range(n)] for p, r in ((a, ra), (b, rb))],
                mat, rect, [c0, c1], smooth, caps, caps)

    def sheet(s, grid, mat, rect, cols, smooth=True):
        """grid[i][j] of points, u along i and v along j (0 is the top)."""
        I, J = len(grid), len(grid[0]); base = s.add([p for r in grid for p in r])
        for i in range(I - 1):
            for j in range(J - 1):
                q = [(i, j), (i, j+1), (i+1, j+1), (i+1, j)]
                s.face([base + a*J + b for a, b in q], [rect(a/(I-1), 1 - b/(J-1)) for a, b in q], [cols(a/(I-1), b/(J-1)) for a, b in q], mat, smooth)

def oval(y, rx, zf, zb, n=12, cx=0, cz=0, fold=0, gap=0):
    """Ring starting at the back and going round by +X. gap leaves the front open."""
    out = []
    for k in range(n):
        if gap: a = math.pi + gap + (math.tau - 2*gap) * k/(n-1)
        else: a = math.tau * k/n
        f = 1 + (fold if k % 2 else -fold)
        z = math.cos(a); out.append((cx + math.sin(a)*rx*f, y, cz + (z*zb if z > 0 else z*zf)*f))
    return out

class Sheet:
    """A 128 px texture with named areas."""
    def __init__(s, name, size=128, base='ffffff'):
        s.name, s.n = name, size; s.im = Image.new('RGB', (size, size), '#' + base); s.d = ImageDraw.Draw(s.im); s.r = {}
    def area(s, name, x, y, w, h, col):
        s.r[name] = (x, y, w, h); s.d.rectangle([x, y, x+w-1, y+h-1], fill='#' + col); return x, y, w, h
    def rect(s, name, rep=1):
        x, y, w, h = s.r[name]; e = .35
        def f(u, v):
            return ((x + e + min(max(u, 0), 1)*(w - 2*e))/s.n, 1 - (y + e + (1 - min(max(v, 0), 1))*(h - 2*e))/s.n)
        return f
    def finish(s, folder, grain=.05, colours=64, skip=()):
        a = np.asarray(s.im).astype(float); rng = np.random.default_rng(4)
        g = rng.normal(0, grain, a.shape[:2]) + np.repeat(np.repeat(rng.normal(0, grain*.7, (s.n//4, s.n//4)), 4, 0), 4, 1)
        s.im = Image.fromarray(np.clip(a * (1 + g[..., None]), 0, 255).astype('uint8')).quantize(colours, dither=0).convert('RGB')
        s.path = f'{folder}/{s.name}.png'; s.im.save(s.path)

def export(parts, sheets, path, glow=()):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    B = lambda p: V((p[0], -p[2], p[1])); mats = {}
    for key, sh in sheets.items():
        m = bpy.data.materials.new(key); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; m.use_backface_culling = False
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(sh.path); t.interpolation = 'Closest'
        c = nt.nodes.new('ShaderNodeVertexColor'); c.layer_name = 'Col'
        x = nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1
        nt.links.new(t.outputs[0], x.inputs[6]); nt.links.new(c.outputs[0], x.inputs[7]); nt.links.new(x.outputs[2], b.inputs['Base Color'])
        b.inputs['Roughness'].default_value = 1; b.inputs['Specular IOR Level'].default_value = 0
        if key in glow:
            nt.links.new(t.outputs[0], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 1
        mats[key] = m
    obs, tris = {}, 0
    for p in parts:
        if p.f:
            me = bpy.data.meshes.new(p.name); me.from_pydata([B(v) for v in p.v], [], [f[0] for f in p.f])
            uv = me.uv_layers.new(name='UVMap'); co = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); keys = []
            for poly, f in zip(me.polygons, p.f):
                if f[3] not in keys: keys.append(f[3]); me.materials.append(mats[f[3]])
                poly.material_index = keys.index(f[3]); poly.use_smooth = f[4]; tris += len(f[0]) - 2
                for li, u, c in zip(poly.loop_indices, f[1], f[2]): uv.data[li].uv = u; co.data[li].color = (*lin(c), 1)
            assert not me.validate(), p.name
        else: me = None
        o = bpy.data.objects.new(p.name, me); bpy.context.collection.objects.link(o); o.location = B(p.pos); obs[p.name] = o
        if p.parent: o.parent = obs[p.parent]
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_yup=True, export_vertex_color='MATERIAL', export_animations=False)
    print(path, tris, 'triangles', len(parts), 'parts')
