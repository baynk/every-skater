#!/bin/zsh
# work/snap/dbg: a frozen copy whose sim writes down its events (game/tests/_case.gd reads them). Scratch.
cd "${0:A:h}/.."
tools/snap.sh dbg sync src/sim/skater_sim.gd src/sim/world_query.gd src/sim/edge_set.gd src/anim/rider_animator.gd src/score/line_score.gd tests/_case.gd
python3 - <<'PY'
p='work/snap/dbg/src/sim/skater_sim.gd'
s=open(p).read()
old='''func emit(e: String, d := {}) -> void:
'''
new='''static var DEBUG_LOG = null


func emit(e: String, d := {}) -> void:
	if DEBUG_LOG != null:
		var x := ""
		var c := d.duplicate()
		for k in ["e", "t", "pos"]:
			c.erase(k)
		x = str(c)
		DEBUG_LOG.append("%5d %-10s (%.2f, %.2f, %.2f) v (%.2f %.2f %.2f) up.y %.2f %s %s%s" % [ticks, e, pos.x, pos.y, pos.z, vel.x, vel.y, vel.z, up.y, x, "LOCK" if (_bits & B_LOCK) else "", " POP" if (_bits & 1) else ""])
'''
if 'DEBUG_LOG' not in s:
    assert old in s
    s=s.replace(old,new,1)
    open(p,'w').write(s)
PY
