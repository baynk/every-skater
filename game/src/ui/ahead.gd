extends RefCounted
## Would a jump still take the edge a moment from now? A second skater, who is seen by nobody, is put where he is, rolls on as he does for as long as it takes to read "now" and to press, and the grind help is asked about him.
## (The fresh player of round 6: "the game says now, I do what it says, and it is a miss": pressed at once it was right 99 times in 100, a third of a second later 85 to 90: tests/promise.gd.) In pieces, so that no
## picture waits for it. Nothing of it touches him who skates.

const AIM := "res://src/game/aim_help.gd"
const SECS := 0.25
const PIECE := 15                # ticks in a drawn picture: with eight of them what was seen was too old (98 and 97 of 100 for 99.5)

var poly := -1                   # the edge it would take then, or -1: none. Of the last look that is done
var _sim: SkaterSim = null
var _aim: RefCounted = null
var _in := SimInput.new()
var _left := -1                  # ticks to roll; 0: it is asked next; -1: there is nothing to do


func forget() -> void:
	poly = -1
	_left = -1


func busy() -> bool:
	return _left >= 0


## From where he is now, with the stick as he has it.
func begin(sim: SkaterSim) -> void:
	_left = -1
	if sim.state != SkaterSim.S.RIDE or sim.edges == null or sim.wq == null or not ResourceLoader.exists(AIM):
		poly = -1
		return
	if _sim == null or _sim.edges != sim.edges or _sim.wq != sim.wq:
		_sim = SkaterSim.new()
		_sim.setup(sim.wq, sim.edges)
		_aim = (load(AIM) as GDScript).new()
		_aim.call("setup", _sim)
	_sim.goofy = sim.goofy
	_sim.fast = sim.fast
	_sim.water = sim.water
	_sim.restore(sim.save())
	_aim.call("reset")
	_in.clear()
	if sim._in != null:
		_in.copy_from(sim._in)
	_in.pop = false
	_in.lock = false
	_in.flip = false
	_in.grab = false
	_left = int(round(SECS * 120.0))


## A piece of it. True: it is done (`poly`), or there was nothing to do.
func step() -> bool:
	if _left < 0:
		return true
	if _left > 0:
		for i in mini(PIECE, _left):
			_sim.tick(_in, 1.0 / 120.0)
			_left -= 1
			if _sim.state != SkaterSim.S.RIDE or _sim.stumble_t > 0.0:
				_left = -1
				poly = -1
				break
		_sim.events.clear()
		return _left < 0
	_left = -1
	var q: Dictionary = _aim.call("would_take")
	poly = -1 if q.is_empty() else int(q.poly)
	return true
