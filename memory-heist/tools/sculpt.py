"""Sculpts the characters from distance functions and writes them as .glb files.

Every part is a formula: spheres, capsules and ellipsoids blended together.
A surface-nets pass turns each formula into a smooth mesh.
Run: python3 tools/sculpt.py   (needs numpy)
"""
import json
import pathlib
import struct
import numpy as np

OUT = pathlib.Path(__file__).resolve().parent.parent / "models"
V = lambda *a: np.array(a, dtype=np.float64)


# --- distance functions, p is an (n, 3) array ---
def ball(p, c, r):
    return np.linalg.norm(p - V(*c), axis=1) - r


def egg(p, c, r):
    q = p - V(*c)
    r = V(*r)
    a = np.linalg.norm(q / r, axis=1)
    b = np.linalg.norm(q / (r * r), axis=1)
    return a * (a - 1.0) / np.maximum(b, 1e-9)


def cone(p, a, b, ra, rb):
    """Capsule whose radius goes from ra to rb."""
    a, b = V(*a), V(*b)
    d = b - a
    t = np.clip(((p - a) @ d) / (d @ d), 0.0, 1.0)
    return np.linalg.norm(p - a - t[:, None] * d, axis=1) - (ra + (rb - ra) * t)


def box(p, c, half, r):
    q = np.abs(p - V(*c)) - (V(*half) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r


def ring(p, c, radius, thick, squash=(1, 1, 1)):
    q = (p - V(*c)) / V(*squash)
    flat = np.hypot(q[:, 0], q[:, 2]) - radius
    return np.hypot(flat, q[:, 1]) - thick


def join(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def cut(a, b, k):
    return -join(-a, b, k)


def mirror(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


# --- surface nets ---
def gradient(f, p, e=1e-3):
    g = np.empty_like(p)
    for i in range(3):
        d = np.zeros(3)
        d[i] = e
        g[:, i] = f(p + d) - f(p - d)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def mesh(f, lo, hi, step):
    lo, hi = V(*lo), V(*hi)
    n = np.ceil((hi - lo) / step).astype(int) + 1
    axes = [lo[i] + np.arange(n[i]) * step for i in range(3)]
    grid = np.stack(np.meshgrid(*axes, indexing="ij"), -1).reshape(-1, 3)
    values = np.concatenate([f(part) for part in np.array_split(grid, max(1, len(grid) // 400000))]).reshape(n)
    inside = values < 0
    cells = np.zeros(n - 1, int)
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    for i, j, k in corners:
        cells += inside[i:n[0] - 1 + i, j:n[1] - 1 + j, k:n[2] - 1 + k]
    active = np.argwhere((cells > 0) & (cells < 8))
    total = np.zeros((len(active), 3))
    count = np.zeros(len(active))
    for a in corners:
        for axis in range(3):
            if a[axis]:
                continue
            b = list(a)
            b[axis] = 1
            va = values[tuple((active + a).T)]
            vb = values[tuple((active + b).T)]
            hit = (va < 0) != (vb < 0)
            t = np.where(hit, va / np.where(hit, va - vb, 1), 0)
            point = active + V(*a)
            point[:, axis] += t
            total[hit] += point[hit]
            count[hit] += 1
    verts = lo + total / count[:, None] * step
    for _ in range(2):
        d = f(verts)
        verts -= gradient(f, verts) * np.clip(d, -step * 0.5, step * 0.5)[:, None]
    index = np.full(n - 1, -1)
    index[tuple(active.T)] = np.arange(len(active))
    faces = []
    for axis in range(3):
        u, w = (axis + 1) % 3, (axis + 2) % 3
        sl_a = [slice(1, m - 1) for m in n]
        sl_b = list(sl_a)
        sl_a[axis] = slice(0, n[axis] - 1)
        sl_b[axis] = slice(1, n[axis])
        ia, ib = inside[tuple(sl_a)], inside[tuple(sl_b)]
        for flip in (False, True):
            where = np.argwhere((ia & ~ib) if not flip else (~ia & ib))
            if not len(where):
                continue
            base = where + 1
            base[:, axis] -= 1
            quad = []
            for du, dw in ((0, 0), (1, 0), (1, 1), (0, 1)):
                c = base.copy()
                c[:, u] -= du
                c[:, w] -= dw
                quad.append(index[tuple(c.T)])
            a, b, c, d = quad
            if flip:
                b, d = d, b
            faces += [np.stack([a, b, c], 1), np.stack([a, c, d], 1)]
    return verts.astype("<f4"), gradient(f, verts).astype("<f4"), np.concatenate(faces).astype("<u4")


def write_glb(name, parts):
    blob, views, accessors, meshes, nodes = b"", [], [], [], []

    def add(data, target, kind, component, count, **extra):
        nonlocal blob
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes, "target": target})
        accessors.append({"bufferView": len(views) - 1, "componentType": component, "count": count, "type": kind, **extra})
        blob += data.tobytes()
        return len(accessors) - 1

    total = 0
    for label, (v, normal, tri) in parts.items():
        p = add(v, 34962, "VEC3", 5126, len(v), min=v.min(0).tolist(), max=v.max(0).tolist())
        q = add(normal, 34962, "VEC3", 5126, len(normal))
        t = add(tri.reshape(-1), 34963, "SCALAR", 5125, tri.size)
        meshes.append({"name": label, "primitives": [{"attributes": {"POSITION": p, "NORMAL": q}, "indices": t}]})
        nodes.append({"name": label, "mesh": len(meshes) - 1})
        total += len(tri)
    head = json.dumps({"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
                       "nodes": nodes, "meshes": meshes, "accessors": accessors, "bufferViews": views,
                       "buffers": [{"byteLength": len(blob)}]}).encode()
    head += b" " * (-len(head) % 4)
    size = 12 + 8 + len(head) + 8 + len(blob)
    (OUT / name).write_bytes(struct.pack("<III", 0x46546C67, 2, size) + struct.pack("<II", len(head), 0x4E4F534A) + head
                             + struct.pack("<II", len(blob), 0x004E4942) + blob)
    print(f"{name}: {len(parts)} parts, {total} triangles, {size // 1024} KB")


# --- Deniz. The head is about one unit in radius and faces +Z ---
def skin(p):
    q = mirror(p)
    d = egg(p, (0, 0.05, 0), (0.90, 0.95, 0.86))
    d = join(d, egg(q, (0.40, -0.36, 0.36), (0.42, 0.38, 0.42)), 0.30)
    d = join(d, egg(p, (0, -0.66, 0.30), (0.34, 0.24, 0.32)), 0.28)
    d = cut(d, egg(q, (0.36, 0.09, 0.98), (0.27, 0.28, 0.20)), 0.14)
    d = join(d, egg(p, (0, -0.17, 0.90), (0.125, 0.105, 0.13)), 0.10)
    ear = cut(egg(q, (0.92, -0.06, 0.04), (0.13, 0.24, 0.17)), egg(q, (1.02, -0.05, 0.13), (0.07, 0.14, 0.09)), 0.05)
    d = join(d, ear, 0.07)
    return join(d, cone(p, (0, -0.8, -0.05), (0, -1.35, -0.08), 0.30, 0.33), 0.12)


def lock(root, bend, tip, r):
    """One lock of hair: a curve that thins out toward its tip."""
    root, bend, tip = V(*root), V(*bend), V(*tip)
    t = np.linspace(0, 1, 14)[:, None]
    line = (1 - t) ** 2 * root + 2 * t * (1 - t) * bend + t ** 2 * tip
    size = r * (1 - t[:, 0] ** 1.7) + 0.012
    return line, size


rng = np.random.default_rng(11)
LOCKS = []
# Fringe: parted on one side, swept down across the forehead.
for i, x in enumerate(np.linspace(-0.66, 0.70, 6)):
    drop = 0.62 - 0.30 * x * x + 0.11 * (i % 2)
    LOCKS.append(lock((x * 0.72 - 0.14, 0.86 - 0.12 * x * x, 0.40), (x * 0.95 - 0.12, 0.98 - 0.16 * x * x, 0.86 - 0.22 * x * x),
                      (x + 0.20, drop, 0.95 - 0.42 * x * x), 0.215))
# Crown: tousled, rising up and over to the other side.
for row, (z, height) in enumerate(((0.44, 1.26), (0.24, 1.44), (0.04, 1.52))):
    for x in np.linspace(-0.56, 0.56, 5 - row % 2):
        j = rng.uniform(-0.13, 0.13, 3)
        LOCKS.append(lock((x * 0.9, 0.74 - 0.2 * x * x, z), (x * 1.02 - 0.04 + j[0], height - 0.12 - 0.35 * x * x, z + 0.16),
                          (x * 1.25 + 0.26 + j[1], height - 0.42 * x * x + j[2], z + 0.34), 0.25))
for side in (-1, 1):
    LOCKS.append(lock((side * 0.76, 0.50, 0.30), (side * 0.93, 0.24, 0.42), (side * 0.86, -0.16, 0.46), 0.15))
    LOCKS.append(lock((side * 0.78, 0.40, 0.12), (side * 0.98, 0.20, 0.22), (side * 0.93, -0.02, 0.30), 0.16))


def hair(p):
    d = egg(p, (0, 0.20, -0.10), (0.95, 0.90, 0.88))
    d = cut(d, egg(p, (0, -0.30, 0.72), (0.86, 0.96, 0.82)), 0.06)
    for line, size in LOCKS:
        one = np.full(len(p), 9.0)
        for k in range(len(line) - 1):
            one = join(one, cone(p, line[k], line[k + 1], size[k], size[k + 1]), 0.03)
        d = join(d, one, 0.035)
    return d


def hood(p):
    center = (0, 0.02, -0.26)
    shell = np.maximum(egg(p, center, (1.24, 1.30, 1.10)), -egg(p, center, (1.08, 1.14, 0.95)))
    d = cut(shell, egg(p, (0, 0.10, 0.92), (1.02, 1.24, 1.04)), 0.10)
    d = cut(d, box(p, (0, -1.9, 0), (2, 0.75, 2), 0.05), 0.08)
    collar = ring(p, (0, -1.12, -0.08), 0.62, 0.19, (1.0, 1.0, 0.85))
    return join(d, cut(collar, box(p, (0, -1.1, 0.8), (0.16, 0.5, 0.5), 0.05), 0.08), 0.16)


def brow(p):
    return np.minimum(cone(p, (-0.19, -0.02, 0), (0.02, 0.05, 0.02), 0.045, 0.062), cone(p, (0.02, 0.05, 0.02), (0.22, -0.03, -0.09), 0.062, 0.022))


def torso(p):
    d = join(egg(p, (0, -1.72, 0), (0.70, 0.56, 0.48)), egg(p, (0, -2.25, 0), (0.70, 0.52, 0.50)), 0.30)
    return d


def shirt(p):
    return np.maximum(torso(p) + 0.05, np.abs(p[:, 0]) - 0.30)


def jacket(p):
    d = np.maximum(torso(p), -(torso(p) + 0.12))
    gap = 0.12 + 0.10 * np.clip(-1.3 - p[:, 1], 0, 1.0)
    wedge = np.maximum(np.abs(p[:, 0]) - gap, -p[:, 2])
    d = cut(d, wedge, 0.05)
    folds = 0.012 * np.sin(p[:, 1] * 15 + p[:, 0] * 5) * np.clip(np.abs(p[:, 0]) * 2 - 0.4, 0, 1)
    return d + folds


def hem(p):
    d = np.maximum(np.abs(torso(p) + 0.01) - 0.065, np.abs(p[:, 1] + 2.60) - 0.10)
    return cut(d, np.maximum(np.abs(p[:, 0]) - 0.22, -p[:, 2]), 0.04)


def strings(p):
    q = mirror(p)
    return np.minimum(cone(q, (0.23, -1.18, 0.50), (0.25, -1.72, 0.55), 0.026, 0.026), cone(q, (0.25, -1.72, 0.55), (0.25, -1.83, 0.55), 0.040, 0.034))


# Limbs hang from their own pivot at the origin.
def sleeve(p):
    d = join(ball(p, (0, 0, 0), 0.25), cone(p, (0, -0.05, 0), (0, -0.78, 0.02), 0.235, 0.20), 0.1)
    return d + 0.014 * np.sin(p[:, 1] * 17 + p[:, 0] * 4)


def cuff(p):
    return cone(p, (0, -0.86, 0.02), (0, -0.94, 0.02), 0.175, 0.17)


def hand(p):
    d = egg(p, (0, -1.10, 0.03), (0.13, 0.16, 0.15))
    return join(d, cone(p, (0, -1.02, 0.12), (0, -1.12, 0.20), 0.055, 0.05), 0.05)


def leg(p):
    return join(cone(p, (0, 0.05, 0), (0, -0.95, 0), 0.30, 0.225), ring(p, (0, -1.02, 0), 0.19, 0.07), 0.06)


def shoe(p):
    d = join(egg(p, (0, -1.20, 0.16), (0.23, 0.17, 0.38)), ball(p, (0, -1.10, -0.03), 0.20), 0.12)
    return np.maximum(d, -(p[:, 1] + 1.31))


def sole(p):
    d = egg(p, (0, -1.31, 0.13), (0.26, 0.30, 0.43))
    return np.maximum(d, np.abs(p[:, 1] + 1.325) - 0.05) - 0.012


# --- The Forgetting: a hooded wisp with a ragged tail ---
def shade(p):
    d = join(egg(p, (0, 1.55, 0), (0.50, 0.52, 0.46)), cone(p, (0, 1.2, 0), (0, 0.55, -0.05), 0.46, 0.60), 0.25)
    turn = np.arctan2(p[:, 2], p[:, 0])
    ragged = 0.35 + 0.17 * np.sin(turn * 5) + 0.09 * np.sin(turn * 9 + 1)
    d = np.maximum(d, ragged - p[:, 1])
    d = join(d, cone(p, (0, 1.95, -0.10), (0.10, 2.42, -0.48), 0.20, 0.02), 0.22)
    for s in (-1, 1):
        d = join(d, cone(p, (s * 0.45, 1.05, 0.05), (s * 0.82, 0.72, 0.48), 0.15, 0.03), 0.12)
    return cut(d, egg(p, (0, 1.50, 0.50), (0.33, 0.34, 0.28)), 0.07)


# --- Memory: the dog ---
def dog(p):
    q = mirror(p)
    d = egg(p, (0, 0.42, -0.05), (0.24, 0.24, 0.38))
    d = join(d, cone(p, (0, 0.5, 0.22), (0, 0.80, 0.34), 0.17, 0.15), 0.1)
    d = join(d, egg(p, (0, 0.92, 0.40), (0.25, 0.23, 0.24)), 0.08)
    d = join(d, egg(p, (0, 0.85, 0.63), (0.12, 0.10, 0.14)), 0.06)
    for z in (0.18, -0.28):
        d = join(d, cone(q, (0.14, 0.35, z), (0.14, 0.08, z), 0.085, 0.08), 0.05)
        d = join(d, egg(q, (0.14, 0.06, z + 0.04), (0.09, 0.06, 0.12)), 0.03)
    return join(d, cone(p, (0, 0.52, -0.38), (0.08, 0.86, -0.58), 0.07, 0.03), 0.05)


def dog_ears(p):
    q = mirror(p)
    return egg(q, (0.27, 0.87, 0.36), (0.075, 0.21, 0.13))


def rounded(p):
    return box(p, (0, 0, 0), (0.5, 0.5, 0.5), 0.10)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    write_glb("deniz.glb", {
        "skin": mesh(skin, (-1.3, -1.6, -1.1), (1.3, 1.2, 1.25), 0.035),
        "hair": mesh(hair, (-1.4, -0.5, -1.3), (1.6, 1.8, 1.35), 0.028),
        "hood": mesh(hood, (-1.5, -1.6, -1.6), (1.5, 1.6, 1.0), 0.040),
        "brow": mesh(brow, (-0.32, -0.16, -0.2), (0.32, 0.2, 0.16), 0.018),
        "shirt": mesh(shirt, (-0.5, -3.0, -0.7), (0.5, -1.0, 0.7), 0.035),
        "jacket": mesh(jacket, (-0.9, -3.0, -0.7), (0.9, -1.0, 0.7), 0.032),
        "hem": mesh(hem, (-0.9, -2.85, -0.7), (0.9, -2.4, 0.7), 0.032),
        "strings": mesh(strings, (-0.36, -1.95, 0.40), (0.36, -1.08, 0.64), 0.014),
        "sleeve": mesh(sleeve, (-0.35, -1.15, -0.35), (0.35, 0.35, 0.35), 0.035),
        "cuff": mesh(cuff, (-0.25, -1.2, -0.25), (0.25, -0.6, 0.3), 0.03),
        "hand": mesh(hand, (-0.25, -1.35, -0.25), (0.25, -0.85, 0.35), 0.025),
        "leg": mesh(leg, (-0.4, -1.3, -0.4), (0.4, 0.45, 0.4), 0.04),
        "shoe": mesh(shoe, (-0.35, -1.45, -0.4), (0.35, -0.8, 0.65), 0.035),
        "sole": mesh(sole, (-0.35, -1.5, -0.45), (0.35, -1.2, 0.65), 0.03),
    })
    write_glb("shade.glb", {"shade": mesh(shade, (-1.0, -0.05, -0.85), (1.0, 2.6, 0.85), 0.045)})
    write_glb("memories.glb", {
        "dog": mesh(dog, (-0.4, -0.05, -0.75), (0.4, 1.25, 0.9), 0.028),
        "dog_ears": mesh(dog_ears, (-0.45, 0.6, 0.15), (0.45, 1.15, 0.6), 0.025),
        "block": mesh(rounded, (-0.6, -0.6, -0.6), (0.6, 0.6, 0.6), 0.075),
    })
