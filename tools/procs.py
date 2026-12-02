#!/usr/bin/env python3
"""Processes by way of libproc, without starting `ps`: on Nov 27 12:30 one process hung in the kernel, and everything that asks for all processes or their
arguments (`ps -ax`, `pgrep`, `lsof`) hung with it, and the gates (tools/heavy.py, tools/gpu.py) with them.

  alive(pid)   is it there, and not a zombie?      children(pid)   what it has started      family(pid)   it and all below it
  used(pid)    seconds of the processor of it and all below it             pids()   all      state(pid)  2 there, 0 gone or a zombie
  started(pid) when     same(pid, at)  still the one that had this number then     holds(pid, path)  ... when this file was written
"""
import ctypes
import os
import struct

_lib = ctypes.CDLL("/usr/lib/libproc.dylib", use_errno=True)
PROC_ALL_PIDS, PROC_PIDTBSDINFO, PROC_PIDTASKINFO = 1, 3, 4


class _Timebase(ctypes.Structure):
    _fields_ = [("numer", ctypes.c_uint32), ("denom", ctypes.c_uint32)]


_tb = _Timebase()
ctypes.CDLL("/usr/lib/libSystem.dylib").mach_timebase_info(ctypes.byref(_tb))
TICK = _tb.numer / max(_tb.denom, 1) / 1e9


def _info(pid, flavor, size):
    buf = ctypes.create_string_buffer(size)
    n = _lib.proc_pidinfo(pid, flavor, ctypes.c_uint64(0), buf, size)
    return buf.raw if n == size else None


def state(pid):
    b = _info(pid, PROC_PIDTBSDINFO, 136)
    return struct.unpack_from("<I", b, 4)[0] if b else 0


def alive(pid):
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    # (one that has ended and waits for its parent to ask says nothing about itself any more)
    return state(pid) not in (0, 5)


def started(pid):
    """When it began (seconds since 1970); 0: it is not there."""
    b = _info(pid, PROC_PIDTBSDINFO, 136)
    return struct.unpack_from("<Q", b, 120)[0] + struct.unpack_from("<Q", b, 128)[0] / 1e6 if b else 0.0


def same(pid, at):
    """Is the process that had this number at the time `at` (when a file with it was written) still there? (a number is given again: after a restart, and after 99,999 processes)"""
    return alive(pid) and started(pid) <= at + 2.0


def holds(pid, path):
    """... the one that is written in this file, as the file's time says."""
    try:
        return same(pid, os.path.getmtime(path))
    except FileNotFoundError:
        return False


def children(pid):
    buf = (ctypes.c_int32 * 1024)()
    n = _lib.proc_listchildpids(pid, buf, ctypes.sizeof(buf))
    return [buf[i] for i in range(max(0, min(n, 1024))) if buf[i] > 0]


def pids():
    buf = (ctypes.c_int32 * 8192)()
    n = _lib.proc_listpids(PROC_ALL_PIDS, 0, buf, ctypes.sizeof(buf)) // 4
    return [buf[i] for i in range(n) if buf[i] > 0]


def family(pid):
    out, todo = [], [pid]
    while todo:
        x = todo.pop()
        out.append(x)
        todo += [c for c in children(x) if c not in out]
    return out


def own(pid):
    b = _info(pid, PROC_PIDTASKINFO, 96)
    return sum(struct.unpack_from("<QQ", b, 16)) * TICK if b else 0.0


def used(pid):
    return sum(own(p) for p in family(pid))
