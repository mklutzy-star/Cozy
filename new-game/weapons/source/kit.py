"""Shapes for make_weapons.py: lofts, blades, tubes and discs with texture coordinates,
written to a .glb. Needs only numpy.

Everything is in metres. +Y is where a blade points, or up for what is shot, and -Z is where
its edge or its muzzle faces."""
import json
import struct

import numpy as np


def V(*at):
    return np.array(at, dtype=float)


def unit(way):
    return way / max(np.linalg.norm(way), 1e-9)


def turned(points, axis, degrees, about=(0, 0, 0)):
    """Points turned round an axis: "x", "y" or "z"."""
    a = np.radians(degrees)
    c, s = np.cos(a), np.sin(a)
    m = {"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis]
    about = np.array(about, dtype=float)
    return (np.asarray(points, dtype=float) - about) @ np.array(m).T + about


def oval(centre, wide, deep, sides, turn=0.0):
    """A ring round the Y axis."""
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False) + np.radians(turn)
    return np.array(centre, dtype=float) + np.stack([np.cos(a) * wide, np.zeros(sides), np.sin(a) * deep], 1)


class Part:
    """One mesh. `region` is always (x, y, wide, tall) in pixels of the picture."""

    def __init__(self, at=(0, 0, 0), hangs_on=""):
        """`at` is its joint, about which it turns, and `hangs_on` the part that takes it along."""
        self.side = 128
        self.at, self.hangs_on = np.array(at, dtype=float), hangs_on
        self.points, self.normals, self.uvs, self.shine = [], [], [], []

    def triangle(self, corners, uvs, normals=None, shine=0.0):
        a, b, c = (np.asarray(p, dtype=float) for p in corners)
        face = np.cross(b - a, c - a)
        if np.linalg.norm(face) < 1e-12:
            return
        face = unit(face)
        self.points += [a, b, c]
        self.normals += [face] * 3 if normals is None else [unit(np.asarray(n)) for n in normals]
        self.uvs += [np.asarray(uv, dtype=float) / self.side for uv in uvs]
        self.shine += [shine] * 3

    def quad(self, corners, uvs, normals=None, shine=0.0):
        for k in ((0, 1, 2), (0, 2, 3)):
            self.triangle([corners[n] for n in k], [uvs[n] for n in k], None if normals is None else [normals[n] for n in k], shine)

    def spot(self, region, u, v):
        """A place in a region. Kept half a pixel off its edge, so that no neighbour shows."""
        x, y, w, h = region
        return x + 0.05 + u * (w - 0.1), y + 0.05 + v * (h - 0.1)

    def loft(self, rings, region, smooth=True, caps=(True, True), along=None, round_=1.0, shine=0.0, cap_region=None):
        """Joins rings of points, first to last. The picture goes round them `round_` times, and
        from the first ring to the last once, or as `along` says for each."""
        rings = [np.asarray(ring, dtype=float) for ring in rings]
        n = len(rings[0])
        if along is None:
            far = np.cumsum([0.0] + [np.linalg.norm(rings[k + 1].mean(0) - rings[k].mean(0)) for k in range(len(rings) - 1)])
            along = far / max(far[-1], 1e-9)
        middle = [ring.mean(0) for ring in rings]
        soft = [[unit(ring[k] - middle[r]) for k in range(n)] for r, ring in enumerate(rings)]
        # Which way round the rings go decides which side is out.
        turn = sum(np.dot(np.cross(rings[0][k] - middle[0], rings[0][(k + 1) % n] - middle[0]), middle[-1] - middle[0]) for k in range(n))
        for r in range(len(rings) - 1):
            for k in range(n):
                j = (k + 1) % n
                a, b = (k / n * round_) % 1.0, ((k / n * round_) % 1.0) + round_ / n
                corners = [rings[r][k], rings[r][j], rings[r + 1][j], rings[r + 1][k]]
                uvs = [self.spot(region, a, along[r]), self.spot(region, min(b, 1.0), along[r]), self.spot(region, min(b, 1.0), along[r + 1]), self.spot(region, a, along[r + 1])]
                normals = [soft[r][k], soft[r][j], soft[r + 1][j], soft[r + 1][k]] if smooth else None
                if turn < 0:
                    corners, uvs = corners[::-1], uvs[::-1]
                    normals = normals[::-1] if normals else None
                self.quad(corners, uvs, normals, shine)
        for end, wanted in ((0, caps[0]), (-1, caps[1])):
            if wanted:
                self.fan(rings[end], cap_region or region, middle[end] - middle[1 if end == 0 else -2], shine)

    def fan(self, ring, region, out, shine=0.0):
        """Closes a ring with a flat face that looks `out`."""
        middle = ring.mean(0)
        wide = max(np.linalg.norm(ring - middle, axis=1).max(), 1e-9)
        a = unit(ring[0] - middle)
        b = unit(np.cross(out, a))
        place = lambda p: self.spot(region, 0.5 + 0.48 * np.dot(p - middle, a) / wide, 0.5 + 0.48 * np.dot(p - middle, b) / wide)
        for k in range(len(ring)):
            corners = [middle, ring[k], ring[(k + 1) % len(ring)]]
            if np.dot(np.cross(corners[1] - corners[0], corners[2] - corners[0]), out) < 0:
                corners[1], corners[2] = corners[2], corners[1]
            self.triangle(corners, [place(p) for p in corners], None, shine)

    def tube(self, path, radii, sides, region, smooth=True, caps=(True, True), shine=0.0, flat=1.0, side_way=None, round_=1.0):
        """A rod along a path. `flat` squeezes it the way that `side_way` doesn't point."""
        path = [np.asarray(p, dtype=float) for p in path]
        radii = [radii] * len(path) if np.isscalar(radii) else radii
        rings = []
        across = None
        for k, at in enumerate(path):
            ahead = unit(path[min(k + 1, len(path) - 1)] - path[max(k - 1, 0)])
            if across is None:
                across = np.asarray(side_way, dtype=float) if side_way is not None else (V(1, 0, 0) if abs(ahead[0]) < 0.9 else V(0, 0, 1))
            across = unit(across - ahead * np.dot(across, ahead))
            other = np.cross(ahead, across)
            a = np.linspace(0, 2 * np.pi, sides, endpoint=False) + np.pi / sides
            rings.append(at + (np.cos(a)[:, None] * across + np.sin(a)[:, None] * other * flat) * radii[k])
        self.loft(rings, region, smooth, caps, shine=shine, round_=round_)

    def blade(self, sections, region, shine=1.0, two_edged=False):
        """Two flat faces that meet in an edge and a back. Each section is (y, z of the edge,
        z of the back, half as thick as it is, where between edge and back it is thickest, how
        far along the picture). Across, the picture goes from the back on the left to the edge."""
        for side in (-1, 1):
            for one, other in zip(sections[:-1], sections[1:]):
                def row(s):
                    y, edge, back, thick, ridge, v = s
                    return [(V(0, y, edge), self.spot(region, 1.0, v)), (V(side * thick, y, edge + (back - edge) * ridge), self.spot(region, 0.0 if two_edged else 1.0 - ridge, v)),
                            (V(0 if two_edged else side * thick * 0.8, y, back), self.spot(region, 1.0 if two_edged else 0.0, v))]
                a, b = row(one), row(other)
                for k in range(2):
                    corners, uvs = zip(a[k], a[k + 1], b[k + 1], b[k])
                    corners, uvs = list(corners), list(uvs)
                    out = np.cross(corners[1] - corners[0], corners[2] - corners[0]) + np.cross(corners[2] - corners[0], corners[3] - corners[0])
                    if out[0] * side < 0:
                        corners, uvs = corners[::-1], uvs[::-1]
                    self.quad(corners, uvs, None, shine)
        if two_edged:
            return
        # The flat back.
        for one, other in zip(sections[:-1], sections[1:]):
            a, b = one[3] * 0.8, other[3] * 0.8
            corners = [V(a, one[0], one[2]), V(-a, one[0], one[2]), V(-b, other[0], other[2]), V(b, other[0], other[2])]
            uvs = [self.spot(region, 0.02, one[5]), self.spot(region, 0.08, one[5]), self.spot(region, 0.08, other[5]), self.spot(region, 0.02, other[5])]
            if np.cross(corners[1] - corners[0], corners[2] - corners[0])[2] < 0:
                corners, uvs = corners[::-1], uvs[::-1]
            self.quad(corners, uvs, None, shine)

    def box(self, low, high, region, shine=0.0, turn=None, along="y"):
        """`turn` is (axis, degrees, about). The picture runs along the way that `along` says."""
        lo, hi = np.asarray(low, dtype=float), np.asarray(high, dtype=float)
        corner = lambda n: V(hi[0] if n & 1 else lo[0], hi[1] if n & 2 else lo[1], hi[2] if n & 4 else lo[2])
        corners = np.array([corner(n) for n in range(8)])
        long = "xyz".index(along)
        flat = corners.copy()
        if turn:
            corners = turned(corners, *turn)
        for face in ((0, 1, 5, 4), (2, 6, 7, 3), (0, 2, 3, 1), (4, 5, 7, 6), (0, 4, 6, 2), (1, 3, 7, 5)):
            p = [corners[n] for n in face]
            q = [flat[n] for n in face]
            fixed = [k for k in range(3) if abs(q[0][k] - q[2][k]) < 1e-9 and abs(q[0][k] - q[1][k]) < 1e-9]
            free = [k for k in range(3) if k not in fixed]
            v_axis = long if long in free else free[0]
            u_axis = [k for k in free if k != v_axis][0]
            size = np.maximum(hi - lo, 1e-9)
            uvs = [self.spot(region, (c[u_axis] - lo[u_axis]) / size[u_axis], (c[v_axis] - lo[v_axis]) / size[v_axis]) for c in q]
            out = p[0] + p[1] + p[2] + p[3] - corners.mean(0) * 4
            if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), out) < 0:
                p, uvs = p[::-1], uvs[::-1]
            self.quad(p, uvs, None, shine)

    def shift(self, by):
        self.points = [p + np.asarray(by, dtype=float) for p in self.points]
        return self

    def turn(self, axis, degrees, about=(0, 0, 0)):
        self.points = list(turned(self.points, axis, degrees, about))
        self.normals = list(turned(self.normals, axis, degrees))
        return self


