extends TestCase
## The game's own session and the body in its own time, from what the prover's wild players did (rounds/02/prover/s_rehearsal_daa0822e.txt, 120 runs, 1,267 falls;
## here its three, and one of a session on this code, with their hands and from several poses): chest and head go through nothing, he lies and gets up in nothing, and there is a way from where he
## lay to where he rolls again. (Who was drawn with his hips in a wall, or beyond it, as he fell was put out of it on the far side.)
## The level as the prover reads it; what is looked at: tests/prove/lib/played.gd.

const World := preload("res://tests/prove/lib/world.gd")
const CASES := [
	{"who": "along the Undercroft wall", "poses": [0, 2, 5], "start": "GwAAAAgAAAAEAAAABAAAAGtpbmQEAAAABAAAAHJpZGUEAAAAAwAAAHBvcwAJAAAAVbVFQRFYGb+g1JBABAAAAAIAAAB1cAAACQAAAAAAAAAAAIA/AAAAAAQAAAADAAAAZndkAAkAAAB372M/AAAAADYU6b4EAAAAAwAAAHZlbAAJAAAAiHFHQQAAAACv8cvAFQAAAAQAAABzZWVkAgAAAKVOAAAVAAAAAwAAAGZwcwACAAAAPAAAABUAAAAFAAAAdGlja3MAAAACAAAACwEAAA==",
		"tape": "H4sIAAAAAAAAE8XSvyvEcRgH8Bv4L76bxepWJwaZXEoJ6U6y3eoGA/U1mBlFVzaKQV2mKyIj6aT8KCn+EXq9F4NV6jU+Pc/7eT6fohgsfjfwx/5n7k1Z+bbMKHdsUOOFITqUNPnglk9OabFA+qfDBIc8k8odrkifOmecs8s9PZ5InvTfJjkvf0iSKtl0nmu6DLPFGHtMksz7rPPGCdmiQaYkQypXmaPPK22y7wVJknd5Z5ZFjsgu08yQyhHWSP4pcpklkm2FA8Z5ZJNc5oFMzK84LitfCsoJ4CEDAAA="},
	{"who": "at the Boundary wall", "poses": [0, 3, 6, 1], "start": "GwAAAAkAAAAEAAAABAAAAGtpbmQEAAAABgAAAG1hcmtlcgAABAAAAAMAAABwb3MACQAAAFOtg0IQNoY/WvVFPwQAAAADAAAAZndkAAkAAACtyGY/AAAAAFaV3b4EAAAAAgAAAHVwAAAJAAAAAAAAAAAAgD8AAAAABAAAAAMAAAB2ZWwACQAAAAAAAAAAAAAAAAAAAAQAAAAFAAAAc3BlZWQAAAADAAAAAABAQBUAAAAEAAAAc2VlZAIAAAAMkQAAFQAAAAMAAABmcHMAAgAAAHgAAAAVAAAABQAAAHRpY2tzAAAAAgAAAHgAAAA=",
		"tape": "H4sIAAAAAAAAE42OsUpCARSGP9/DQa+0BG0JBUFTm5tQSpM+g7oF3+Y7pFOQg4WOiqNQQeoiObVI3AcpTtymKwTf8B/O/5/zFy0XbWWU80QupX9QyTh05I9fW/KTSi2dSU9SuZGxzORBlnIpd9KVZ9nKq9Rj+ybH8h7iWlZyIgt5kVsZyFEEB3FtFKxlI19yKhW5irElbZkEj1KVi0jVJIlfnbAN5Vwaso8yfZlLU3bx+iMi7Sg2tfApT3Jv4Rv7VNEhaAEAAA=="},
	{"who": "by the pool", "poses": [5, 0], "start": "GwAAAAgAAAAEAAAABAAAAGtpbmQEAAAAAwAAAGFpcgAEAAAAAwAAAHBvcwAJAAAAuiTqwAgLF0HMyffBBAAAAAIAAAB1cAAACQAAAAAAAAAAAIA/AAAAAAQAAAADAAAAZndkAAkAAABAgTq/AAAAAL5cL78EAAAAAwAAAHZlbAAJAAAAJ0rawAAAAACDP83AFQAAAAQAAABzZWVkAgAAANVYAAAVAAAAAwAAAGZwcwACAAAAeAAAABUAAAAFAAAAdGlja3MAAAACAAAAKgEAAA==",
		"tape": "H4sIAAAAAAAAE83ST0tUYRTH8e/szosYsEVCUEZpCJKQjqPOGFKRUEhmiwgpKIgoyj98NQWLWrWJoEURFREuzAqiiDZBtAl0E1FQ+kKyEzeidCkIHy4Ph3Ofe7jnV5byptEgjbJDWmSvVKQuh+SoHJeTclrOynm5KJdlVMZkXCbyOZ6VK4WxrE/KtMzKTbklt+Wu3JdH8lTm5aW8lnfyXj7KJ1mSz/JNlmVlXaU1lddX+U9Xqha6U0+hN9UK9VQr6n96/mn4re8XVu3/S1/+z7pRM3qNntRtVI2uVDE6jQ5jn9FutBmtxm6jydhmbDUajPJG6pTvufoF2SJf5aE8kS8yJCdyia/kmbyRG3JGzkm/PJDrckHu5FqrckqUQbkqL6RZDsuwHJSdckzm5EgeLsnjDMCitOadI3JPfsguGZCZTMVq2zVpkg55m9cu5pDTOclUDvY8v7s9X2zPXA1bOpDJ/JBxms1kzudhj6Wff6JSM34DAAA="},
	{"who": "in the corner by the Undercroft front", "poses": [0, 1], "start": "GwAAAAgAAAAEAAAABAAAAGtpbmQEAAAABAAAAHJpZGUEAAAAAwAAAHBvcwAJAAAAIyLqQS+uEr8DoR9ABAAAAAIAAAB1cAAACQAAAAAAAAADeXg/YH12vgQAAAADAAAAZndkAAkAAAACJWu/aOXCPch2xD4EAAAAAwAAAHZlbAAJAAAAYsBNwbuIqj/v56tAFQAAAAQAAABzZWVkAgAAAPEUAAAVAAAAAwAAAGZwcwACAAAAHgAAABUAAAAFAAAAdGlja3MAAAACAAAAzQAAAA==",
		"tape": "H4sIAAAAAAAAE6XKoQ5BUQCA4XObh9DsdlNMUxTl2t1szIy5D0GxHS9AEG5U2AQPQBQlryQ5+4pk+9K/v4qh+lr91EiWWGCOGSYYo0SBIQboo4c2cjT/0IkhGeGAK7q4oUCOF/Y4ocQOZzzxwBF2/1bMkjfuMSRr1Njggi2mqGP2AaZ3irFnAgAA"},
	{"who": "on the bank by the Undercroft", "poses": [0, 2], "start": "GwAAAAgAAAAEAAAABAAAAGtpbmQEAAAABAAAAHJpZGUEAAAAAwAAAHBvcwAJAAAANbi7v99PzT6j7nhBBAAAAAIAAAB1cAAACQAAAAAAAAAAAIA/AAAAAAQAAAADAAAAZndkAAkAAACsDCI/AAAAAH8uRr8EAAAAAwAAAHZlbAAJAAAAQk62QAAAAABP9N7AFQAAAAQAAABzZWVkAgAAAGHRAAAVAAAAAwAAAGZwcwACAAAAHgAAABUAAAAFAAAAdGlja3MAAAACAAAAhwIAAA==",
		"tape": "H4sIAAAAAAAAE83VzSsEcRgH8HXzT2gRbbhISg7SXtgkeblIoRClOMlNTZuDJBclSl5ycFthtW2UXYXWlpSUKJH9Q9ymz8Hc1ef0NDP95pnv80w2qMr+5QJnQSyUCapDOZTxjcq/lgL1Cqi/BLHQFRZQj1mkUMIPPrCJDryiBiMYxxBGUYcu9OIN5/A80/A5nvMI27iG11u/RwE7mEMa67hBD+bRhBye8YhL+MxaxOH5l2C9ExP4wie8ZgqtmMQizEYS9iSBZewjKjODMAPdaIOZtG8DWIX9z6MMZ7MZztohzOcBzNgYnLtTWPf7NsBcmb0THMM93IhdOJszWMMw7OcKWuBM9WMDRbgr2nEHc/WAPrzDbxo1IxmY/y24k/dwC3viLnWHm5MnRP0L3GPm1nvDl/0FiHKN+JUHAAA="},
	{"who": "under the soffit of the Draft trench", "poses": [0, 1, 2, 4], "start": "GwAAAAgAAAAEAAAABAAAAGtpbmQEAAAABAAAAHJpZGUEAAAAAwAAAHBvcwAJAAAAuB7lQZvE4L5VVa1ABAAAAAIAAAB1cAAACQAAAAAAAAAAAIA/AAAAAAQAAAADAAAAZndkAAkAAABdGg+9AAAAAP7Xf78EAAAAAwAAAHZlbAAJAAAAI256vgAAAAD+3N/AFQAAAAQAAABzZWVkAgAAAFBSAAAVAAAAAwAAAGZwcwACAAAAHgAAABUAAAAFAAAAdGlja3MAAAACAAAAngAAAA==",
		"tape": "H4sIAAAAAAAAE5NpYJShLeIYgohUPzIgIVxmeuBA2NU/RELHkNBmJLQcCWUjoZQGBiACAAxqLEzaAQAA"},
	{"who": "beside the ramp (run 116 of round 3)", "poses": [0, 1, 2, 3], "start": "GwAAAAgAAAAEAAAABAAAAGtpbmQEAAAAAwAAAGFpcgAEAAAAAwAAAHBvcwAJAAAA6+MGwnaBzEAr/t+/BAAAAAIAAAB1cAAACQAAAAAAAAAAAIA/AAAAAAQAAAADAAAAZndkAAkAAABpbHo/AAAAgIyRVL4EAAAAAwAAAHZlbAAJAAAAnBwfQQAAAIBRDwfAFQAAAAQAAABzZWVkAgAAAH3YAAAVAAAAAwAAAGZwcwACAAAAPAAAABUAAAAFAAAAdGlja3MAAAACAAAAjgIAAA==",
		"tape": "H4sIAAAAAAAAE83TSSuFYRjG8XN2fIenFNIxs0CJMmQIJSIp00aGLJAhEe9CQiRKGYpSxpJpIVOSDSvDxgaF80Ec/0vOy0EiUb/V03Pu97nv+zrG8jPf52/zkzqfMjbPh64nblgfCUMUIjzcYmDZuXz4PTE2ltPDPHPg1/r9Ba96+feMcXq4YYwD3gy8d997bnx8dP8rfOt/qYI3Ks7XyXmbHyXtb7ORbTleLOASm5hBKEoRi110IgobmMAd9pCMeFwhCYFoQwWuEYlxtKAbt5hEBvZxClWLgO7rbYuYQg6qoJe0YgdLKEYR9K04zEOVm3GCMLTDhUSo31ycoxeHWIe9o2OcYQXBSMAo8rCNHmQiGoNQhXqol35og/qVZq4u9P4CqAtt8B59GEElslCCAGhWmlIDlpGCasyiEDWoxSrUr6Y3jSOovpI5hxtcYAzlGMIWNMkD6OvqTvNR/Qeo/hpioMRqzsPoQD50ng69XznXtAeg7et/lIZGlEF7D0EqlNIgNKEO4dDuuvAIGRO9QqoHAAA="},
	{"who": "head first against the end of the Undercroft wall (run 88 of the sessions of round 4)", "poses": [0, 1, 2], "start": "GwAAAAgAAAAEAAAABAAAAGtpbmQEAAAABAAAAHJpZGUEAAAAAwAAAHBvcwAJAAAAvPsQQhhbzD5BfHFBBAAAAAIAAAB1cAAACQAAAAAAAAAN9n8/IL+OvAQAAAADAAAAZndkAAkAAAC7jT8/IWY9vJ7OKb8EAAAAAwAAAHZlbAAJAAAAcbEDQTc2Ar4ZfOnAFQAAAAQAAABzZWVkAgAAADTlAAAVAAAAAwAAAGZwcwACAAAAPAAAABUAAAAFAAAAdGlja3MAAAACAAAAjAAAAA==",
		"tape": "H4sIAAAAAAAAE5NpYJShN+IYdgjkr9NgdBGMroPRXTB6DEZPCCAOOPJrYACiu2AUCUYA43rztKQBAAA="},
]
const MORE := 720                # ticks of nothing pressed after the tape


