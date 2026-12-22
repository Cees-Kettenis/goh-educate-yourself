extends RefCounted
## Only the host mutates a race. Clients receive a snapshot without the answer key.

static var COUNTRIES = preload("res://game/destinations.gd").names
const LENGTHS = [30, 50, 70]
# Keep the original model IDs for saved travellers and the portrait atlas.
const CAST = [0, 1, 2, 3, 4, 9]
const NAMES = {0: "Jia Ren", 1: "Cees", 2: "Faris", 3: "Bexter", 4: "Jayid", 9: "Anne"}
const SETBACK_LINES = {
	0: "I meant to do that.",
	1: "I checked the maths twice.",
	2: "Wake me when we get there.",
	3: "This was always Plan B.",
	4: "So much for dinner at six.",
	9: "At least I know the way."
}
const SPECIES = {0: "Corgi", 1: "Polar bear", 2: "Kitten", 3: "Tiger", 4: "Horse", 9: "Koala"}
const BIO = {
	0: "A loud Chinese corgi who insists he’s British. His trivia record inspired this game.",
	1: "Curious, systematic and stubborn. Wants the facts, then the next question.",
	2: "Ten things on the go, eight forgotten. Always has time for a friend and a catnap.",
	3: "Goofy boss, big ideas. His team makes them happen. Married to his ‘Kuala’, Anne.",
	4: "Quietly gets the job done. Always makes it home for family dinner.",
	9: "Crossed borders for love. Bexter’s ‘Kuala’ collects stories from every culture."
}
const QUIPS = {
	0:
	[
		[
			"I KNEW IT! Sorry, was I loud?",
			"One for the British delegation!",
			"They made a whole game about me!"
		],
		[
			"I said B! Internally.",
			"Right. Now I see why they made this game.",
			"In my defence, I was very confident."
		]
	],
	1:
	[
		["Checks out. Next.", "Good. What else can we test?", "Process of elimination. Works."],
		["Nope. I want to know why.", "Run that by me again.", "Fine. Change the method."]
	],
	2:
	[
		[
			"Oh! I was doing that one too.",
			"Need a hand with yours?",
			"That’s two things done. Eight to go."
		],
		["Was that today?", "I forgot what I was remembering.", "All good. Want to sit here?"]
	],
	3:
	[
		[
			"I had a vision. The team did the rest!",
			"Kuala, did you see that?",
			"Promotions for everyone!"
		],
		[
			"Great vision. Wrong slide.",
			"Team, let’s call that a prototype.",
			"Kuala, we need a new plan."
		]
	],
	4:
	[
		["Done. Back to the family.", "One more for the fridge.", "Just getting it done."],
		["Back to work.", "I’ll get the next one.", "Worth another try."]
	],
	9:
	[
		[
			"Wait till I tell Bexter!",
			"I came for love. I stayed for the stories.",
			"Can we visit there next?"
		],
		[
			"What’s the story behind it?",
			"That’s a new one for me!",
			"Bexter, your Kuala needs a map."
		]
	]
}
const LEVELS = ["Easy", "Hard", "Impossible", "Goh Educate Yourself"]
const COLORS = [Color("19bf87"), Color("308bec"), Color("9f63ef"), Color("f55260")]
const EXTRA_SPACES = [1, 2, 4, 6]
const POINTS = [1, 3, 5, 8]
const MISS_SIDES = [6, 5, 4, 3]
const STAR_BONUS = 2
const EVENT_BONUS = 3
const MAX_PLAYERS = 6
const QUESTION_MS = 15000
const TIMEOUT_REVEAL_MS = 5000
const BOT_SPEED = 2.8
const STEP_SECONDS = 0.30
const ROLL_SECONDS = 1.06
const SETBACK_SPIN = 0.82
const SETBACK_SECONDS = SETBACK_SPIN + 0.75
const MOVE_PHASES = ["moving", "bonus", "setback"]

var s = {"phase": "lobby", "country": 0, "length": 50, "players": [], "turn": 0, "seq": 0}
const Cup = preload("res://game/cup_route.gd")
const Deck = preload("res://game/deck.gd")
var deck
var tour
var persist = false
var save_dir = "user://"
var votes = {}  # Host only. Never published until grading.
var answer := ""
var fact := ""


static func display(person):
	return person.get("nickname", "") if person.get("nickname", "") else NAMES[person.avatar]


func add(id: int) -> bool:
	if s.phase != "lobby" or s.players.size() >= MAX_PLAYERS:
		return false
	for i in CAST:
		if available(i):
			s.players.append({"id": id, "avatar": i, "ready": id == 1})
			return true
	return false