def write_glb(file, parts):
    """`parts` is {name: Part}. Each becomes a node with a mesh of that name. How much a place
    shines is in the second texture coordinates."""
    blob, views, accessors, meshes, nodes = b"", [], [], [], []

    def add(array, kind, target=34962):
        nonlocal blob
        array = np.asarray(array, dtype=np.uint32 if kind == "SCALAR" else np.float32)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": array.nbytes, "target": target})
        note = {"bufferView": len(views) - 1, "componentType": 5125 if kind == "SCALAR" else 5126, "count": len(array), "type": kind}
        if kind == "VEC3":
            note["min"], note["max"] = array.min(0).tolist(), array.max(0).tolist()
        accessors.append(note)
        blob += array.tobytes()
        return len(accessors) - 1

    for name, part in parts.items():
        # The same corner is only kept once.
        rows = np.hstack([np.round(np.array(part.points) - part.at, 5), np.round(np.array(part.normals), 3), np.round(np.array(part.uvs), 5), np.array(part.shine)[:, None]])
        kept, order = np.unique(rows, axis=0, return_inverse=True)
        # Godot and glTF both count corners anticlockwise from outside.
        glow = np.stack([kept[:, 8], np.zeros(len(kept))], 1)
        meshes.append({"name": name, "primitives": [{"attributes": {"POSITION": add(kept[:, :3], "VEC3"), "NORMAL": add(kept[:, 3:6], "VEC3"), "TEXCOORD_0": add(kept[:, 6:8], "VEC2"), "TEXCOORD_1": add(glow, "VEC2")}, "indices": add(order.reshape(-1), "SCALAR", 34963)}]})
        nodes.append({"name": name, "mesh": len(meshes) - 1, "translation": (part.at - (parts[part.hangs_on].at if part.hangs_on else 0)).tolist()})
        print("%-16s %4d triangles, %.2f x %.2f x %.2f m" % ((name, len(order) // 3) + tuple(np.ptp(kept[:, :3], axis=0))))
    names = list(parts)
    for name, part in parts.items():
        if part.hangs_on:
            nodes[names.index(part.hangs_on)].setdefault("children", []).append(names.index(name))
    note = json.dumps({"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [n for n, name in enumerate(names) if not parts[name].hangs_on]}], "nodes": nodes, "meshes": meshes,
                       "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}).encode()
    note += b" " * (-len(note) % 4)
    blob += b"\0" * (-len(blob) % 4)
    with open(file, "wb") as out:
        out.write(struct.pack("<III", 0x46546C67, 2, 28 + len(note) + len(blob)))
        out.write(struct.pack("<II", len(note), 0x4E4F534A) + note)
        out.write(struct.pack("<II", len(blob), 0x004E4942) + blob)
