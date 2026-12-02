// The cloth worked out on the processor. kernels.py builds it; game/tests/cloth_frames.gd (headless) writes what it reads.
//
//   cloth_cpu CLOTH.bin FRAMES.bin OUT.bin [--threads 4] [--what drawn|dump|seen] [--only "NAME;NAME"]
//
// FRAMES.bin: uint32 length, JSON {"plays": [[name, first record, how many, [0 or 1 a record: wanted], [frame, ...]]], "fr": floats, "evening", "smooth", "covering", "mending", "solves", ...}, then for every record
// `fr` floats (what the shaders are given), then 15 floats (steps, which half, which knees are in the chest, the skeleton's place).
// OUT.bin, --what drawn: uint32 length, JSON {"index": [[play, first, how many, [frame, ...]]], "render": NR, "meshes": {name: [first vertex, how many]}}, then for every wanted frame NR x 4 floats: where the
// vertex is in the skeleton's own space (the engine's vertex order) and what cloth.gdshader reads as the fourth number (its sign: which garment's inside; less 1: how much nearer the lens it is drawn).
// --what seen: nothing but, for every wanted frame as soon as it is worked out, NR x 6 floats: those four and which way the vertex faces (cloth.gdshader's sim_nrm.xy), for seen.py.
// --what dump: the same file cloth_audit --dump writes (for tools/char/tests/test_cloth_motion.py and the scripts beside it).
#include <condition_variable>
#include <functional>
#include <stdio.h>
#include <stdlib.h>
#include <string>
#include <thread>
#include <mutex>
#include <atomic>
#include <vector>
#include "kernels.hpp"
using glsl::vec4;
using glsl::ivec4;

// ---- a little JSON: numbers, strings, lists, objects
struct J {
	std::string s; double n = 0; std::vector<J> a; std::vector<std::string> k; char t = 'n';
	const J &operator[](const char *q) const { for (size_t i = 0; i < k.size(); i++) if (k[i] == q) return a[i]; static J none; return none; }
	bool has(const char *q) const { for (auto &x : k) if (x == q) return true; return false; }
};
static void ws(const char *&p) { while (*p == ' ' || *p == '\n' || *p == '\t' || *p == '\r') p++; }
static std::string str(const char *&p) { std::string r; p++; while (*p != '"') { if (*p == '\\') p++; r += *p++; } p++; return r; }
static J parse(const char *&p) {
	J j; ws(p);
	if (*p == '{') { j.t = 'o'; p++; ws(p); while (*p != '}') { ws(p); j.k.push_back(str(p)); ws(p); p++; j.a.push_back(parse(p)); ws(p); if (*p == ',') p++; ws(p); } p++; }
	else if (*p == '[') { j.t = 'a'; p++; ws(p); while (*p != ']') { j.a.push_back(parse(p)); ws(p); if (*p == ',') p++; ws(p); } p++; }
	else if (*p == '"') { j.t = 's'; j.s = str(p); }
	else if (!strncmp(p, "true", 4)) { j.n = 1; p += 4; } else if (!strncmp(p, "false", 5)) { p += 5; } else if (!strncmp(p, "null", 4)) { p += 4; }
	else { char *e; j.n = strtod(p, &e); j.t = 'd'; p = e; }
	return j;
}
static std::vector<char> file(const char *path) {
	FILE *f = fopen(path, "rb"); if (!f) { fprintf(stderr, "no %s\n", path); exit(2); }
	fseek(f, 0, SEEK_END); long n = ftell(f); fseek(f, 0, SEEK_SET); std::vector<char> b(n); if (fread(b.data(), 1, n, f) != (size_t)n) exit(2); fclose(f); return b;
}

// ---- threads that wait for parts of a loop
struct Pool {
	std::vector<std::thread> th; std::mutex m; std::condition_variable go, done; std::function<void(int, int)> job; int n = 0, chunk = 1, gen = 0, busy = 0; std::atomic<int> next{0}; bool stop = false;
	Pool(int k) { for (int i = 1; i < k; i++) th.emplace_back([this] { int seen = 0; for (;;) { { std::unique_lock<std::mutex> l(m); go.wait(l, [&] { return gen != seen || stop; }); if (stop) return; seen = gen; } work(); { std::lock_guard<std::mutex> l(m); if (--busy == 0) done.notify_one(); } } }); }
	~Pool() { { std::lock_guard<std::mutex> l(m); stop = true; } go.notify_all(); for (auto &t : th) t.join(); }
	void work() { for (;;) { int a = next.fetch_add(chunk); if (a >= n) return; job(a, a + chunk < n ? a + chunk : n); } }
	void run(int n_, std::function<void(int, int)> f) { if (th.empty()) { f(0, n_); return; } { std::lock_guard<std::mutex> l(m); job = f; n = n_; chunk = 64; next = 0; busy = (int)th.size(); gen++; } go.notify_all(); work(); std::unique_lock<std::mutex> l(m); done.wait(l, [&] { return busy == 0; }); }
};

