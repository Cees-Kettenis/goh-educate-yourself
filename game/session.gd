extends Node
## Discovery is independent of ENet so a direct connection works without broadcasts.
signal changed
signal rooms_changed
signal left(reason: String)

const Race = preload("res://game/race.gd")
const PORT = 37951
const DISCOVERY = 37952
const PROTOCOL = "goh-trivia-16"
var race = Race.new()
var relaxed := false
var fast_travel := false
var quick_rivals := false
var persist := true
var save_dir = "user://"
var s: Dictionary = {}
var mode := "off"
var rooms := {}
var udp := PacketPeerUDP.new()
var peer: ENetMultiplayerPeer
var next_scan := 0
var deadline := 0
var phase_end_ms := 0
var paused_at := -1
var paused_ms := 0
var advance := 0.0
var local_id := 1
var gear := 0
var avatar := 0
var look = ["", "", ""]
var nickname := ""


func traveller(profile):
	gear = profile.gear
	avatar = profile.avatar
	nickname = profile.nickname
	look = profile.look.duplicate()


@rpc("any_peer", "call_remote", "reliable")
func join_traveller(animal: int, style: int, items: Array, alias_name: String):
	if mode != "host" or race.s.phase != "lobby":
		return
	if (
		animal < 0
		or animal not in Race.CAST
		or style < 0
		or style > Race.Cup.CROWN
	):
		return
	if not preload("res://game/clothes.gd").valid(items):
		return
	var sender = multiplayer.get_remote_sender_id()
	for person in race.s.players:
		if person.id != sender or person.ready:
			continue
		person.gear = style
		person.look = items.duplicate()
		person.nickname = (
			alias_name
			. replace("\n", " ")
			. replace("\r", " ")
			. replace("\t", " ")
			. strip_edges()
			. left(12)
		)
		# A customised traveller can share a species. Keep default lobby picks distinct.
		if race.available(animal) or person.nickname or items != ["", "", ""]:
			person.avatar = animal
		for other in race.s.players:
			if other.id != sender and Race.display(other) == Race.display(person):
				person.nickname = (
					Race.display(person).left(10) + " " + str(race.s.players.find(person) + 1)
				)
		publish()
		return


func _ready():
	multiplayer.peer_connected.connect(_connected)
	multiplayer.peer_disconnected.connect(_disconnected)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_failed)
	multiplayer.connected_to_server.connect(
		func():
			local_id = multiplayer.get_unique_id()
			join_traveller.rpc_id(1, avatar, gear, look, nickname)
	)


func close():
	mode = "off"
	paused_at = -1
	paused_ms = 0
	advance = 0
	phase_end_ms = 0
	udp.close()
	if peer:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		peer.close()
		peer = null
	rooms.clear()
	local_id = 1
	race = Race.new()
	race.persist = persist
	race.save_dir = save_dir
	s = {}


func leave(reason: String):
	close()
	left.emit(reason)


func _failed():
	if mode in ["guest", "connecting"]:
		leave.call_deferred("Could not reach the host. Check the address or try again.")


func host(lan: bool):
	close()
	if lan:
		peer = ENetMultiplayerPeer.new()
		if peer.create_server(PORT, Race.MAX_PLAYERS - 1) != OK or udp.bind(DISCOVERY) != OK:
			leave("Could not host. Another game may already be using these ports.")
			return
		multiplayer.multiplayer_peer = peer
		mode = "host"
	else:
		mode = "local"
	race.add(1)
	var first = race.s.players[0]
	first.avatar = avatar
	first.gear = gear
	first.look = look.duplicate()
	first.nickname = nickname
	if not lan:
		race.add(1)
	publish()


func travel(tour, code, cup = -1, restore = false):
	close()
	mode = "local"
	var ok = tour.resume(race) if restore else tour.start(race, code, cup)
	if ok:
		publish()
	else:
		close()
	return ok


func browse():
	close()
	mode = "browse"
	if udp.bind(0) == OK:
		udp.set_broadcast_enabled(true)
	next_scan = 0


func join(address: String):
	if not address.is_valid_ip_address() or ":" in address:
		leave("Enter the host's IPv4 address, for example 192.168.1.10.")
		return
	close()
	peer = ENetMultiplayerPeer.new()
	if peer.create_client(address, PORT) != OK:
		leave("Could not join the lobby.")
		return
	mode = "connecting"
	deadline = Time.get_ticks_msec() + 6000
	multiplayer.multiplayer_peer = peer


static func addresses() -> String:
	var ips = []
	for ip in IP.get_local_addresses():
		if ":" not in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			ips.append(ip)
	return "   /   ".join(ips)


func _connected(id: int):
	if mode == "host":
		if race.add(id):
			publish()
		else:
			peer.disconnect_peer(id)


func _disconnected(id: int):
	if mode != "host":
		return
	for p in race.s.players:
		if p.id == id:
			if race.s.phase == "lobby":
				race.s.players.erase(p)
			else:
				# Keep their piece in the race, controlled from the host's keyboard.
				p.id = 1
			publish()
			break


func command(op: String, value := 0):
	if paused_at >= 0:
		return
	if mode == "guest":
		request.rpc_id(1, s.seq, op, value)
	elif mode in ["local", "host"]:
		_apply(1, op, value)


@rpc("any_peer", "call_remote", "reliable")
func request(seq: int, op: String, value: int):
	if mode != "host" or (seq != s.seq and s.phase != "lobby"):
		return
	_apply(multiplayer.get_remote_sender_id(), op, value)


