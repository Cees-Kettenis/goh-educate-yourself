extends Node3D
## Keep the root on its board space. Pose the body and its joints in local space.
enum Mood { SAD = -1, IDLE, HAPPY, THINKING }
enum Kind { CORGI, BEAR, CAT, TIGER, HORSE, TAPIR, APE, BIRD, DEER, KOALA }
var body: Node3D
var head: Node3D
var arms: Array[Node3D] = []
var hands: Array[Node3D] = []
var feet: Array[Node3D] = []
var ears: Array[Node3D] = []
var eyes: Array[Node3D] = []
var smiles: Array[Node3D] = []
var brows: Array[Node3D] = []
var tears: Array[Node3D] = []
var chin_paw: Node3D
var chin_point := Vector3(0.17, -0.39, 0.66)
var mouth: Node3D
var frown: Node3D
var cap: Node3D
var phase := 0.0
var mood := Mood.IDLE
var elapsed := 0.0
var kind: Kind
var collar: Node3D
var scarf: Node3D
var core: Node3D
var torso: Node3D
var hem: Node3D
var mane: Node3D
var tail: Node3D
var tail_links: Array[Node3D] = []
var legs: Array[Node3D] = []
var travel := 0.0
var bearing := 0.0
var distance_steps := 0.0
var greeting := false
var neighbour := 0.0
var champion := false
var graduation: Node3D
var headwear: Node3D
var spin = false
var ready_to_roll := false
var surprise := 0.0
var waiting := false


static func card_mood(state) -> Mood:
	if state.phase == "question":
		return Mood.THINKING
	return Mood.HAPPY if state.chosen == state.correct else Mood.SAD


func pose(reaction: Mood, wearing: bool):
	if mood != reaction:
		mood = reaction
		elapsed = 0.0
	cap.visible = wearing
	if headwear:
		headwear.visible = not wearing
	if graduation:
		graduation.visible = not wearing
	chin_paw.visible = mood == Mood.THINKING
	if mouth:
		mouth.visible = mood in [Mood.IDLE, Mood.HAPPY]
		frown.visible = mood == Mood.SAD
	for i in 2:
		brows[i].visible = mood in [Mood.SAD, Mood.THINKING]
		tears[i].visible = mood == Mood.SAD
		smiles[i].visible = mood == Mood.HAPPY
		eyes[i].visible = mood != Mood.HAPPY
		if mood != Mood.THINKING:
			var side = 2 * i - 1
			eyes[i].position.x = side * 0.294
			eyes[i].position.y = 0.02
			brows[i].position.y = 0.145
			brows[i].rotation.z = -side * 0.5


func think():
	# Alternate a glance at the card with a longer upward gaze.
	var glance = smoothstep(-0.4, 0.3, cos(elapsed * 1.85))
	var tap = pow(maxf(0, sin(elapsed * 6.2)), 4)
	head.rotation = Vector3(
		-0.07 - 0.17 * glance + 0.017 * tap, -0.24 + 0.35 * glance, -0.18 + 0.055 * sin(phase * 2.4)
	)
	body.rotation.y *= 0.35
	for i in 2:
		var side = 2 * i - 1
		eyes[i].position.x = 0.294 * side + lerpf(-0.04, 0.036, glance)
		eyes[i].position.y = 0.02 + 0.041 * glance
		brows[i].position.y = 0.176 + (0.065 * glance if i == 1 else 0.0)
		brows[i].rotation.z = -side * 0.15 + 0.10 * glance
	# The paw follows the rotating muzzle, even on the horse and hornbill.
	var elbow = Vector3(0.39, -0.069, 0.40)
	var chin = head.transform * chin_point
	chin.y -= 0.035 * tap
	chin_paw.position = elbow
	chin_paw.quaternion = Quaternion(Vector3.UP, elbow.direction_to(chin))
	chin_paw.scale.y = elbow.distance_to(chin)
	arms[1].rotation = Vector3(-1.08, 0, 0.10)
	arms[0].rotation = Vector3(-0.98, 0, 0.63)
	arms[0].scale.y = 1.28