func available(i: int) -> bool:
	for p in s.players:
		if p.avatar == i:
			return false
	return i in CAST


func can_start(lan: bool) -> bool:
	if s.players.size() < (2 if lan else 1):
		return false
	for p in s.players:
		if not p.ready:
			return false
	return true


func setup(actor: int, op: String, value: int, lan: bool) -> bool:
	if s.phase != "lobby":
		return false
	if op == "pick":
		var slot := value / 10
		if (
			value < 0
			or slot >= s.players.size()
			or s.players[slot].id != actor
			or value % 10 not in CAST
		):
			return false
		if not available(value % 10):
			if lan:
				return false
			for other in s.players:
				if other.avatar == value % 10:
					other.avatar = s.players[slot].avatar
					break
		s.players[slot].avatar = value % 10
		s.players[slot].ready = actor == 1
		return true
	if op == "ready" and actor != 1:
		for p in s.players:
			if p.id == actor:
				p.ready = not p.ready
				return true
	if actor != 1:
		return false
	match op:
		"party":
			s.party = not s.get("party", false)
			for p in s.players:
				p.ready = p.id == 1
		"country", "length":
			if (
				(op == "length" and not value in LENGTHS)
				or (op == "country" and (value < 0 or value >= COUNTRIES.size()))
			):
				return false
			s[op] = value
			for p in s.players:
				p.ready = p.id == 1
		"add":
			return not lan and add(1)
		"remove":
			if lan or s.players.size() < 2 or value < 0 or value >= s.players.size():
				return false
			s.players.remove_at(value)
		"start":
			if not can_start(lan):
				return false
			start()
		_:
			return false
	return true


func make_deck(country):
	return Deck.new(COUNTRIES[country], persist, save_dir)


func start():
	for p in s.players:
		p.merge(
			{
				"pos": 0,
				"sixes": 0,
				"backtracked": 0,
				"worst_drop": 0,
				"help_used": false,
				"fork_used": false,
				"risk_used": false,
				"next_sides": 6,
				"points": 0,
				"cap": false,
				"right": 0,
				"total": 0,
				"stamps": []
			},
			true
		)
	deck = make_deck(s.country)
	s.stamp = -1
	s.order = range(s.players.size())
	s.finishers = []
	s.opening = []
	s.turn = 0
	s.round = 1
	s.phase = "order" if s.players.size() > 1 else "roll"
	s.layout_seed = randi()
	s.specials = []
	s.specials.resize(s.length + 1)
	s.specials.fill("")
	s.specials[0] = "Gate"
	s.specials[s.length] = "Gate"
	var count = roundi((s.length - 1) * 5.0 / 14)
	var marks = []
	for i in count:
		marks.append(["Shield", "Passport", "Lucky", "Passport", "Shield"][i % 5])
	marks.shuffle()
	# Insert one plain space between each pair of sampled positions.
	var slots = range(1, s.length - count + 1)
	slots.shuffle()
	slots = slots.slice(0, count)
	slots.sort()
	for i in count:
		s.specials[slots[i] + i] = marks[i]

	# Deal shields first in each stretch. Easy misses already keep the regular die.
	s.tiles = [-1]
	for first in range(1, s.length, 10):
		var bag = [0, 0, 0, 0, 1, 1, 1, 2, 2, 3]
		bag.shuffle()
		var last = mini(first + 10, s.length)
		s.tiles.resize(last)
		for pos in range(first, last):
			if s.specials[pos] == "Shield":
				var index = bag.find_custom(func(level): return level > 0)
				s.tiles[pos] = bag.pop_at(index)
		for pos in range(first, last):
			if s.specials[pos] != "Shield":
				s.tiles[pos] = bag.pop_back()
	s.tiles.append(LEVELS.size() - 1)


func finish_opening_roll():
	s.opening.append(s.die)
	if s.opening.size() < s.players.size():
		s.turn += 1
		s.phase = "order"
		return
	# Keep player slots stable for LAN ownership, lobby seats and pawns.
	var tie_rank = s.order.duplicate()
	tie_rank.shuffle()
	s.order.sort_custom(
		func(a, b):
			if s.opening[a] == s.opening[b]:
				return tie_rank[a] < tie_rank[b]
			return s.opening[a] > s.opening[b]
	)
	s.turn = s.order.front()
	s.phase = "roll"


func player() -> Dictionary:
	return s.players[s.turn]


