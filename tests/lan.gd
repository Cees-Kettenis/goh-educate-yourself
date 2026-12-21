extends SceneTree
## Start with -- host then run another copy with -- guest.
const Session = preload("res://game/session.gd")
var session = Session.new()
var host := false
var last_seq := -1
var seen := 0
var forfeited := false
var saw_setback := false


func _initialize():
	run.call_deferred()


func run():
	root.add_child(session)
	session.persist = false
	host = "host" in OS.get_cmdline_user_args()
	session.gear = 4 if host else 2
	session.avatar = 1 if host else 4
	session.look = ["NL", "ID", "MY"] if host else ["JP", "FR", "NL"]
	session.nickname = "Meranti" if host else "Pandan"
	session.left.connect(
		func(reason):
			printerr(reason)
			quit(1)
	)
	if host:
		session.host(true)
		if "party" in OS.get_cmdline_user_args():
			session.command("party")
		session.command("country", Session.Race.COUNTRIES.find("Brazil"))
	else:
		session.browse()
	while Time.get_ticks_msec() < 35000:
		await process_frame
		if session.mode == "browse" and session.rooms.has("127.0.0.1"):
			print("Discovered ", session.rooms["127.0.0.1"])
			assert(session.rooms["127.0.0.1"].desc.begins_with("Brazil"))
			session.join("127.0.0.1")
		if session.mode == "host" and session.advance > 0:
			session.advance = 0.001
		var s = session.s
		if s.is_empty() or s.seq == last_seq:
			continue
		last_seq = s.seq
		if s.phase == "lobby":
			if s.players.size() < 2:
				continue
			if not host:
				if s.players[1].get("nickname", "") == "Pandan" and not s.players[1].ready:
					session.command("ready")
			elif s.players[1].ready:
				session.command("start")
				# Make the guest's first roll reach END, even on a one.
				session.race.s.players[1].pos = s.length - 1
				session.publish()
			continue
		if s.phase == "over":
			assert(seen > 0 and forfeited and saw_setback)
			assert(s.players[0].gear == 4 and s.players[1].gear == 2)
			assert(s.players[0].avatar == 1 and s.players[1].avatar == 4)
			assert(
				s.players[0].look == ["NL", "ID", "MY"] and s.players[1].look == ["JP", "FR", "NL"]
			)
			assert(s.players[0].nickname == "Meranti" and s.players[1].nickname == "Pandan")
			assert(s.players[s.turn].pos == s.length)
			assert(s.turn in s.finishers and s.order.size() == 2 and s.opening.size() == 2)
			assert(not s.players[s.turn].cap)
			assert(s.players[s.turn].points >= 8)
			print("Knowledge points ", s.players.map(func(p): return p.points))
			print(
				"LAN game finished at snapshot ",
				s.seq,
				" winner ",
				s.turn,
				" after ",
				s.round,
				" rounds"
			)
			await create_timer(0.3 if host else 0.1).timeout
			session.close()
			quit()
			return
		# The first guest deliberately lets the host clock run out.
		if s.phase == "question":
			assert(session.time_left_ms() > 0 and session.time_left_ms() <= 15000)
			if s.turn == 1 and not forfeited:
				assert(s.players[1].pos == s.length and s.level == 3)
				print("Guest waiting at ", Time.get_ticks_msec())
				continue
		if s.phase == "reveal" and s.chosen == -1:
			assert(s.turn == 1 and s.bonus == 0 and not forfeited)
			assert(s.players[1].cap and not s.players[0].cap)
			assert(s.level == 3 and s.players[s.turn].pos == s.length)
			print("Guest timed out at ", Time.get_ticks_msec())
			forfeited = true
			continue
		if s.phase == "setback":
			assert(
				s.setback_dice.size() == 2 and s.setback_dice.all(func(d): return d in range(1, 7))
			)
			assert(
				(
					s.origin == s.length
					and s.players[s.turn].pos == s.length - (s.setback_dice[0] + s.setback_dice[1])
				)
			)
			print("Penalty dice ", s.setback_dice, " moved player to ", s.players[s.turn].pos)
			assert(s.players[s.turn].next_sides == 6 and s.players[s.turn].cap)
			saw_setback = true
		if (
			s.phase == "reveal"
			and s.players[s.turn].total == 1
			and s.players[s.turn].pos != s.length
		):
			assert(s.stamp in s.players[s.turn].stamps)
		if s.phase == "question" and s.party_kind:
			var seat = 0 if host else 1
			assert(not s.has("correct") and not s.has("chosen") and not s.has("votes"))
			if seat in s.participants and seat not in s.locked:
				seen += 1
				session.command(
					"vote", seat * 4 + (s.options.find(session.race.answer) if host else 0)
				)
				print("Party vote for ", s.party_kind)
			continue
		if s.players[s.turn].id != session.local_id:
			continue
		match s.phase:
			"order":
				assert(s.opening.size() == s.turn)
				session.command("opening_roll")
			"roll":
				assert(s.opening[s.order[0]] >= s.opening[s.order[1]])
				session.command("roll")
			"question":
				seen += 1
				session.command("answer", s.options.find(session.race.answer) if host else 0)
			"reveal":
				session.command("next")
	printerr("Timed out at ", session.mode, " ", last_seq)
	quit(1)