func _process(delta):
	surprise = maxf(0., surprise - delta)
	elapsed += delta
	phase += delta
	var sway = sin(phase * 2.6)
	var breath = sin(phase * 3.9)
	var blink = clampf(absf(fmod(phase, 3.58) - 1.19) * 12, 0.06, 1.0)
	var wave = maxf(0.0, sin(phase * 1.17)) ** 6 if greeting else 0.0
	var curious = maxf(0.0, sin(phase * 1.24 + 1.2)) ** 8
	var rock = maxf(0.0, sin(phase * 4.7)) ** 3 if ready_to_roll else 0.0
	var happy = mood == Mood.HAPPY
	var sad = mood == Mood.SAD
	# Two quick leaps with a crouch before takeoff and a soft landing.
	var jump = 0.0
	var crouch = 0.0
	if happy:
		var beat = fmod(elapsed, 2.45)
		if beat < 1.12:
			var u = fmod(beat, 0.56) / 0.56
			jump = maxf(0.0, 1.0 - pow((u - 0.56) / 0.39, 2))
			crouch = maxf(0.0, cos(u * TAU)) * 0.095
	var droop = smoothstep(0.0, 0.36, elapsed) if sad else 0.0
	body.rotation.x = 0
	head.position = Vector3(0, 0.65, 0.04)
	core.position = Vector3.ZERO
	core.rotation.x = 0
	core.scale = Vector3.ONE
	if hem:
		hem.scale.y = .22
	collar.position = Vector3.UP * 0.184
	collar.rotation.x = 0
	body.position.y = 0.5 + 0.029 * breath + jump * 0.31 + 0.071 * rock - crouch - droop * 0.05
	body.scale.y = 1.0 + 0.028 * breath + 0.07 * jump - crouch - 0.08 * droop
	body.rotation.z = 0.063 * sway + jump * 0.16 * sin(elapsed * 5.6)
	body.rotation.y = 0.10 * sin(phase * 1.46) + 0.28 * jump * sway
	if spin and happy:
		body.rotation.y += TAU * smoothstep(.04, .98, fmod(elapsed, 2.45))
	head.rotation.x = -0.12 + 0.058 * sin(phase * 3.2) + droop * 0.32 - 0.12 * jump
	head.rotation.y = (
		0.19 * sin(phase * 1.46) + droop * 0.17 * sin(elapsed * 9) * exp(-elapsed * 0.8)
	)
	head.rotation.z = 0.085 * sin(phase * 2.1) - 0.22 * wave + 0.23 * curious + 0.09 * droop
	for i in 2:
		var d = 2 * i - 1
		var hello = wave * (1.12 + 0.42 * sin(phase * 19)) if i == 1 else 0.0
		var lift = 0.80 + 0.35 * jump + 0.15 * breath if happy else 0.0
		var wave_amount = minf(1.0, hello + lift)
		arms[i].position = Vector3(0.354 * d, 0.115, 0.07 + 0.11 * wave_amount)
		hands[i].scale.y = 1.0
		arms[i].scale.y = 1.0 + 0.29 * wave_amount
		arms[i].rotation.z = (d * (0.49 + 0.13 * sway + hello + lift - 0.29 * droop + 0.39 * rock))
		arms[i].rotation = Vector3(0.13 * breath, 0, arms[i].rotation.z)
		feet[i].position = Vector3(d * 0.25, -0.36 + jump * 0.08, 0.10 + jump * 0.10)
		feet[i].rotation.x = -0.35 * jump
		eyes[i].scale.y = blink * (0.9 if sad else 1.0)
		if ears:
			ears[i].rotation.x = 0
			ears[i].rotation.z = -d * (0.32 + 0.14 * breath + 0.72 * droop + 0.27 * travel)
		if sad:
			var fall = fmod(elapsed * 1.2 + i * 0.44, 1.0)
			tears[i].position.y = -0.06 - 0.45 * fall * fall
			tears[i].scale = Vector3.ONE * sin(PI * fall)
	if mood == Mood.THINKING:
		think()
	elif mood == Mood.IDLE and travel == 0:
		idle_gesture()
	if travel > 0:
		run_pose()
	elif mood != Mood.THINKING:
		personality(jump, droop)
		flourish(jump, droop)
	if greeting and neighbour != 0.:
		var glance = smoothstep(.56, .96, sin(phase * .83))
		head.rotation.y += neighbour * .62 * glance
		head.rotation.z += neighbour * .11 * glance
	if champion:
		for i in 2:
			var a = smoothstep(.32, 1., elapsed)
			arms[i].rotation = Vector3(-1.6 - a * .82, 0, (2 * i - 1) * .14)
			arms[i].scale.y = 1.64 + a * .52
	accessories(droop)
	if cap.visible:
		cap.rotation.z = 0.035 * breath + 0.12 * travel * sin(distance_steps * TAU)