int main(int argc, char **argv) {
	if (argc < 4) { fprintf(stderr, "cloth_cpu CLOTH.bin FRAMES.bin OUT.bin\n"); return 2; }
	int threads = 4; std::string what = "drawn", only;
	for (int i = 4; i + 1 < argc; i++) { std::string a = argv[i]; if (a == "--threads") threads = atoi(argv[i + 1]); if (a == "--what") what = argv[i + 1]; if (a == "--only") only = std::string(";") + argv[i + 1] + ";"; }
	auto cb = file(argv[1]); uint hn = *(uint *)cb.data(); std::string hs(cb.data() + 4, hn); const char *p = hs.c_str(); J head = parse(p);
	size_t at = 4 + hn; std::vector<char> raw[4]; const char *nm[4] = {"stat", "idx", "shp", "tan"};
	for (int k = 0; k < 4; k++) { size_t n = (size_t)head["sizes"][nm[k]].n; raw[k].assign(cb.begin() + at, cb.begin() + at + n); raw[k].resize((raw[k].size() + 63) / 16 * 16); at += n; }
	const int nt = (int)head["all"].n, nc = (int)head["cloth"].n, nf = nc + (int)head["follow"].n, nr = (int)head["render"].n, tw = 128, rows = (nr + tw - 1) / tw;
	auto vec = [](size_t n) { vec4 *q = (vec4 *)aligned_alloc(64, (n * 16 + 63) / 64 * 64); memset(q, 0, n * 16); return q; };
	auto copy = [&](std::vector<char> &v) { vec4 *q = vec(v.size() / 16 + 1); memcpy(q, v.data(), v.size()); return q; };
	vec4 *stat = copy(raw[0]), *shp = copy(raw[2]), *tanb = copy(raw[3]); uint *idx = (uint *)copy(raw[1]);
	auto fb = file(argv[2]); hn = *(uint *)fb.data(); std::string fs(fb.data() + 4, hn); p = fs.c_str(); J fh = parse(p); const int nfr = (int)fh["fr"].n; const float *rec = (const float *)(fb.data() + 4 + hn);
	const int evening = (int)fh["evening"].n, smooth = (int)fh["smooth"].n, covering = (int)fh["covering"].n, solves = (int)fh["solves"].n; const bool mending = fh["mending"].n > 0;
	vec4 *fr = vec(nfr / 4 + 1), *B[9]; for (int k = 0; k < 8; k++) B[k] = vec(nt); B[8] = vec(nt * 2);
	vec4 *T0 = B[0], *T1 = B[1], *TS = B[2], *XA = B[3], *XB = B[4], *XC = B[5], *V = B[6], *GP = B[7], *NX = B[8];
	vec4 *pt = vec(tw * (1 + 2 * rows)), *nt_ = vec(tw * (1 + 2 * rows));
	Pool pool(threads);
#define GO(K, N, A, B_, C) pool.run((N + 63) / 64 * 64, [&](int a, int b) { for (int i = a; i < b; i++) { glsl::K_##K q; q.stat = stat; q.idx = idx; q.shp = shp; q.tanc = (float *)tanb; q.fr = fr; q.T0 = T0; q.T1 = T1; q.TS = TS; q.XA = XA; q.XB = XB; q.XC = XC; q.V = V; q.NX = NX; q.GP = GP; q.pos_tex = pt; q.nrm_tex = nt_; q.pc.k = ivec4{A, B_, C, 0}; q.gid_ = (uint)i; q.main_(); } })
	FILE *f = fopen(argv[3], "wb"); std::string index; std::vector<std::vector<float>> keep; size_t kept = 0; long body_at = 0; FILE *tmp = tmpfile();
	for (auto &pl : fh["plays"].a) {
		if (!only.empty() && only.find(";" + pl.a[0].s + ";") == std::string::npos) continue;
		for (int k = 0; k < 9; k++) memset(B[k], 0, (k == 8 ? 2 : 1) * (size_t)nt * 16);
		size_t r0 = (size_t)pl.a[1].n, cnt = (size_t)pl.a[2].n, first = kept; std::string fl;
		for (size_t r = 0; r < cnt; r++) {
			const float *q = rec + (r0 + r) * (nfr + 15); memcpy(fr, q, nfr * 4); int n = (int)q[nfr], half = (int)q[nfr + 1], knees = (int)q[nfr + 2];
			GO(skin, nt, 0, 0, 0);
			for (int k = 0; k < (smooth > 0 ? 2 + 2 * smooth : 0); k++) GO(lay, nf, k == 0 ? 0 : (k == 1 + 2 * smooth ? 3 : 1 + (k - 1) % 2), int(k > 2 * smooth - 2), 0);
			GO(normals, nc + 64, 0, 0, 0);
			GO(gap, nc, 0, 0, 0);
			for (int s = 0; s < n; s++) {
				GO(predict, nt, s, n, 0);
				for (int k = 0; k < solves; k++) { if (k == solves - 1) GO(final, nc, s, n, k % 2); else GO(solve, nc, s, n, k % 2); }
			}
			if (mending) for (int k = 0; k < 2; k++) GO(mend, nc, k, 0, 0);
			GO(normals, nf + 64, 1, 0, 0);
			int rounds = evening | 1;
			for (int k = 0; k < 2 + rounds; k++) { int c = k == 0 ? 0 : (k > rounds ? 2 : 1), m = k <= rounds ? nc : nf; GO(cover, m, c, covering | knees, (k + 1) % 2); }
			int wanted = pl.a[3].a.size() > r ? (int)pl.a[3].a[r].n : 1;
			if (!wanted) continue;
			if (what == "seen") {
				GO(out, nr, half, 0, 0);
				std::vector<float> o(nr * 6);
				for (int i = 0; i < nr; i++) { int k = (1 + half * rows + i / tw) * tw + i % tw; for (int c = 0; c < 4; c++) o[i * 6 + c] = pt[k][c]; o[i * 6 + 4] = nt_[k][0]; o[i * 6 + 5] = nt_[k][1]; }
				fwrite(o.data(), 4, o.size(), f); fflush(f);
			} else if (what == "drawn") {
				GO(out, nr, half, 0, 0);
				std::vector<float> o(nr * 4);
				for (int i = 0; i < nr; i++) { vec4 v = pt[(1 + half * rows + i / tw) * tw + i % tw]; for (int k = 0; k < 4; k++) o[i * 4 + k] = v[k]; }
				fwrite(o.data(), 4, o.size(), tmp);
			} else {
				fwrite(XB, 16, nf, tmp); fwrite(XA + nf, 16, nt - nf, tmp); fwrite(T1, 16, nt, tmp); fwrite(fr, 4, nfr, tmp);
				if (what == "dumpx") { fwrite(XA, 16, nc, tmp); float z[4] = {0, 0, 0, 0}; fwrite(z, 4, 4, tmp); }
			}
			kept++; fl += (fl.empty() ? "" : ",") + std::to_string(pl.a.size() > 4 ? (int)pl.a[4].a[r].n : (int)r);
		}
		index += (index.empty() ? "[\"" : ",[\"") + pl.a[0].s + "\"," + std::to_string(first) + "," + std::to_string(kept - first) + ",[" + fl + "]]";
	}
	if (what == "seen") { fclose(f); return 0; }
	std::string meshes; for (size_t k = 0; k < head["mesh_at"].k.size(); k++) meshes += (k ? ",\"" : "\"") + head["mesh_at"].k[k] + "\":[" + std::to_string((int)head["mesh_at"].a[k].a[0].n) + "," + std::to_string((int)head["mesh_at"].a[k].a[1].n) + "]";
	std::string h = "{\"index\":[" + index + "],\"frames\":" + std::to_string(kept) + ",\"render\":" + std::to_string(nr) + ",\"meshes\":{" + meshes + "}}";
	uint hl = (uint)h.size(); fwrite(&hl, 4, 1, f); fwrite(h.data(), 1, hl, f); fflush(tmp); rewind(tmp); std::vector<char> buf(1 << 20); size_t got; while ((got = fread(buf.data(), 1, buf.size(), tmp)) > 0) fwrite(buf.data(), 1, got, f);
	fclose(f); printf("%zu frames kept in %s\n", kept, argv[3]);
	return 0;
}