func _apply(id: int, op: String, value: int):
	# Check the clock here too. An input event can arrive before the frame tick.
	if expire_phase():
		return
	if race.act(id, op, value, mode == "host"):
		publish()


func pause_local(paused: bool):
	if mode != "local" or paused == (paused_at >= 0):
		return
	if paused:
		paused_at = Time.get_ticks_msec()
	else:
		paused_ms += Time.get_ticks_msec() - paused_at
		paused_at = -1


# Question, timeout reveal and cup event deadlines share the same match clock.
func match_time_ms() -> int:
	return (paused_at if paused_at >= 0 else Time.get_ticks_msec()) - paused_ms


func time_left_ms() -> int:
	return maxi(0, phase_end_ms - match_time_ms())


func expire_phase() -> bool:
	if phase_end_ms == 0 or time_left_ms() > 0 or mode not in ["local", "host"]:
		return false
	if race.s.phase == "question":
		race.expire_question()
	else:
		race.finish_reveal()
	publish()
	return true


func question_ms():
	return 30000 if race.tour and relaxed else Race.QUESTION_MS


func movement_speed():
	if race.player_is_bot():
		return Race.BOT_SPEED * (1.6 if quick_rivals else 1.0)
	return 1.75 if race.tour and fast_travel else 1.0


func publish():
	# A disconnect can republish the same phase. Keep the original deadline.
	if race.s.phase != s.get("phase"):
		if race.s.phase == "order_die":
			advance = Race.ROLL_SECONDS + 0.18
		elif race.s.phase in Race.MOVE_PHASES:
			advance = (
				Race.movement_delay(race.s)
				+ Race.Cup.flight_time(race.s)
				+ absi(race.player().pos - race.s.origin) * Race.STEP_SECONDS
				+ 0.32
			)
		if race.player_is_bot():
			if race.s.phase == "roll":
				advance = 0.20 if quick_rivals else 0.40
			elif race.s.phase in ["reveal", "event"]:
				advance = 0.50 if quick_rivals else 0.84
		if race.s.phase in Race.MOVE_PHASES:
			advance /= movement_speed()
		if race.s.phase == "question":
			phase_end_ms = match_time_ms() + question_ms()
		elif race.s.phase == "reveal" and race.s.chosen == -1:
			phase_end_ms = match_time_ms() + Race.TIMEOUT_REVEAL_MS
		else:
			phase_end_ms = 0
	# Simultaneous submissions may refer to the same question snapshot.
	if race.s.phase != "question" or s.get("phase") != "question":
		race.s.seq += 1
	s = race.s.duplicate(true)
	if mode == "host":
		sync.rpc(PROTOCOL, s, time_left_ms())
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func sync(version: String, state: Dictionary, remaining_ms: int):
	if mode not in ["connecting", "guest"]:
		return
	if version != PROTOCOL:
		leave.call_deferred("You need the same game version as the host.")
		return
	mode = "guest"
	phase_end_ms = Time.get_ticks_msec() + remaining_ms if remaining_ms > 0 else 0
	s = state
	changed.emit()


func _process(delta):
	if paused_at >= 0:
		return
	expire_phase()
	if advance > 0:
		advance -= delta
		if advance <= 0:
			if race.player_is_bot() and race.s.phase == "roll":
				race.act(race.player().id, "roll", 0, false)
			elif race.player_is_bot() and race.s.phase == "reveal":
				race.finish_reveal()
			elif race.player_is_bot() and race.s.phase == "event":
				race.finish_event(race.s.event_won)
			elif race.s.phase == "order_die":
				race.finish_opening_roll()
			else:
				race.landed()
			publish()
	var now = Time.get_ticks_msec()
	if mode == "connecting" and now > deadline:
		leave("Lobby unavailable. Check that the host is still waiting.")
	if mode not in ["host", "browse"] or not udp.is_bound():
		return
	if mode == "browse" and now >= next_scan:
		next_scan = now + 1800
		for ip in ["255.255.255.255", "127.0.0.1"]:
			udp.set_dest_address(ip, DISCOVERY)
			udp.put_packet(PROTOCOL.to_utf8_buffer())
		for ip in rooms.keys():
			if now - rooms[ip].time > 4200:
				rooms.erase(ip)
				rooms_changed.emit()
	for i in mini(16, udp.get_available_packet_count()):
		var msg = udp.get_packet().get_string_from_ascii()
		var ip = udp.get_packet_ip()
		if (
			mode == "host"
			and msg == PROTOCOL
			and s.phase == "lobby"
			and s.players.size() < Race.MAX_PLAYERS
		):
			udp.set_dest_address(ip, udp.get_packet_port())
			udp.put_packet(
				(
					("%s|%d|%d|%d" % [PROTOCOL, s.country, s.length, s.players.size()])
					. to_ascii_buffer()
				)
			)
		elif mode == "browse" and msg.begins_with(PROTOCOL + "|"):
			var parts = msg.split("|")
			if (
				parts.size() != 4
				or not parts[1].is_valid_int()
				or int(parts[1]) not in range(Race.COUNTRIES.size())
				or not int(parts[2]) in Race.LENGTHS
			):
				continue
			var desc = (
				"%s   •   %d spaces   •   %d/6"
				% [Race.COUNTRIES[int(parts[1])], int(parts[2]), int(parts[3])]
			)
			var fresh = not rooms.has(ip) or rooms[ip].desc != desc
			rooms[ip] = {"time": now, "desc": desc}
			if fresh:
				rooms_changed.emit()
