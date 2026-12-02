#!/usr/bin/env python3
"""The cloth's compute shaders (game/src/anim/cloth_kernels.gd) as C++ (for the processor) or as Metal's language, word for word: the text is the same,
only names of types and the numbers' spelling change. So the cloth can be worked out where no window can be opened, and looked at elsewhere.

  .venv/bin/python -I tools/char/cloth_cpu/kernels.py [GAME_DIR] --frames FRAMES.bin [--kernels FILE.gd] [--out DIR] [--metal FILE]

Writes DIR/kernels.hpp and DIR/cloth.bin (the game's, with the lists ClothSim adds to it, as game/tests/cloth_frames.gd wrote them into FRAMES.bin) and
builds DIR/cloth_cpu (clang++); with --metal only FILE, the kernels in Metal's language for cloth_gpu.mm. GAME_DIR: game or a work/snap/NAME (default
game). DIR: work/hero_r1/cpu. Then  DIR/cloth_cpu DIR/cloth.bin FRAMES.bin OUT.bin"""
import json, os, re, struct, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
BUFS = ["stat", "idx", "shp", "tanc", "fr", "T0", "T1", "TS", "XA", "XB", "XC", "V", "NX", "GP"]
KERNELS = ["skin", "lay", "normals", "gap", "predict", "solve", "final", "mend", "cover", "out"]


def header(path):
    b = open(path, "rb"); n = struct.unpack("<I", b.read(4))[0]; h = json.loads(b.read(n)); b.close()
    return h


def lists(path, frames, to):
    """cloth.bin with what ClothSim puts behind its lists when it is loaded (cloth_frames.gd has written that down)"""
    import numpy as np
    b = open(path, "rb"); n = struct.unpack("<I", b.read(4))[0]; h = json.loads(b.read(n)); raw = b.read(); z = h["sizes"]; e = int(z["stat"]) + int(z["idx"])
    f = open(frames, "rb"); n = struct.unpack("<I", f.read(4))[0]; q = json.loads(f.read(n)); more = np.array(q.get("more", []), np.uint32).tobytes()
    h["idx_at"] = dict(h["idx_at"], **{k: int(v) for k, v in q.get("more_at", {}).items()}); h["sizes"] = dict(z, idx=int(z["idx"]) + len(more)); j = json.dumps(h).encode(); j += b" " * (-len(j) % 4)
    open(to, "wb").write(struct.pack("<I", len(j)) + j + raw[:e] + more + raw[e:])


def sources(gd, head, tw=128):
    """kernel -> GLSL without its declarations (as ClothKernels.source makes it), and which buffers it uses"""
    head = dict(head, b_shirt=len(head["bones"]))                         # (ClothSim adds that one bone: the hips as the shirt hangs on them)
    s = open(gd).read(); env = {m.group(1): m.group(2) for m in re.finditer(r'const (\w+) := """\n?(.*?)"""', s, re.S)}
    d = {}
    for nm in ("USES", "READS", "COUNTS", "TABLES"):
        m = re.search(r"const %s := (\{.*?\})\n" % nm, s, re.S) if nm in ("COUNTS", "TABLES") else re.search(r"const %s := (\{.*?\n\})" % nm, s, re.S)
        d[nm] = eval(m.group(1))
    body = eval(re.search(r"var body: String = (\{.*\})\[kernel\]", s).group(1), dict(env))
    rows = (int(head["render"]) + tw - 1) // tw; out = {}
    for k in body:
        t = "".join("#define %s %du\n" % (n, int(head[v])) for n, v in d["COUNTS"].items() if v in head)
        t += "".join("#define %s %du\n" % (n, int(head["idx_at"][v])) for n, v in d["TABLES"].items() if v in head["idx_at"])
        t += "#define TW %du\n#define ROWS %du\n#define BUNCHES 32u\n" % (tw, rows)
        if k == "final":
            t += "#define FINAL\n"
        out[k] = (t + re.sub(r"layout\(push_constant.*?\n", "", env["COMMON"]) + body[k], d["USES"][k], d["READS"][k])
    return out


def spell(t, metal=False):
    """GLSL -> clang's C++ (or Metal's)"""
    t = re.sub(r"(?<![\w.])(\d+\.\d*(?:[eE][-+]?\d+)?|\.\d+(?:[eE][-+]?\d+)?|\d+[eE][-+]?\d+)(?![\w.])", r"\1f", t)
    for a, b in (("vec2", "mk2"), ("vec3", "mk3"), ("vec4", "mk4"), ("ivec2", "imk2"), ("ivec3", "imk3"), ("mat3", "mkm3")):
        t = re.sub(r"\b%s\(" % a, "%s(" % b, t)
    ref = "thread " if metal else ""
    t = re.sub(r"\b(?:inout|out) (float|vec3)\s+(\w+)", r"%s\1 &\2" % ref, t)
    t = t.replace("findLSB(", "ctz(") if metal else t.replace("findLSB(", "__builtin_ctz(")
    t = t.replace("void main()", "void main_()").replace("gl_GlobalInvocationID.x", "gid_")
    return t


