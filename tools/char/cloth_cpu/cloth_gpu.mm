// What each pass of the cloth costs the graphics card, without a window: the card's own clock, one frame's work at a time with a pause after it.
// kernels.py --metal writes the kernels in Metal's language; game/tests/cloth_frames.gd the frames.
//
//   cloth_gpu CLOTH.bin FRAMES.bin PLAY A.metal [B.metal ...] [--every 4] [--parts 1]
//
// Each variant (its kernels, and beside them A.plan if it has one: "kernel a b c count; ..." a line for each dispatch, S for the steps) is run over the play's frames, in turns, frame by frame; every `every`-th
// frame the whole frame's work is timed (one command buffer), and with --parts every pass by itself. Prints medians in microseconds.
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <algorithm>
#include <map>
#include <string>
#include <vector>
#include <unistd.h>

struct Pass { std::string k; int a, b, c; std::string n; };
struct Var {
	std::string name; id<MTLLibrary> lib; std::map<std::string, id<MTLComputePipelineState>> pipe; id<MTLBuffer> buf[14]; id<MTLTexture> tex[2]; std::vector<std::string> plan; int lists = 0; std::vector<double> whole; std::map<std::string, std::vector<double>> part; std::vector<std::string> order;
};
static double med(std::vector<double> v) { if (v.empty()) return 0; std::sort(v.begin(), v.end()); return v[v.size() / 2]; }