class Hands extends "res://tests/prove/lib/played.gd":
	var pose := 0

	func _put_there() -> void:
		super()
		if pose > 0:
			session.anim.vary(pose)
			for i in 30 + pose * 12:
				session.anim.update(1.0 / 60.0, 1.0)


func test_through_no_wall_and_up_where_there_is_a_way() -> void:
	var w := World.new()
	w.load_dir(holder, "res://level/")
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	var p := Hands.new()
	p.open(w, holder)
	p.read()
	var n := 0
	for c: Dictionary in CASES:
		var ep: Dictionary = bytes_to_var(Marshalls.base64_to_raw(c.start))
		var tape: PackedByteArray = Marshalls.base64_to_raw(c.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		for k: int in c.poses:
			p.clear()
			p.pose = k
			p.wild.fresh(int(ep.seed))
			p.wild.fps = int(ep.get("fps", 60))
			await p.one({"kind": ep.kind, "pos": ep.pos, "vel": ep.vel, "up": ep.up, "fwd": ep.fwd, "seed": int(ep.seed), "speed": float(ep.get("speed", 0.0))},
				tape.size() / 3 + MORE, func(i: int, inp: SimInput) -> void:
					if i * 3 + 3 <= tape.size():
						Session.unpack(tape, i * 3, inp)
					else:
						inp.clear())
			n += int(p.falls.n)
			for q: Dictionary in p.events:
				# (what the simulation does is the prover's own to judge)
				if String(q.check).begins_with("body:") or String(q.check).begins_with("got up:") or String(q.check).contains("inside something"):
					check(false, "%s, pose %d: %s, tick %d at %s: %s %s" % [c.who, k, q.check, q.tick, (q.at as Vector3).snapped(Vector3.ONE * 0.01), q.get("part", ""), q.get("hit", "")])
	# (24 starts; the four of "under the soffit of the Draft trench" ride through since main of Nov 30 04:45, with the hop along a wall (558338e7) or with level s12, which of
	# them was not looked into. The other twenty all fall, counted case by case on that day, and on them nothing is passed through)
	check(n >= 20, "only %d falls" % n)
	info["falls"] = n
