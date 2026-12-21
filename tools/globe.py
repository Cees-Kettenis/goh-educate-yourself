"""Rasterise Natural Earth IDs for the World Tour sphere and its pick buffer."""

import itertools
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import cKDTree
from shapely import LineString
from world import codes, read, save

width, height = 4096, 2048
# Oversample only during generation. Store the signed distance to the coast
# and the distance to land borders alongside the exact country ID.
scale = 5
sheet = Image.new("L", (width * scale, height * scale))
edges = {}
neighbours = set()
draw = ImageDraw.Draw(sheet)
centres = {}
features = read("../nlsources/ne10.json")["features"]


def project(lon, lat, factor=1):
    return (
        int((lon + 180) / 360 * width * factor),
        int((90 - lat) / 180 * height * factor),
    )


# Draw the smallest territories last so larger neighbours cannot swallow them.
for feature in sorted(features, key=lambda f: f["properties"]["POP_EST"], reverse=True):
    props = feature["properties"]
    code = props["ISO_A2_EH"]
    geometry = feature["geometry"]
    polygons = (
        geometry["coordinates"]
        if geometry["type"] == "MultiPolygon"
        else [geometry["coordinates"]]
    )
    index = codes.index(code) + 1 if code in codes else 255
    if index != 255:
        centres.setdefault(code, [props["LABEL_X"], props["LABEL_Y"]])
    for polygon in polygons:
        for i, ring in enumerate(polygon):
            draw.polygon(
                [project(*p[:2], scale) for p in ring], fill=index if not i else 0
            )
            if index == 255:
                continue
            for a, b in itertools.pairwise(ring):
                edge = tuple(sorted((tuple(a), tuple(b))))
                other = edges.setdefault(edge, code)
                if other != code:
                    neighbours.add("".join(sorted((code, other))))

# Some borders belong to overseas territories far from the two map pins.
neighbours -= {"BRFR", "FRSR", "ESMA", "BNMY", "IDMY", "IDPG", "IDTL", "GBIE"}
neighbours.add("MYSG")  # The Johor–Singapore Causeway connects these pins.
del edges

# Use the capital island for widely scattered archipelagos.
centres.update(
    MY=[101.7, 3.14],
    KI=[172.98, 1.42],
    FM=[158.16, 6.92],
    MH=[171.38, 7.12],
    TV=[179.2, -8.52],
    FJ=[178.44, -18.14],
    ID=[110, -7],
    NZ=[175.28, -37.79],
    MV=[73.5, 4.17],
)
assert set(codes) == set(centres)
# Snap each pin to the centre of a land pixel. Tiny islands near the edge
# of their source polygon may otherwise round to sea or a neighbouring state.
ids = np.array(sheet)
half = scale // 2
pins = ids[half::scale, half::scale]
for index, key in enumerate(codes, 1):
    col, row = project(*centres[key])
    if pins[row, col] != index:
        nearby = [
            (dx * dx + dy * dy, col + dx, row + dy)
            for dy in range(-16, 17)
            for dx in range(-16, 17)
            if pins[row + dy, (col + dx) % width] == index
        ]
        if nearby:
            _, col, row = min(nearby)
        else:
            assert pins[row, col] in (0, 255) or key in ("VA", "MC"), key
            ids[row * scale : (row + 1) * scale, col * scale : (col + 1) * scale] = (
                index
            )
    centres[key] = [(col + 0.5) / width * 360 - 180, 90 - (row + 0.5) / height * 180]


def distances(coast):
    # Find subpixel boundaries once, including the date line. Query just a
    # narrow band around them so the flat interiors compress to solid colours.
    points = []
    for axis in (0, 1):
        other = np.roll(ids, 1, axis)
        mask = (
            (ids == 0) != (other == 0)
            if coast
            else (ids != other) & (ids != 0) & (other != 0)
        )
        mask[0] = False
        coords = np.argwhere(mask).astype(float)
        coords[:, axis] -= 0.5
        points.append((coords - half) / scale)
    tree = cKDTree(np.concatenate(points))
    result = np.empty((height, width), dtype=float)
    for y in range(0, height, 64):
        grid = np.indices((64, width)).reshape(2, -1).T + (y, 0)
        d, _ = tree.query(grid, distance_upper_bound=4, workers=4)
        result[y : y + 64] = np.minimum(d, 4).reshape(64, width)
    return result


shore = distances(True)
shore[pins == 0] *= -1
border = distances(False)
# Extend the nearest land colour a fraction beyond the coast. The shader
# interpolates distances, never the categorical ID in the red channel.
land = np.argwhere(pins != 0)
water = np.argwhere((pins == 0) & (shore > -1.5))
nearest = cKDTree(land).query(water)[1]
colours = pins.copy()
colours[tuple(water.T)] = pins[tuple(land[nearest].T)]
rgb = np.stack((colours, 128 + shore * 31, border * 63), axis=2)
Image.fromarray(rgb.round().astype("uint8")).save(
    Path("art/globe_ids.png"), optimize=True
)
save("globe.json", {k: [round(float(v), 4) for v in centres[k]] for k in codes})


def walking_route(pair):
    # Plan a short path on the two countries. Keep a small margin for
    # winding coastlines, and make shortcuts through water expensive.
    a, b = pair[:2], pair[2:]
    start, end = np.array([project(*centres[c]) for c in (a, b)])
    stride = max(1, int(np.linalg.norm(start - end) / 170))
    low = np.maximum(np.minimum(start, end) - 50 * stride, 0)
    high = np.minimum(np.maximum(start, end) + 50 * stride, [width, height])
    x, y = low
    area = pins[y : high[1] : stride, x : high[0] : stride]
    weights = np.where(area == 0, 12.0, 4.0)
    weights[(area == codes.index(a) + 1) | (area == codes.index(b) + 1)] = 1.0
    # Stay inland where possible so simplifying a path won't cut across bays.
    depth = shore[y : high[1] : stride, x : high[0] : stride]
    weights += np.maximum(0.0, 3.0 - depth) * 0.35
    # Eight directions with longitude scaled to local distances.
    lon_scale = np.cos(np.radians((centres[a][1] + centres[b][1]) / 2))
    cells = np.arange(area.size).reshape(area.shape)
    edges = []
    for dx, dy in [(0, 1), (1, 0), (1, 1), (-1, 1)]:
        src = cells[
            : cells.shape[0] - dy, max(-dx, 0) : cells.shape[1] - max(dx, 0)
        ].ravel()
        dst = src + cells.shape[1] * dy + dx
        cost = (weights.flat[src] + weights.flat[dst]) * np.hypot(dx * lon_scale, dy)
        edges.append((src, dst, cost))
    src, dst, cost = map(np.concatenate, zip(*edges))
    graph = csr_matrix((cost, (src, dst)), shape=(cells.size, cells.size))
    first, last = (
        cells[tuple(((point - low) // stride)[::-1])] for point in (start, end)
    )
    _, prev = dijkstra(graph, directed=False, indices=first, return_predecessors=True)
    path = [last]
    while path[-1] != first:
        path.append(prev[path[-1]])
    points = np.array(np.unravel_index(path[::-1], area.shape))[::-1].T * stride + low
    points[0], points[-1] = start, end
    line = LineString(points).simplify(max(1.5, stride * 2))
    return [
        [
            round((u + 0.5) * 360 / width - 180, 4),
            round(90 - (v + 0.5) * 180 / height, 4),
        ]
        for u, v in list(line.coords)[1:-1]
    ]


save("neighbours.json", {pair: walking_route(pair) for pair in sorted(neighbours)})
