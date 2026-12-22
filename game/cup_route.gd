extends RefCounted
## Store country codes and inclusive boundaries in the checkpoint. GO belongs
## to the first country but doesn't consume one of its numbered spaces.
const Places = preload("res://game/destinations.gd")
const FIRST_MEDAL = 8
const ENAMEL = [
	"078477",
	"df3c58",
	"1383c5",
	"de6830",
	"51449c",
	"007d9a",
	"ae3741",
	"2da263",
	"5850ca",
	"964082",
	"197157",
	"d95434",
	"355493",
	"159dbc",
	"703baa",
	"2974bf",
	"c82958",
	"008d93",
	"379343"
]
const CROWN = 27 # Save IDs 8 through 26 belong to the regional medals.
const FLIGHT_SECONDS = 1.55
static var codes = Places.all.map(func(place): return place.code)


static func length_for(count):
	return maxi(70, count * 7)


static func build(route, length):
	var legs = []
	var first = 1
	for i in route.size():
		var last = first + length / route.size() - 1 + int(i < length % route.size())
		legs.append({"code": route[i], "first": first, "last": last})
		first = last + 1
	return legs


static func travelling(state):
	return state.has("tour") and state.tour.has("legs")


static func leg(state, pos):
	for i in state.tour.legs.size():
		if pos <= state.tour.legs[i].last:
			return i
	return state.tour.legs.size() - 1


static func country(state, pos):
	if not travelling(state):
		return state.country
	return codes.find(state.tour.legs[leg(state, pos)].code)


static func flight_time(state):
	if not travelling(state):
		return 0.0
	var borders = absi(leg(state, state.origin) - leg(state, state.players[state.turn].pos))
	return borders * FLIGHT_SECONDS


# Lay out a snake of north-up country maps. Scale land independently to leave
# room for fixed-size pieces, then fit the overview to all rows and columns.
static func layout(state):
	var legs = state.tour.legs
	var cols = ceili(sqrt(legs.size() * 1.4))
	var rows = ceili(float(legs.size()) / cols)
	var cell = Vector3(16, 0, 12)
	var maps = []
	for i in legs.size():
		var section = legs[i]
		var atlas = preload("res://game/atlas.gd").new(codes.find(section.code))
		var first = 0 if i == 0 else section.first
		var points = atlas.spaced_route(section.last - first, state.layout_seed + i)
		var gap = atlas.route_unit(points, .08) * atlas.ROAD_GAP
		var factor = clampf(2.15 / gap, .94, 2.5)
		for island in atlas.coasts[0]:
			for p in island:
				cell.x = maxf(cell.x, 2 * absf(p[0]) * factor)
				cell.z = maxf(cell.z, 2 * absf(p[1]) * factor)
		var row = i / cols
		var col = i % cols if row % 2 == 0 else cols - 1 - i % cols
		var center = Vector3(col - (cols - 1) * .5, 0, row - (rows - 1) * .5)
		maps.append({"center": center, "atlas": atlas, "factor": factor, "points": points})
	cell += Vector3(4, 0, 5)
	for i in maps.size():
		var direction = maps[mini(i + 1, maps.size() - 1)].center - maps[maxi(0, i - 1)].center
		if (maps[i].points.back() - maps[i].points.front()).dot(direction) < 0:
			maps[i].points.reverse()
	var width = maxf(cols * cell.x, rows * cell.z * 1.55)
	return {"maps": maps, "width": width, "cell": cell}