def metal(gd, head):
    """one kernel function for each, with every buffer bound at its number (and fr at 4, the constants at 16), the textures at 0 and 1"""
    o = ["#include <metal_stdlib>\nusing namespace metal;\n#define vec2 float2\n#define vec3 float3\n#define vec4 float4\n#define ivec2 int2\n#define ivec3 int3\n#define ivec4 int4\n#define mat3 float3x3\n#define TW 128u\n#define uintBitsToFloat(x) as_type<float>(x)\ntypedef texture2d<float, access::write> tex;\n"]
    typ = {"idx": "uint", "tanc": "float"}
    for k, (t, uses, reads) in sources(gd, head).items():
        t = spell(t, True).replace("#define TW 128u\n", "")
        for a, b in (("mk2", "vec2"), ("mk3", "vec3"), ("mk4", "vec4"), ("imk2", "ivec2"), ("imk3", "ivec3"), ("mkm3", "mat3")):
            t = re.sub(r"\b%s\(" % a, "%s(" % b, t)
        names = re.findall(r"^#define (\w+)", t, re.M)
        bufs = [BUFS[u] for u in uses if u < 14]; q = lambda b: "device %s%s *%s" % ("const " if b in BUFS[:5] or BUFS.index(b) in reads else "", typ.get(b, "float4"), b)
        tx = [("pos_tex", 0), ("nrm_tex", 1)] if k == "out" else []
        o.append("// ---- %s\nstruct K_%s {\n\t%s\n\tstruct PC { int4 k; } pc;\n\tuint gid_;\n" % (k, k, "\n\t".join(q(b) + ";" for b in bufs)))
        if tx:
            o.append("\ttex pos_tex, nrm_tex;\n\tvoid imageStore(tex a, int2 p, float4 v) { a.write(v, uint2(p)); }\n")
        o.append(t + "};\n")
        o += ["#undef %s\n" % n for n in dict.fromkeys(names)]
        o.append("kernel void %s_(%s, constant int4 &k [[buffer(16)]], uint gid [[thread_position_in_grid]]%s) {\n\tK_%s q;\n%s\tq.pc.k = k;\n\tq.gid_ = gid;\n%s\tq.main_();\n}\n" % (
            k, ", ".join("%s [[buffer(%d)]]" % (q(b), BUFS.index(b)) for b in bufs), "".join(", tex %s [[texture(%d)]]" % x for x in tx), k,
            "".join("\tq.%s = %s;\n" % (b, b) for b in bufs), "".join("\tq.%s = %s;\n" % (x[0], x[0]) for x in tx)))
    return "".join(o)


def cpp(gd, head):
    o = ['#include "glsl.h"\n#define TW 128u\nnamespace glsl {\n']
    for k, (t, uses, reads) in sources(gd, head).items():
        t = spell(t).replace("#define TW 128u\n", "")
        names = re.findall(r"^#define (\w+)", t, re.M); pre = "\n".join(x for x in t.split("\n") if x.startswith("#")); body = t
        o.append("// ---- %s\n" % k)
        # globals of a kernel are members: each invocation has its own
        o.append("struct K_%s {\n\tvec4 *stat; uint *idx; vec4 *shp; float *tanc; vec4 *fr, *T0, *T1, *TS, *XA, *XB, *XC, *V, *NX, *GP; vec4 *pos_tex, *nrm_tex;\n\tstruct { ivec4 k; } pc;\n\tuint gid_;\n\tvoid imageStore(vec4 *a, ivec2 p, vec4 v) { a[p.y * TW + p.x] = v; }\n%s};\n" % (k, body))
        o += ["#undef %s\n" % n for n in dict.fromkeys(names)]
    return "".join(o) + "}\n"


if __name__ == "__main__":
    a = sys.argv[1:]; opt = lambda n, d: a[a.index(n) + 1] if n in a else d
    vals = {a[a.index(n) + 1] for n in ("--bin", "--out", "--metal", "--kernels", "--frames") if n in a}
    game = next((x for x in a if x[0] != "-" and x not in vals), os.path.join(ROOT, "game")); out = opt("--out", os.path.join(ROOT, "work/hero_r1/cpu")); os.makedirs(out, exist_ok=True)
    data = opt("--bin", os.path.join(game, "char/hero/cloth.bin"))
    if "--frames" in a:
        lists(data, opt("--frames", ""), os.path.join(out, "cloth.bin")); data = os.path.join(out, "cloth.bin")
    head = header(data)
    if "--metal" in a:
        open(opt("--metal", ""), "w").write(metal(opt("--kernels", os.path.join(game, "src/anim/cloth_kernels.gd")), head)); sys.exit()
    open(os.path.join(out, "kernels.hpp"), "w").write(cpp(opt("--kernels", os.path.join(game, "src/anim/cloth_kernels.gd")), head))
    sdk = subprocess.check_output(["xcrun", "--show-sdk-path"], text=True).strip()
    subprocess.check_call(["clang++", "-std=c++17", "-nostdinc++", "-isystem", sdk + "/usr/include/c++/v1", "-isysroot", sdk, "-O3", "-ffp-contract=fast", "-Wno-everything", "-I", HERE, "-I", out, os.path.join(HERE, "cloth_cpu.cpp"), "-o", os.path.join(out, "cloth_cpu")])
    print("built", os.path.join(out, "cloth_cpu"))