func idle_gesture():
	# A short gesture between breaths, staggered across the lineup.
	var beat = pow(maxf(0, sin(phase * 1.59)), 5)
	var wiggle = sin(phase * 14.0) * beat
	match kind:
		Kind.CORGI:
			body.rotation.y += 0.23 * wiggle
			ears[0].rotation.z += 0.32 * wiggle
		Kind.BEAR:
			arms[0].rotation.z -= beat * 1.42 + wiggle * 0.32
			arms[0].rotation.x -= beat * 0.67
			head.rotation.z += beat * 0.21
		Kind.CAT:
			arms[0].rotation.x -= beat * 1.64
			head.rotation.x += 0.24 * beat + 0.072 * wiggle
			ears[1].rotation.z -= 0.39 * wiggle
		Kind.TIGER:
			body.position.y -= 0.118 * beat
			head.position.z += 0.144 * beat
			head.rotation.y += 0.23 * wiggle
		Kind.HORSE:
			head.rotation.x += 0.171 * wiggle
			feet[1].position.y += beat * 0.114
			feet[1].position.z += beat * 0.104
			arms[1].rotation.x -= beat * 1.12 + 0.26 * wiggle
		Kind.TAPIR:
			head.rotation.x -= 0.31 * beat + 0.067 * wiggle
			head.rotation.y += 0.34 * beat
		Kind.APE:
			for j in 2:
				arms[j].rotation.x -= beat * 1.07
				arms[j].rotation.z += (1 - 2 * j) * beat * 1.16 + wiggle * 0.35
		Kind.BIRD:
			for j in 2:
				arms[j].rotation.z += (2 * j - 1) * (0.63 * beat + 0.34 * wiggle)
			head.rotation.y += 0.55 * beat
		Kind.DEER:
			ears[1].rotation.z += 0.54 * wiggle
			head.rotation.z -= 0.36 * beat
		Kind.KOALA:
			# Tuck both paws together and flick one fluffy ear.
			head.rotation.z -= 0.27 * beat
			ears[0].rotation.z += 0.43 * wiggle
			for j in 2:
				arms[j].rotation.z += (1 - 2 * j) * 1.12 * beat
				arms[j].rotation.x -= 1.31 * beat


func accessories(droop):
	var beat = distance_steps * TAU
	scarf.position = Vector3(-0.37, 0, -0.14).lerp(Vector3(-0.36, -0.025, -0.381), travel)
	scarf.rotation.x = -0.53 + 0.11 * sin(phase * 5.6) + travel * (-0.12 + 0.21 * sin(beat))
	scarf.scale.z = 1 + travel * 0.42
	if mane:
		mane.rotation.z = 0.12 * sin(phase * 3.2) + travel * 0.28 * cos(beat)
	if not tail:
		return
	tail.position.z = -0.28 - 0.30 * travel
	tail.rotation.x = 0.28 + 0.17 * sin(phase * 4.0) - droop * 0.79
	tail.rotation.y = 0.29 * sin(phase * 3.5)
	match kind:
		Kind.CORGI:
			tail.rotation.y = sin(phase * 12.3) * 1.02
		Kind.CAT, Kind.TIGER:
			tail.rotation.y = lerpf(-1.06 + 0.31 * sin(phase * 3.7), 0.21 * sin(beat), travel)
			for j in tail_links.size():
				tail_links[j].rotation.x = (
					0.19 * (1.0 - travel) + 0.101 * sin(phase * 4.4 - j * 0.6)
				)
				tail_links[j].rotation.y = 0.091 * sin(phase * 4.2 - j * 0.72)
		Kind.HORSE:
			tail.rotation.x = -0.41 + travel * (0.55 + 0.25 * sin(beat))
			tail.rotation.y = 0.62 * sin(phase * 4.12)


