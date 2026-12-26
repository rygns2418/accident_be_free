"""Bake Godot street strips to editable Roblox solids and compact sampled paths."""
from __future__ import annotations

import json
import math
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / ".work"
# Studs per metre. Separate the two measured coordinate systems and short stages.
SCALE = 3.5
ORIGINS = {"Station": (0, 0), "Home": (-3250, 0),
           "Alley": (-1000, 1100), "ThirdLane": (-500, 1100), "Ramp": (0, 1100),
           "Night": (500, 1100), "School": (1000, 1100), "Crossing": (1500, 1100)}


def add(a, b):
    return (a[0]+b[0], a[1]+b[1], a[2]+b[2])


def sub(a, b):
    return (a[0]-b[0], a[1]-b[1], a[2]-b[2])


def mul(a, s):
    return (a[0]*s, a[1]*s, a[2]*s)


def dot(a, b):
    return a[0]*b[0] + a[1]*b[1] + a[2]*b[2]


def cross(a, b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])


def unit(a):
    return mul(a, 1/max(math.hypot(*a), 1e-9))


def middle(a, b):
    return mul(add(a, b), .5)


def wedges(a, b, c, paint, depth):
    # Split at the altitude onto the longest edge. The two WedgeParts share
    # this edge, so even a sharply changing island retains its painted outline.
    a, b, c = max(((a, b, c), (c, a, b), (b, c, a)), key=lambda p: math.dist(p[0], p[1]))
    along = unit(sub(b, a))
    foot = add(a, mul(along, dot(sub(c, a), along)))
    up = unit(sub(c, foot))
    width = math.dist(foot, c)
    for end in a, b:
        length = math.dist(end, foot)
        if min(width, length) < .0029:
            continue
        right = cross(up, unit(sub(foot, end)))
        center = sub(middle(c, end), mul(right, math.copysign(depth*.5, right[1])))
        yield ["W", paint, "", *center, depth, width, length, *right, *up]


PAVEMENT = {"555456", "525152", "535254", "505254", "545456", "595758", "666462", "827565"}
SIDEWALK = {"b5ada2", "a1978a", "766e5a", "aaa69c"}


def strip(a, b, c, d, paint):
    # Matched parallel segments need just one pitched rectangle. Limit
    # overlap to a few mm to avoid gaps while keeping a clean dashed line.
    depth = .085 if paint in PAVEMENT else (.15 if paint in SIDEWALK else .008)
    x0, x1 = sub(d, a), sub(c, b)
    width = max(math.hypot(*x0), math.hypot(*x1))
    heading = sub(middle(b, c), middle(a, d))
    length = math.hypot(*heading)
    right = unit(add(x0, x1))
    if min(length, width) < .0029:
        return
    normal = unit(cross(right, heading))
    if normal[1] < 0:
        normal = mul(normal, -1)
    if math.dist(x0, x1) < .028 and abs(dot(heading, right)) < .009 and normal[1] > .9:
        center = sub(middle(middle(a, b), middle(c, d)), mul(normal, depth*.5))
        yield ["R", paint, "", *center, width, depth, length+.006, *right, *normal]
    else:
        yield from wedges(a, b, c, paint, depth)
        yield from wedges(a, c, d, paint, depth)


def strips(items):
    # Join collinear neighbours on the same layer. Do this before tessellating
    # to avoid thousands of extra primitives on the straight portions.
    open_ends = {}
    rows = []
    for kind, paint, tag, *v in items:
        if kind == "T":
            yield from wedges(v[:3], v[3:6], v[6:9], paint, .15)
        elif kind == "Q":
            a, b, c, d = (tuple(v[i:i+3]) for i in range(0, 12, 3))
            prev = open_ends.pop((paint, a, d), None)
            if prev is not None:
                p, _, _, q, _ = prev
                if (math.dist(p, b) < 42 and
                        math.dist(unit(sub(a, p)), unit(sub(b, a))) < .0007 and
                        math.dist(unit(sub(d, q)), unit(sub(c, d))) < .0007):
                    prev[1], prev[2] = b, c
                    open_ends[paint, b, c] = prev
                    continue
            rows.append([a, b, c, d, paint])
            open_ends[paint, b, c] = rows[-1]
        else:
            yield [kind, paint, tag, *v]
    for row in rows:
        yield from strip(*row)


