extends RefCounted
## What never stands still in somebody who stands on a board: where his weight, his shoulders and his hands go by themselves. One
## small decision after another, each carried out the way hands and hips go to a place: off slowly, over fast, slowly in. There is
## no clock in it for the eye to find, and it is a function of time alone, so that a replay shows the same.


static func h(k: int, seed_: int) -> float:
	var x := sin(float(k) * 127.1 + float(seed_) * 311.7) * 43758.5453
	return x - floorf(x)


## About every `every` seconds another value between -1 and 1, mostly on the other side.
static func wander(time: float, every: float, seed_: int) -> float:
	var x := time / every + 17.0 * h(seed_, 5)
	var k := int(floorf(x))
	if x < _when(k, seed_):
		k -= 1
	elif x >= _when(k + 1, seed_):
		k += 1
	var a := _when(k, seed_)
	var b := _when(k + 1, seed_)
	return lerpf(_where(k, seed_), _where(k + 1, seed_), reach((x - a) / (b - a)))


## The same, but never twice to the same side: for what must not rest.
static func to_and_fro(time: float, every: float, seed_: int) -> float:
	var x := time / every + 17.0 * h(seed_, 5)
	var k := int(floorf(x))
	if x < _when(k, seed_):
		k -= 1
	elif x >= _when(k + 1, seed_):
		k += 1
	var a := _when(k, seed_)
	var b := _when(k + 1, seed_)
	return lerpf(_side(k, seed_), _side(k + 1, seed_), reach((x - a) / (b - a)))


## ... and that with its pace changed all the while: who fights for his balance is now in a hurry and now not, and what comes back every 0.9 s is seen for a loop (judges of the final pairs, Nov 30).
static func at_work(time: float, every: float, seed_: int, hurry := 0.45) -> float:
	return to_and_fro(time + hurry * every * wander(time, 2.7 * every, seed_ + 400), every, seed_)


## Now and then it is nearly lost and saved: every so many seconds, one time sooner and one time later, a lurch that is over in half a second. How much of it there is now: to which side (-1 to 1), at all (0 to 1), and one more
## number of its own (-1 to 1) for how it is met. Never the same twice running.
static func save(time: float, every: float, seed_: int) -> Vector3:
	var out := Vector3.ZERO
	var k := int(floorf(time / every))
	for j in [k - 1, k]:
		var since := time - every * (float(j) + 0.10 + 0.75 * h(j, seed_ * 11 + 4))
		if since <= 0.0 or since >= 0.75:
			continue
		var much := (0.40 + 0.60 * h(j, seed_ * 11 + 6)) * reach(since / 0.17) * (1.0 - reach((since - 0.16) / 0.58))
		var side := 1.0 if h(j, seed_ * 11 + 8) < 0.5 else -1.0
		out += Vector3(side * (0.6 + 0.4 * h(j, seed_ * 11 + 9)), 1.0, 2.0 * h(j, seed_ * 11 + 12) - 1.0) * much
	return out


static func _side(k: int, seed_: int) -> float:
	return (1.0 if (k & 1) == 0 else -1.0) * (0.60 + 0.40 * h(k, seed_ * 7 + 2))


## From 0 to 1 with no jerk at either end.
static func reach(u: float) -> float:
	var q := clampf(u, 0.0, 1.0)
	return q * q * q * (q * (q * 6.0 - 15.0) + 10.0)


static func _when(k: int, seed_: int) -> float:
	return float(k) + 0.50 * (h(k, seed_ * 7 + 1) - 0.5)


static func _where(k: int, seed_: int) -> float:
	var s := 1.0 if (k & 1) == 0 else -1.0
	if h(k, seed_ * 7 + 3) < 0.08:
		s *= -0.6
	return s * (0.50 + 0.50 * h(k, seed_ * 7 + 2))