# Each row gives the cycle rate, left/right offset, hind lag, reach, lift and body height.
# Paired beats give a gallop, alternating beats give a run.
const GAITS = [
	[1.12, 0.16, 0.46, 0.41, 0.24, 0.55],
	[0.79, 0.5, 0.5, 0.53, 0.31, 0.68],
	[0.95, 0.24, 0.46, 0.48, 0.29, 0.56],
	[0.73, 0.12, 0.49, 0.62, 0.35, 0.58],
	[0.80, 0.134, 0.47, 0.62, 0.39, 0.81],
	[0.96, 0.50, 0.50, 0.39, 0.23, 0.58],
	[0.77, 0.36, 0.54, 0.52, 0.30, 0.65],
	[0.84, 0, 0, 0, 0, 0.64],
	[0.82, 0.07, 0.23, 0.47, 0.39, 0.76],
	[0.91, 0.11, 0.48, 0.37, 0.27, 0.53],
]


func stop_running():
	travel = 0
	rotation.x = -0.32
	for part in legs:
		part.visible = false


func run_pose():
	var gait = GAITS[kind]
	var cycle = distance_steps * gait[0]
	var angle = TAU * cycle
	var paired = gait[1] < 0.3
	var bob = -cos(angle if paired else angle * 2.0)
	var rise = (1 + bob) * 0.5
	var pitch = 0.154 * sin(angle) if paired else 0.034 * sin(angle * 2)
	var height = gait[5] + rise * (0.26 if paired else 0.105)
	var reach = 0.74
	if kind == Kind.DEER:
		height += 0.23 * rise
	if kind == Kind.KOALA:
		reach = 0.52
	if kind == Kind.APE:
		reach = 0.48
	if kind == Kind.BIRD:
		height = 1.21 + 0.152 * sin(angle)
		reach = 0.38
	rotation.x = lerpf(-0.32, -0.035, travel)
	body.position.y = lerpf(body.position.y, height, travel)
	body.rotation = body.rotation.lerp(Vector3(pitch, bearing, 0.075 * sin(angle)), travel)
	if hem:
		# Turn the neckline toward the head and keep the hem at the hips.
		core.rotation.x = travel * 1.35
		core.position.z = .105 * travel
		core.scale = Vector3.ONE.lerp(Vector3(.93, 1 + .72 * reach, .88), travel)
		hem.scale.y = .22 + .31 * travel
	else:
		core.scale.z = 1.0 + reach * travel
	head.position = head.position.lerp(Vector3(0, 0.45 + 0.069 * bob, reach), travel)
	head.rotation = head.rotation.lerp(
		Vector3(-0.43 - pitch * 0.76, -0.26 * sin(bearing), 0.048 * sin(angle)), travel
	)
	collar.position = collar.position.lerp(Vector3(0, 0.165, reach * 0.61), travel)
	collar.rotation.x = travel * 0.91
	for i in 2:
		var side = 2 * i - 1
		if ears:
			ears[i].rotation.x = travel * (0.24 * cos(angle - 0.65) - 0.23)
		if kind == Kind.BIRD:
			arms[i].rotation.z = lerpf(
				arms[i].rotation.z, side * (1.55 + 0.83 * sin(angle)), travel
			)
			arms[i].scale.y = lerpf(arms[i].scale.y, 1.74, travel)
			feet[i].position.z -= travel * 0.55
			feet[i].rotation.x -= travel * 1.23
			continue
		var step = cycle + i * gait[1]
		stride_leg(i, true, fposmod(step, 1.0), gait)
		stride_leg(i, false, fposmod(step + gait[2], 1.0), gait)


func stride_leg(i, front, t, gait):
	# The planted paw sweeps backwards. Bend the knee as it comes forward.
	var contact = 0.33 if gait[1] < 0.3 else 0.41
	var swing = clampf((t - contact) / (1.0 - contact), 0, 1)
	var lift = sin(PI * swing)
	var z = 1.0 - 2.0 * t / contact if t < contact else -cos(PI * swing)
	var x = (2 * i - 1) * (0.31 if front else 0.27)
	var base = Vector3(x, 0, 0.35 if front else -0.35)
	var end = base + Vector3(0, -gait[5] + 0.134 + lift * gait[4], z * gait[3])
	# Extend the supporting leg through the shoulder roll so the paw stays planted.
	var ground = 0.137 - body.position.y + end.z * sin(body.rotation.x) - x * sin(body.rotation.z)
	end.y = lerpf(ground, end.y, smoothstep(0.0, 0.46, lift))
	var knee = base.lerp(end, 0.5)
	knee.z += (-1 if front else 1) * (0.087 + 0.22 * lift)
	var idx = i * 3
	if front:
		var arm = arms[i]
		var shoulder = arm.position.lerp(base, travel)
		arm.position = arm.position.lerp(knee, travel)
		var bend = Quaternion(Vector3.DOWN, knee.direction_to(end))
		arm.quaternion = arm.quaternion.slerp(bend, travel)
		arm.scale.y = lerpf(arm.scale.y, knee.distance_to(end) / 0.32, travel)
		hands[i].scale.y = 1.0 / arm.scale.y
		segment(legs[idx], shoulder, arm.position)
	else:
		var foot = feet[i]
		var hip = Vector3(x, -0.12, 0.02).lerp(base, travel)
		knee = hip.lerp(knee, travel)
		foot.position = foot.position.lerp(end, travel)
		foot.rotation.x = travel * (0.73 * lift - 0.27 * z)
		segment(legs[idx + 1], hip, knee)
		segment(legs[idx + 2], knee, foot.position)


