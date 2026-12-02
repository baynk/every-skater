#!/usr/bin/env python3
"""The camera's four options (distance, height, lens, sway), put into game/src/cam/filmer_cam.gd.
  cam_options.py PATH      writes the file back with them in it; does nothing if they are there; stops with what it could not find
  cam_options.py --try PATH     says whether it would work, and writes nothing
With them at 1, 0, 0, 1 nothing is different, whatever the camera's own numbers are. The settings page shows the four lines as soon as
the camera has them."""
import re
import sys
args = [a for a in sys.argv[1:] if a != '--try']
p = args[0]
s = open(p).read()
if 'var opt_far' in s:
    print('already there')
    sys.exit()


def rep(pattern, to):
    global s
    n = len(re.findall(pattern, s, re.M))
    if n != 1:
        sys.exit('found %d times, not once: %s' % (n, pattern))
    s = re.sub(pattern, to, s, flags=re.M)


NUM = r'(-?[\d.]+)'
rep(r'^var tube := Vector3\.ZERO ', '''var opt_far := 1.0               # option: how many times as far behind him
var opt_high := 0.0              # option: metres higher, or lower
var opt_lens := 0.0              # option: degrees wider, or narrower
var opt_sway := 1.0              # option: how much the hand moves
var tube := Vector3.ZERO ''')
# a fall: as far, and half as high
rep(r'clampf\(flat\.length\(\), %s, %s\), %s, dt\)' % (NUM, NUM, NUM), r'clampf(flat.length(), \1 * opt_far, \2 * opt_far), \3, dt)')
rep(r'sv = _spring\(h_now, h_v, %s, %s, dt\)' % (NUM, NUM), r'sv = _spring(h_now, h_v, \1 + opt_high * 0.5, \2, dt)')
rep(r'fov = lerpf\(fov, LENS, ', r'fov = lerpf(fov, LENS + opt_lens, ')
rep(r'0\.0\) \* %s$' % NUM, r'0.0) * \1 * opt_sway')
# riding
rep(r'var want_d := (\(.+\) \+ .+ \* sp)$', r'var want_d := (\1) * opt_far')
rep(r'var want_h := (.+)$', r'var want_h := (\1) + opt_high')
rep(r'var want_fov := LENS \+ ', r'var want_fov := LENS + opt_lens + ')
rep(r'maxf\(fov, LENS \+ ', r'maxf(fov, LENS + opt_lens + ')
if '--try' in sys.argv:
    print('fits')
else:
    open(p, 'w').write(s)
    print('done')