func act(actor: int, op: String, value: int, lan: bool) -> bool:
	if s.phase == "lobby":
		return setup(actor, op, value, lan)
	if s.phase == "over":
		if tour or actor != 1 or op not in ["again", "surprise"]:
			return false
		if op == "surprise":
			s.country = (s.country + randi_range(1, COUNTRIES.size() - 1)) % COUNTRIES.size()
		s.phase = "lobby"
		if lan:
			for i in range(s.players.size() - 1, 0, -1):
				if s.players[i].id == 1:
					s.players.remove_at(i)
		for p in s.players:
			p.ready = p.id == 1
		return true
	var p = player()
	if s.phase == "question" and s.get("party_kind", ""):
		return op == "vote" and vote(actor, value)
	if actor != p.id:
		return false
	match s.phase:
		"order":
			if op != "opening_roll":
				return false
			s.die = randi_range(1, 6)
			s.phase = "order_die"
		"roll":
			if op == "route" and value in [3, 5] and can_branch(s):
				p.fork_used = true
				s.route = value
				s.die = value
				s.sides = 6
				move(value, "moving")
				return true
			if op != "roll":
				return false
			s.route = 0
			s.sides = p.next_sides
			p.next_sides = 6
			s.die = randi_range(1, s.sides)
			if s.die == 6:
				p.sixes = p.get("sixes", 0) + 1
			move(s.die, "moving")
		"question":
			if op == "help" and not p.get("help_used", false):
				p.help_used = true
				var wrong = [0, 1, 2, 3]
				wrong.erase(s.options.find(answer))
				wrong.shuffle()
				s.hidden = wrong.slice(0, 2)
				return true
			if op != "answer" or value < 0 or value > 3 or value in s.get("hidden", []):
				return false
			resolve_answer(value)
		"reveal":
			if op == "risk" and can_risk(s):
				p.risk_used = true
				ask(mini(3, s.level + 1), s.bonus)
				return true
			if op != "next" or s.chosen == -1:
				return false
			finish_reveal()
		_:
			return false
	return true


# Only the host clock can submit a forfeit. Player input must be an option index.
func resolve_answer(value: int):
	var p = player()
	s.chosen = value
	s.correct = s.options.find(answer)
	s.fact = fact
	s.bonus = 0
	p.total += 1
	if value == s.correct:
		p.right += 1
		p.points += POINTS[s.level]
		p.cap = false
		if p.pos != s.length:
			s.bonus = prize(s)
	elif not s.get("stake", 0) and s.specials[p.pos] != "Shield":
		if s.level == LEVELS.size() - 1:
			p.cap = true
		if p.pos != s.length:
			p.next_sides = MISS_SIDES[s.level]
	# Present the note after the answer, outside the 15-second clock.
	s.stamp = -1
	if tour and s.turn == 0:
		tour.record(s)
	if (
		not p.get("bot", false)
		and p.pos != s.length
		and not s.get("stake", 0)
		and (p.total == 1 or s.specials[p.pos] == "Passport")
	):
		award_stamp()
	if s.get("party_kind", ""):
		score_party()
	s.phase = "reveal"


func finish_reveal():
	if player().pos == s.length:
		if s.chosen == s.correct:
			s.finishers.append(s.turn)
			pass_turn()
		else:
			s.setback_dice = [randi_range(1, 6), randi_range(1, 6)]
			move(-(s.setback_dice[0] + s.setback_dice[1]), "setback")
	elif s.bonus:
		move(s.bonus, "bonus")
	else:
		s.stamp = -1
		pass_turn()


static func movement_delay(state):
	if state.phase == "moving" and state.get("route", 0):
		return .12
	return roll_duration(state.phase)


static func roll_duration(phase: String) -> float:
	match phase:
		"moving":
			return ROLL_SECONDS
		"setback":
			return SETBACK_SECONDS
		_:
			return 0.0


func move(distance: int, phase: String):
	s.phase = phase
	s.origin = player().pos
	if phase == "setback":
		var p = player()
		p.backtracked = p.get("backtracked", 0) - distance
		p.worst_drop = maxi(p.get("worst_drop", 0), -distance)
	player().pos = mini(s.length, s.origin + distance)


func pass_turn():
	s.stake = 0
	s.party_kind = ""
	s.route = 0
	if tour and not s.finishers.is_empty():
		s.phase = "over"
		s.turn = s.finishers.front()
		tour.finish(s)
		return
	var next = s.order.find(s.turn) + 1
	if next == s.order.size():
		if not s.finishers.is_empty():
			s.phase = "over"
			# Finishers are appended in play order. Equal scores favour the later seat.
			s.turn = s.finishers.front()
			for slot in s.finishers:
				if s.players[slot].points >= player().points:
					s.turn = slot
			return
		next = 0
		s.round += 1
	s.turn = s.order[next]
	s.phase = "roll"
	if tour and s.turn == 0:
		tour.checkpoint(s)


