"""Small glTF helpers: pack a .gltf + files into one .glb, count triangles, read texture sizes (no third-party code)."""
import json, os, struct, urllib.parse


def pack(gltf_path, glb_path):
    base = os.path.dirname(gltf_path)
    g = json.load(open(gltf_path))
    blob = bytearray()

    def add(b):
        while len(blob) % 4: blob.append(0)
        o = len(blob); blob.extend(b); return o
    offs = []
    for b in g.get("buffers", []):
        data = open(os.path.join(base, urllib.parse.unquote(b["uri"])), "rb").read()[: b["byteLength"]]
        offs.append(add(data))
    for v in g.get("bufferViews", []):
        v["byteOffset"] = v.get("byteOffset", 0) + offs[v["buffer"]]; v["buffer"] = 0
    for im in g.get("images", []):
        u = im.pop("uri", None)
        if u is None or u.startswith("data:"):
            if u: im["uri"] = u
            continue
        data = open(os.path.join(base, urllib.parse.unquote(u)), "rb").read()
        o = add(data)
        g.setdefault("bufferViews", []).append({"buffer": 0, "byteOffset": o, "byteLength": len(data)})
        im["bufferView"] = len(g["bufferViews"]) - 1
        im["mimeType"] = "image/png" if data[:4] == b"\x89PNG" else "image/jpeg"
        im.setdefault("name", os.path.splitext(os.path.basename(u))[0])
    while len(blob) % 4: blob.append(0)
    g["buffers"] = [{"byteLength": len(blob)}]
    js = json.dumps(g, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(glb_path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
        f.write(struct.pack("<II", len(blob), 0x004E4942)); f.write(blob)


def read_glb(p):
    b = open(p, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), b[20 + n + 8:]


def jpg_png_size(d):
    if d[:8] == b"\x89PNG\r\n\x1a\n": return struct.unpack(">II", d[16:24])
    i = 2
    while i < len(d) - 9:
        if d[i] != 0xFF: i += 1; continue
        m = d[i + 1]
        if m in (0xC0, 0xC1, 0xC2): return struct.unpack(">HH", d[i + 5:i + 9])[::-1]
        i += 2 + struct.unpack(">H", d[i + 2:i + 4])[0]
    return None


def stats(p):
    g, blob = read_glb(p)
    acc = g.get("accessors", [])
    mesh_tris = []
    for m in g.get("meshes", []):
        t = 0
        for pr in m["primitives"]:
            if pr.get("mode", 4) == 4:
                t += (acc[pr["indices"]]["count"] if "indices" in pr else acc[pr["attributes"]["POSITION"]]["count"]) // 3
        mesh_tris.append(t)
    used = [0] * len(mesh_tris)
    for n in g.get("nodes", []):
        if "mesh" in n: used[n["mesh"]] += 1
    tex = []
    for im in g.get("images", []):
        if "bufferView" in im:
            v = g["bufferViews"][im["bufferView"]]
            s = jpg_png_size(blob[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]])
            if s: tex.append(max(s))
    return dict(tris_unique=sum(mesh_tris), tris_placed=sum(t * max(u, 0) for t, u in zip(mesh_tris, used)), meshes=len(mesh_tris), nodes=sum(1 for n in g.get("nodes", []) if "mesh" in n), materials=len(g.get("materials", [])), images=len(tex), tex_max=max(tex) if tex else 0, animations=len(g.get("animations", [])), mb=round(os.path.getsize(p) / 1e6, 1))
