extends RefCounted
## The first four IDs are stable for the original hand-built boards.
const FLAGS = preload("res://art/world_flags.png")
static var all = JSON.parse_string(FileAccess.get_file_as_string("res://data/destinations.json"))
static var culture = JSON.parse_string(FileAccess.get_file_as_string("res://data/culture.json"))
# Each row gives the weather followed by the animated stops along the route.
static var visits = JSON.parse_string(FileAccess.get_file_as_string("res://data/visits.json"))
static var neighbours = JSON.parse_string(
	FileAccess.get_file_as_string("res://data/neighbours.json")
)
static var names = all.map(func(d): return d.name)


static func route_key(a, b):
	return a + b if a < b else b + a


static func flag(index):
	var image = AtlasTexture.new()
	image.atlas = FLAGS
	image.region = Rect2(160 * (index % 16), 120 * (index / 16), 160, 120)
	image.filter_clip = true
	return image


static func matches(region, query):
	var ids = []
	query = query.strip_edges().to_lower()
	for i in all.size():
		var d = all[i]
		if region != "All" and region not in d.regions:
			continue
		if (
			query.is_empty()
			or query in d.name.to_lower()
			or query == d.code.to_lower()
			or query in d.alias.to_lower()
		):
			ids.append(i)
	ids.sort_custom(
		func(a, b):
			if all[a].code.to_lower() == query or all[b].code.to_lower() == query:
				return a != b and all[a].code.to_lower() == query
			var left = names[a].to_lower().begins_with(query)
			var right = names[b].to_lower().begins_with(query)
			return left if left != right else names[a] < names[b]
	)
	return ids