int main(int argc, char **argv) { @autoreleasepool {
	int every = 4; bool parts = false; std::vector<std::string> files; std::string play = argv[3];
	for (int i = 4; i < argc; i++) { std::string a = argv[i]; if (a == "--every") every = atoi(argv[++i]); else if (a == "--parts") parts = atoi(argv[++i]); else files.push_back(a); }
	NSData *cb = [NSData dataWithContentsOfFile:@(argv[1])], *fb = [NSData dataWithContentsOfFile:@(argv[2])];
	uint32_t hn = *(uint32_t *)cb.bytes; NSDictionary *head = [NSJSONSerialization JSONObjectWithData:[cb subdataWithRange:NSMakeRange(4, hn)] options:0 error:nil]; size_t at = 4 + hn;
	uint32_t fn = *(uint32_t *)fb.bytes; NSDictionary *fh = [NSJSONSerialization JSONObjectWithData:[fb subdataWithRange:NSMakeRange(4, fn)] options:0 error:nil]; const float *rec = (const float *)((const char *)fb.bytes + 4 + fn);
	int nfr = [fh[@"fr"] intValue], evening = [fh[@"evening"] intValue], smooth = [fh[@"smooth"] intValue], covering = [fh[@"covering"] intValue], solves = [fh[@"solves"] intValue];
	int nt = [head[@"all"] intValue], nc = [head[@"cloth"] intValue], nf = nc + [head[@"follow"] intValue], nr = [head[@"render"] intValue], tw = 128, rows = (nr + tw - 1) / tw;
	id<MTLDevice> d = MTLCreateSystemDefaultDevice(); id<MTLCommandQueue> q = [d newCommandQueue];
	MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA32Float width:tw height:1 + 2 * rows mipmapped:NO]; td.usage = MTLTextureUsageShaderWrite; td.storageMode = MTLStorageModePrivate;
	NSArray *nm = @[@"stat", @"idx", @"shp", @"tan"]; id<MTLBuffer> st[4];
	for (int k = 0; k < 4; k++) { size_t n = [head[@"sizes"][nm[k]] unsignedLongValue]; st[k] = [d newBufferWithBytes:(const char *)cb.bytes + at length:n options:MTLResourceStorageModeShared]; at += n; }
	std::vector<Var> vs;
	for (auto &f : files) {
		Var v; v.name = f.substr(f.rfind('/') + 1); v.lists = v.name.find("e18") == 0 ? [head[@"n_laid"] intValue] : 0; NSError *e = nil; NSString *src = [NSString stringWithContentsOfFile:@(f.c_str()) encoding:NSUTF8StringEncoding error:nil];
		v.lib = [d newLibraryWithSource:src options:nil error:&e]; if (!v.lib) { printf("%s: %s\n", f.c_str(), e.localizedDescription.UTF8String); return 1; }
		for (NSString *fnm in v.lib.functionNames) { id<MTLComputePipelineState> p = [d newComputePipelineStateWithFunction:[v.lib newFunctionWithName:fnm] error:&e]; if (!p) { printf("%s\n", e.localizedDescription.UTF8String); return 1; } std::string k = fnm.UTF8String; k.pop_back(); v.pipe[k] = p; }
		for (int k = 0; k < 4; k++) v.buf[k] = st[k];
		v.buf[4] = [d newBufferWithLength:nfr * 4 options:MTLResourceStorageModeShared];
		for (int k = 5; k < 14; k++) { v.buf[k] = [d newBufferWithLength:(k == 12 ? 2 : 1) * nt * 16 options:MTLResourceStorageModeShared]; memset(v.buf[k].contents, 0, v.buf[k].length); }
		for (int k = 0; k < 2; k++) v.tex[k] = [d newTextureWithDescriptor:td];
		NSString *pl = [NSString stringWithContentsOfFile:@((f.substr(0, f.rfind('.')) + ".plan").c_str()) encoding:NSUTF8StringEncoding error:nil];
		if (pl) for (NSString *l in [pl componentsSeparatedByString:@"\n"]) if (l.length) v.plan.push_back(l.UTF8String);
		for (auto &x : v.pipe) printf("%s %s: threads %lu, width %lu\n", v.name.c_str(), x.first.c_str(), (unsigned long)x.second.maxTotalThreadsPerThreadgroup, (unsigned long)x.second.threadExecutionWidth);
		vs.push_back(v);
	}
	for (NSArray *p in fh[@"plays"]) {
		if (play != [p[0] UTF8String]) continue;
		long r0 = [p[1] longValue], cnt = [p[2] longValue];
		for (long r = 0; r < cnt; r++) {
			const float *fr = rec + (r0 + r) * (nfr + 15); int n = (int)fr[nfr], half = (int)fr[nfr + 1], knees = (int)fr[nfr + 2];
			for (size_t vi = 0; vi < vs.size(); vi++) {
				Var &v = vs[(vi + r) % vs.size()]; memcpy(v.buf[4].contents, fr, nfr * 4);
				std::vector<Pass> ps;
				if (v.plan.empty()) {
					ps.push_back({"skin", 0, 0, 0, "nt"});
					for (int k = 0; k < (smooth > 0 ? 2 + 2 * smooth : 0); k++) ps.push_back({"lay", k == 0 ? 0 : (k == 1 + 2 * smooth ? 3 : 1 + (k - 1) % 2), int(k > 2 * smooth - 2), 0, (k == 0 || k == 1 + 2 * smooth || !v.lists) ? "nf" : std::to_string(v.lists)});
					ps.push_back({"normals", 0, 0, 0, "nc+"}); ps.push_back({"gap", 0, 0, 0, "nc"});
					for (int s = 0; s < n; s++) { ps.push_back({"predict", s, n, 0, "nt"}); for (int k = 0; k < solves; k++) ps.push_back({k == solves - 1 ? "final" : "solve", s, n, k % 2, "nc"}); }
					for (int k = 0; k < 2; k++) ps.push_back({"mend", k, 0, 0, "nc"});
					ps.push_back({"normals", 1, 0, 0, "nf+"}); int rounds = evening | 1;
					for (int k = 0; k < 2 + rounds; k++) ps.push_back({"cover", k == 0 ? 0 : (k > rounds ? 2 : 1), covering | knees, (k + 1) % 2, k <= rounds ? "nc" : "nf"});
					ps.push_back({"out", half, 0, 0, "nr"});
				} else for (auto &l : v.plan) {
					// kernel a b c count, where a, b, c are numbers or n (steps), half, cov; "step { ... }" lines are written once with s
					char k[32], a[32], b[32], c[32], cn[32]; if (sscanf(l.c_str(), "%31s %31s %31s %31s %31s", k, a, b, c, cn) != 5) continue;
					auto num = [&](const char *t, int s) { std::string z = t; return z == "n" ? n : z == "s" ? s : z == "half" ? half : z == "cov" ? (covering | knees) : atoi(t); };
					bool step = std::string(a) == "s"; static std::vector<Pass> held; 
					if (step) { held.push_back({k, -1, 0, 0, cn}); held.back().b = num(b, 0); held.back().c = num(c, 0); if (l.find("last") != std::string::npos) { for (int s = 0; s < n; s++) for (auto &h : held) { Pass x = h; x.a = s; ps.push_back(x); } held.clear(); } }
					else ps.push_back({k, num(a, 0), num(b, 0), num(c, 0), cn});
				}
				auto count = [&](const std::string &s) { return s == "nt" ? nt : s == "nf" ? nf : s == "nr" ? nr : s == "nc" ? nc : s == "nc+" ? nc + 64 : s == "nf+" ? nf + 64 : atoi(s.c_str()); };
				auto put = [&](id<MTLComputeCommandEncoder> e, Pass &p) {
					[e setComputePipelineState:v.pipe[p.k]]; for (int k = 0; k < 14; k++) [e setBuffer:v.buf[k] offset:0 atIndex:k]; for (int k = 0; k < 2; k++) [e setTexture:v.tex[k] atIndex:k];
					int pc[4] = {p.a, p.b, p.c, 0}; [e setBytes:pc length:16 atIndex:16]; [e dispatchThreadgroups:MTLSizeMake((count(p.n) + 63) / 64, 1, 1) threadsPerThreadgroup:MTLSizeMake(64, 1, 1)];
				};
				bool timed = r > 20 && r % every == 0;
				if (timed && parts && (r / every) % 2) {
					for (auto &p : ps) {
						id<MTLCommandBuffer> c = [q commandBuffer]; id<MTLComputeCommandEncoder> e = [c computeCommandEncoder]; put(e, p); [e endEncoding]; [c commit]; [c waitUntilCompleted];
						if (c.status != MTLCommandBufferStatusCompleted) { printf("failed: %s\n", c.error.localizedDescription.UTF8String); return 1; }
						std::string key = p.k + " " + (p.k == "lay" || p.k == "normals" || p.k == "cover" || p.k == "mend" ? std::to_string(p.a) + (p.k == "lay" ? "/" + std::to_string(p.b) : "") : "");
						if (!v.part.count(key)) v.order.push_back(key);
						v.part[key].push_back((c.GPUEndTime - c.GPUStartTime) * 1e6);
					}
					v.part["frames"].push_back(1);
				} else {
					id<MTLCommandBuffer> c = [q commandBuffer]; id<MTLComputeCommandEncoder> e = [c computeCommandEncoder];
					for (auto &p : ps) put(e, p);
					[e endEncoding]; [c commit]; [c waitUntilCompleted];
					if (c.status != MTLCommandBufferStatusCompleted) { printf("failed: %s\n", c.error.localizedDescription.UTF8String); return 1; }
					if (timed) v.whole.push_back((c.GPUEndTime - c.GPUStartTime) * 1e6);
				}
				usleep(2000);
			}
		}
	}
	for (auto &v : vs) {
		printf("%-14s a frame: %6.0f us (median of %zu; least %.0f)\n", v.name.c_str(), med(v.whole), v.whole.size(), v.whole.empty() ? 0 : *std::min_element(v.whole.begin(), v.whole.end()));
		if (parts) { double sum = 0, fr = v.part["frames"].size(); for (auto &k : v.order) { auto &x = v.part[k]; double m = med(x), t = m * x.size() / fr; sum += t; printf("    %-14s %7.1f us x %4.1f a frame = %6.0f\n", k.c_str(), m, x.size() / fr, t); } printf("    sum %.0f\n", sum); }
	}
	// the places at the end, to see that variants agree
	for (size_t i = 1; i < vs.size(); i++) { float *a = (float *)vs[0].buf[9].contents, *b = (float *)vs[i].buf[9].contents; double mx = 0, sm = 0; for (int k = 0; k < nc; k++) { double s = 0; for (int j = 0; j < 3; j++) s += pow(a[k * 4 + j] - b[k * 4 + j], 2); s = sqrt(s); mx = std::max(mx, s); sm += s; } printf("%s against %s at the end: mean %.4f mm, most %.3f mm\n", vs[i].name.c_str(), vs[0].name.c_str(), sm / nc * 1000, mx * 1000); }
	return 0;
} }