func segment(node, a, b):
	node.visible = true
	node.position = (a + b) * 0.5
	if not a.is_equal_approx(b):
		node.quaternion = Quaternion(Vector3.UP, a.direction_to(b))
	node.scale.y = a.distance_to(b) + 0.18


func personality(jump, droop):
	var beat = pow(maxf(0., sin(phase * 1.8)), 4)
	match kind:
		Kind.CORGI:
			# A big victory dance, followed by a sheepish double take on a miss.
			body.rotation.z += jump * sin(elapsed * 16.) * .33
			head.rotation.y += droop * .58 * sin(elapsed * 7.)
			arms[1].rotation.z += beat * .7
		Kind.BEAR:
			head.rotation.x += .16 * beat
			head.rotation.y += .32 * snappedf(sin(phase * 1.4), .5) * beat
			head.rotation.z *= .4
		Kind.CAT:
			var sit = .5 + .5 * cos(phase * 1.35) if mood == Mood.IDLE else 0.
			for foot in feet:
				foot.position.z += .32 * sit
				foot.position.y += .12 * sit
			body.position.y -= .12 * sit
			head.rotation.y += .53 * beat * sin(phase * 8.)
		Kind.TIGER:
			arms[1].rotation.z += .83 * beat
			arms[1].rotation.x -= .98 * beat
			body.rotation.z -= .18 * beat
		Kind.HORSE:
			head.rotation.x += .22 * beat
			body.rotation.y *= .35
			body.position.y -= jump * .17
		Kind.KOALA:
			head.rotation.z += .29 * beat
			head.rotation.y += .52 * sin(phase * .94)
			arms[0].rotation.z -= .5 * beat


func react_to_pass():
	surprise = .86


func flourish(jump, droop):
	# Each gesture returns to the normal pose between beats.
	var beat = sin(elapsed * TAU / 1.225)
	var cheer = jump if mood == Mood.HAPPY else 0.
	var sigh = droop * exp(-elapsed * .64)
	match kind:
		Kind.CORGI:
			arms[0].rotation.z -= cheer * .88
			ears[1].rotation.z += sigh * .57
		Kind.BEAR:
			for i in 2:
				arms[i].rotation.x -= cheer * 1.5
				arms[i].rotation.z *= 1. - cheer * .91
			head.rotation.x += sigh * .45
		Kind.CAT:
			head.rotation.z += cheer * .38 * beat
			arms[1].rotation.x -= .91 * sigh
			feet[0].position.z += .21 * cheer
		Kind.TIGER:
			body.rotation.y += cheer * .85 * beat
			arms[0].rotation.x -= cheer * 1.15
			head.rotation.y -= sigh * .48
		Kind.HORSE:
			feet[int(beat > 0)].position.z += .37 * cheer
			head.rotation.x -= cheer * .27
			body.rotation.x += sigh * .18
		Kind.KOALA:
			body.rotation.z += cheer * .35 * beat
			arms[0].rotation.z -= cheer * .73
			head.rotation.z -= sigh * .53
	if surprise > 0. and mood == Mood.IDLE:
		var startle = sin(PI * surprise / .86)
		head.rotation.y += .67 * startle
		body.position.y += .14 * startle
		arms[1].rotation.z += .98 * startle
	elif waiting and mood == Mood.IDLE and not ready_to_roll:
		var nod = smoothstep(.7, 1., cos(phase * .54))
		head.rotation.x += nod * .52
		eyes[0].scale.y *= 1. - nod * .95
		eyes[1].scale.y *= 1. - nod * .95