def split_large(row):
    # Roblox BasePart size is limited to 2048 studs along any one axis.
    sizes = row[6:9]
    if max(sizes) * SCALE <= 2048:
        yield row
        return
    assert row[0] == "B" and row[9:15] == [1, 0, 0, 0, 1, 0]
    nx, nz = (math.ceil(sizes[i]*SCALE/2000) for i in (0, 2))
    for ix in range(nx):
        for iz in range(nz):
            cell = row.copy()
            cell[6], cell[8] = sizes[0]/nx, sizes[2]/nz
            cell[3] += (ix+.5-nx/2)*cell[6]
            cell[5] += (iz+.5-nz/2)*cell[8]
            yield cell


def compact(track):
    # Piecewise linear position and recommended speed. Preserve both sides of
    # every activation and turn-indicator edge, even on dead straight roads.
    keep = {0, len(track)-1}
    for i, sample in enumerate(track[1:], 1):
        if sample[4:6] != track[i-1][4:6]:
            keep.update((i-1, i))
    limits = sorted(keep)
    stack = list(zip(limits, limits[1:]))
    while stack:
        i, k = stack.pop()
        a, b = track[i], track[k]
        error, split = 0, i
        for j in range(i+1, k):
            p = track[j]
            f = (p[0]-a[0])/(b[0]-a[0])
            err = max(abs(p[n] - (a[n] + (b[n]-a[n])*f)) for n in (1, 2, 3, 6))
            if err > error:
                error, split = err, j
        if error > .018:
            keep.add(split)
            stack.extend(((i, split), (split, k)))
    return [track[i] for i in sorted(keep)]


def rounded(value):
    if isinstance(value, list):
        return [rounded(x) for x in value]
    if isinstance(value, dict):
        return {k: rounded(v) for k, v in value.items()}
    if isinstance(value, float):
        return int(value) if value.is_integer() else round(value, 5)
    return value


def encode(data):
    return json.dumps(data, ensure_ascii=False, separators=(",", ":"), allow_nan=False)


def sections(data):
    if "points" not in data:
        return lambda x, z: "Street"
    grid = defaultdict(list)
    points = data["points"][::10]
    for s, x, _, z, *_ in points:
        for u in range(math.floor(x/80)-1, math.floor(x/80)+2):
            for v in range(math.floor(z/80)-1, math.floor(z/80)+2):
                grid[u, v].append((x, z, s))

    def section(x, z):
        candidates = grid.get((math.floor(x/80), math.floor(z/80)))
        if not candidates:
            return "Skyline"
        s = min(candidates, key=lambda p: (p[0]-x)**2+(p[1]-z)**2)[2]
        return f"{int(s//100)*100:04d} m"
    return section


def export(name):
    data = json.loads((OUT/f"{name}.json").read_bytes())
    data["origin"] = ORIGINS[name]
    data["scale"] = SCALE
    assert data["key"] == name and len(data["walls"]) >= 30
    if name in ("Station", "Home"):
        assert len(data["fleet"]) >= 44 and len(data["lights"]) >= 21 and len(data["points"]) > 4400
        data["tracks"] = [compact(track) for track in data["tracks"]]
    (OUT/f"{name}.route").write_text(encode(rounded(data)), encoding="utf-8")
    chunks = defaultdict(list)
    section = sections(data)
    objects = json.loads((OUT/f"{name}.scene").read_bytes())
    for item in strips(objects):
        for piece in split_large(item):
            kind, paint, tag, x, y, z = piece[:6]
            assert abs(dot(piece[9:12],piece[12:15])) < .01 and len(paint) == 6
            if tag:
                band = "Signals"
            elif kind in ("R", "W") or (kind == "B" and piece[7] < .04):
                band = "Road"
            elif kind == "S":
                band = "Signs"
            elif kind == "O":
                band = "Trees"
            else:
                band = "Street"
            key = section(x,z)
            if key == "Street":
                key = "Scene"
            chunks[key,band].append(rounded(piece))
    count = sum(map(len,chunks.values()))
    assert count > 1000, name
    with (OUT/f"{name}.parts").open("w", encoding="utf-8") as f:
        for (key,band), rows in sorted(chunks.items()):
            for i in range(0, len(rows), 800):
                f.write(encode([key,band,rows[i:i+800]])+"\n")
    print(name, len(objects), "source shapes,", count, "parts,", len(data.get("fleet", [])), "vehicles")


if __name__ == "__main__":
    for key in sys.argv[1:] or ORIGINS:
        export(key)
