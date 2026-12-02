"""Denoise HDR lightmaps with the Open Image Denoise that ships inside Blender (ctypes, no install).

Blender's copy has no weights for the RTLightmap filter, so this is the ordinary RT filter with two guides:
the texel's normal, and one flat colour per chart so that light is not smeared from chart to chart."""
import ctypes as C
import os

import numpy as np

LIB = "/Applications/Blender.app/Contents/Resources/lib/libOpenImageDenoise.dylib"
_lib = None


def lib():
    global _lib
    if _lib is None:
        for d in ("libOpenImageDenoise_core.dylib",):
            C.CDLL(os.path.join(os.path.dirname(LIB), d), mode=C.RTLD_GLOBAL)
        L = C.CDLL(LIB, mode=C.RTLD_GLOBAL)
        P = C.c_void_p
        for f, res, args in (
                ("oidnNewDevice", P, [C.c_int]), ("oidnCommitDevice", None, [P]), ("oidnNewFilter", P, [P, C.c_char_p]),
                ("oidnSetSharedFilterImage", None, [P, C.c_char_p, P, C.c_int, C.c_size_t, C.c_size_t, C.c_size_t, C.c_size_t, C.c_size_t]),
                ("oidnSetFilterBool", None, [P, C.c_char_p, C.c_bool]), ("oidnSetFilterInt", None, [P, C.c_char_p, C.c_int]),
                ("oidnSetFilterFloat", None, [P, C.c_char_p, C.c_float]), ("oidnCommitFilter", None, [P]), ("oidnExecuteFilter", None, [P]),
                ("oidnReleaseFilter", None, [P]), ("oidnReleaseDevice", None, [P]), ("oidnGetDeviceError", C.c_int, [P, C.POINTER(C.c_char_p)])):
            fn = getattr(L, f)
            fn.restype = res
            fn.argtypes = args
        _lib = L
    return _lib


def denoise(img, kind="RT", max_mb=1500, albedo=None, normal=None):
    """img: (h, w, 3) float32 linear HDR. Returns the denoised copy. CPU device, bounded memory."""
    L = lib()
    a = np.ascontiguousarray(img, np.float32)
    out = np.empty_like(a)
    dev = L.oidnNewDevice(1)                # 1 = CPU; the GPU belongs to the renders
    L.oidnCommitDevice(dev)
    f = L.oidnNewFilter(dev, kind.encode())
    h, w = a.shape[:2]
    keep = []

    def put(name, arr):
        arr = np.ascontiguousarray(arr, np.float32)
        keep.append(arr)
        L.oidnSetSharedFilterImage(f, name, arr.ctypes.data, 3, w, h, 0, 0, 0)
    put(b"color", a)
    if albedo is not None:
        put(b"albedo", albedo)
    if normal is not None:
        put(b"normal", normal)
    L.oidnSetSharedFilterImage(f, b"output", out.ctypes.data, 3, w, h, 0, 0, 0)
    if kind == "RT":
        L.oidnSetFilterBool(f, b"hdr", True)
    L.oidnSetFilterInt(f, b"maxMemoryMB", int(max_mb))
    L.oidnCommitFilter(f)
    L.oidnExecuteFilter(f)
    msg = C.c_char_p()
    err = L.oidnGetDeviceError(dev, C.byref(msg))
    L.oidnReleaseFilter(f)
    L.oidnReleaseDevice(dev)
    if err:
        raise RuntimeError("oidn %d %s" % (err, msg.value))
    return out


if __name__ == "__main__":
    import time
    rng = np.random.default_rng(1)
    base = np.linspace(0.1, 2.0, 512)[None, :, None] * np.ones((512, 1, 3))
    noisy = (base * rng.gamma(1.0, 1.0, base.shape)).astype(np.float32)
    t = time.time()
    d = denoise(noisy)
    print("noise before %.3f after %.3f, %.2fs" % (np.abs(noisy - base).mean(), np.abs(d - base).mean(), time.time() - t))
