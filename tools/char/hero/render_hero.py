"""Judge the built file: pose hero.glb as the engine would (engine_mesh.py), render it outdoors with its own materials.

  blender -b --factory-startup --python-exit-code 1 -P tools/char/hero/render_hero.py -- PRESET GLB OUTDIR [--poses rest,stance,crouch,armsup] [--views f,b,c] [--samples N] [--w W --h H]

Poses are the ones in rigmath.py; corrective shapes get the weight the engine would give them.
Other scripts (retarget.py) import this one's Stage class.
"""
import bpy, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, ".."))
import evalrig as E, rigmath as R, engine_mesh as EM


class Stage:
    def __init__(self, preset, glb, w=620, h=900, samples=64, az=-48, sun=2.6, ground=(.16, .155, .15)):
        E.reset(); E.setup_cycles(samples, w, h, 4); E.setup_world(ground=ground, sun=sun, sun_az=az, sun_el=24, strength=.9)
        bpy.ops.import_scene.gltf(filepath=os.path.abspath(glb), guess_original_bind_pose=False)        # for the materials
        for o in bpy.data.objects:
            if o.type in ("MESH", "ARMATURE") and o.name != "Ground":
                o.hide_render = True
        d = np.load(os.path.join(E.ROOT, "work/hero", preset, "rig_T.npz")); names = [str(n) for n in d["names"]]
        self.RT = {n: d["RT"][i] for i, n in enumerate(names)}; self.XT = {n: d["XT"][i] for i, n in enumerate(names)}; self.J = {n: d["J"][i] for i, n in enumerate(names)}
        self.g = EM.Glb(glb); self.obs = {}
        for k, p in self.g.parts.items():
            me = bpy.data.meshes.new("E_" + k); me.from_pydata(p["v"].tolist(), [], p["f"].tolist())
            uv = me.uv_layers.new(name="UVMap"); q = p["uv"][p["f"].ravel()]; uv.data.foreach_set("uv", np.c_[q[:, 0], 1 - q[:, 1]].astype(np.float32).ravel())
            me.materials.append(bpy.data.materials[p["mat"]]); me.polygons.foreach_set("use_smooth", np.ones(len(p["f"]), bool))
            o = bpy.data.objects.new("E_" + k, me); bpy.context.scene.collection.objects.link(o); self.obs[k] = o

    def fk(self, p):
        """A pose from rigmath (rotations away from the A-pose body) as (rotation away from T, position)."""
        if p is None:
            return {n: (np.eye(3), self.XT[n]) for n in self.XT}
        G = R.fk(self.J, p, 1, (0, 0, R.ground_root(self.J, p)))
        return {n: (G[n][0] @ self.RT[n].T, G[n][1]) for n in G}

    def set(self, Q, weights=None):
        """Q: bone -> (world rotation away from the T pose, joint position)."""
        sh = weights if weights is not None else R.drivers_q(self.J, self.RT, Q)
        M = self.g.matrices(Q)
        for k, o in self.obs.items():
            x, n = self.g.skin(k, M, sh); me = o.data
            me.vertices.foreach_set("co", x.astype(np.float32).ravel()); me.update(); me.normals_split_custom_set_from_vertices(n.tolist())
        bpy.context.view_layer.update()
        return sh

    def view(self, v, Q):
        hip, head = Q["Hips"][1], Q["Head"][1]; zc = (head[2] + .22) / 2
        if v in "fbFB":
            E.orbit((hip[0], hip[1], zc), 4.0, {"f": 35, "b": 145, "F": -35, "B": -145}[v], 1.35 if v in "fF" else 1.45, 50)
        elif v == "c":
            E.orbit((head[0], head[1] - .03, head[2] + .04), 1.0, 28, head[2] + .06, 50)
        elif v == "u":
            E.orbit((hip[0], hip[1] - .02, head[2] - .28), 1.7, 32, head[2] - .1, 50)
        elif v == "d":
            E.orbit((head[0], head[1] - .03, head[2] + .04), 1.0, -150, head[2] + .10, 50)
        elif v == "l":
            E.orbit((hip[0], hip[1], .55), 2.0, 40, .75, 50)
        elif v == "h":
            h = Q["LeftHand"][1]; E.orbit(tuple(h), .6, 60, h[2] + .1, 50)


POSES = {"rest": None, "bind": R.BIND, "stance": R.STANCE, "crouch": R.CROUCH, "armsup": R.ARMSUP, "idle": R.IDLE}
if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    preset, glb, dst = a[:3]
    opt = lambda k, d: a[a.index(k) + 1] if k in a else d
    st = Stage(preset, glb, int(opt("--w", 620)), int(opt("--h", 900)), int(opt("--samples", 64)), float(opt("--az", -48)), float(opt("--sun", 2.6)))
    for nm in opt("--poses", "rest,stance,crouch,armsup").split(","):
        Q = st.fk(POSES[nm]); print(nm, {k: round(v, 2) for k, v in st.set(Q).items()})
        for v in opt("--views", "f,b").split(","):
            st.view(v, Q); E.render(os.path.join(dst, f"hero_{nm}_{v}.png")); print("rendered", nm, v, flush=True)