func award_stamp():
	var pool = []
	for i in deck.stamps.size():
		if i not in player().stamps:
			pool.append(i)
	if not pool.is_empty():
		s.stamp = pool.pick_random()
		player().stamps.append(s.stamp)


static func reward(state, pos: int):
	return EXTRA_SPACES[state.tiles[pos]] + (STAR_BONUS if state.specials[pos] == "Lucky" else 0)


func finish_event(won):
	if s.phase != "event":
		return
	if won:
		s.bonus = EVENT_BONUS
		move(s.bonus, "bonus")
	else:
		pass_turn()


func landed():
	s.stamp = -1
	if Cup.travelling(s) and s.turn == 0:
		tour.arrive(self)
	if s.phase == "setback":
		s.erase("setback_dice")
		pass_turn()
	elif s.specials[player().pos] == "Event":
		s.phase = "event"
		if player_is_bot():
			s.event_won = tour.rng.randf() < 0.6
	elif s.phase == "bonus" and player().pos != s.length:
		if not player().get("bot", false) and s.specials[player().pos] == "Passport":
			award_stamp()
		pass_turn()
	else:
		var level = s.tiles[player().pos]
		if player().get("bot", false):
			# Rivals simulate their own question without spending a player's card.
			s.level = level
			s.options = ["right", "wrong"]
			answer = "right"
			fact = ""
			resolve_answer(0 if tour.rival_right(s) else 1)
			return
		if s.phase == "moving" and s.get("route", 0) and player().pos != s.length:
			level = 0 if s.route == 3 else 2
		ask(level)


func ask(level, stake = 0):
	s.stake = stake
	s.hidden = []
	s.party_kind = ""
	s.participants = []
	s.locked = []
	s.party_prizes = []
	votes.clear()
	if (
		s.get("party", false)
		and s.players.size() > 1
		and not stake
		and player().pos != s.length
		and s.round % 3 == 2
	):
		var offset = s.order.find(s.turn)
		s.party_kind = ["Everyone", "Duel", "Team up", "Steal"][(s.round / 3 + offset) % 4]
		s.participants = (
			s.order.duplicate()
			if s.party_kind in ["Everyone", "Steal"]
			else [s.turn, s.order[(offset + 1) % s.order.size()]]
		)
	var q = tour.draw(self, level) if tour else deck.draw(level)
	s.topic = q[7]
	s.general = q[9].has("general")
	s.picture = q[9].get("picture", "") if q.size() > 9 else ""
	s.level = level
	s.prompt = q[1]
	s.options = q.slice(2, 6)
	s.options.shuffle()
	answer = q[2]
	fact = q[6]
	for key in ["correct", "chosen", "fact", "bonus"]:
		s.erase(key)
	s.phase = "question"


func player_is_bot():
	return tour != null and player().get("bot", false)


static func can_branch(state):
	var p = state.players[state.turn]
	return (
		state.phase == "roll"
		and not p.get("fork_used", false)
		and p.next_sides == 6
		and p.pos >= 5
		and p.pos + 5 < state.length
		and state.specials[p.pos + 3] not in ["Event", "Shield"]
		and state.specials[p.pos + 5] != "Event"
	)


static func can_risk(state):
	var p = state.players[state.turn]
	return (
		state.phase == "reveal"
		and state.bonus in [1, 2, 3, 4]
		and not p.get("risk_used", false)
		and not state.get("party_kind", "")
		and p.pos + state.bonus < state.length
	)


static func prize(state):
	if state.get("stake", 0):
		return state.stake * 2
	var pos = state.players[state.turn].pos
	return EXTRA_SPACES[state.level] + (STAR_BONUS if state.specials[pos] == "Lucky" else 0)


func vote(actor, value):
	var slot = value / 4
	if value < 0 or slot not in s.participants or s.players[slot].id != actor or votes.has(slot):
		return false
	votes[slot] = value % 4
	s.locked.append(slot)
	if votes.size() == s.participants.size():
		resolve_answer(votes[s.turn])
	return true


func expire_question():
	resolve_answer(votes.get(s.turn, -1))


func score_party():
	# Off-turn answers can earn tiebreak points, never a movement or a penalty.
	var right = votes.keys().filter(func(i): return votes[i] == s.correct)
	var winners = []
	match s.party_kind:
		"Everyone":
			winners = right
		"Duel":
			if right.size() == 1:
				winners = right
		"Team up":
			if right.size() == 2:
				winners = right
		"Steal":
			if not right.has(s.turn) and right:
				winners = [right.front()]
	for i in winners:
		s.players[i].points += 2
		s.party_prizes.append(i)


static func solution(state):
	var option = state.options[state.correct]
	return COUNTRIES[state.country] if option.begins_with("outline-") else option
