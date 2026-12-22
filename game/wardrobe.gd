extends RefCounted
## A fitting room. Unowned pieces can be previewed but never enter the saved traveller.
const Clothes = preload("res://game/clothes.gd")
const Places = preload("res://game/destinations.gd")
const Race = preload("res://game/race.gd")
const Pet = preload("res://game/pet.gd")
const LIMIT = 6
const RULES = [
	"Win the race", "Win with at least 60% right", "Get 3 right in a row at any point and win"
]
var g
var panel
var details
var grid
var search
var nickname
var avatar
var focus
var look
var wearable
var tab = -1
var page = 0
var owned = false


func _init(game):
	g = game


func field(x, y, w, h, hint):
	var line = LineEdit.new()
	panel.add_child(line)
	line.position = Vector2(x, y)
	line.size = Vector2(w, h)
	line.placeholder_text = hint
	line.clear_button_enabled = true
	line.add_theme_font_override("font", g.FONT)
	line.add_theme_font_size_override("font_size", 20)
	for key in ["font_color", "caret_color", "clear_button_color", "font_placeholder_color"]:
		line.add_theme_color_override(key, g.BLUE)
	for key in ["normal", "focus"]:
		var style = g.style(Color.WHITE, 18, 0, 2, g.BLUE if key == "focus" else g.SKY)
		style.content_margin_left = 14
		style.content_margin_right = 12
		line.add_theme_stylebox_override(key, style)
	return line


func open(code = "", reward = false):
	var profile = g.tour.profile
	avatar = profile.avatar
	wearable = profile.look.duplicate()
	look = wearable.duplicate()
	tab = -1
	page = 0
	owned = code.is_empty() or reward
	focus = code
	panel = g.dialog(1250, 744)
	g.txt(panel, "Wardrobe", 40, 18, 435, 60, 41, g.INK, 0)
	g.btn(panel, "Cancel", 1064, 22, 143, 48, g.dismiss, g.SKY, 21)
	nickname = field(88, 588, 343, 54, Race.NAMES[avatar])
	nickname.text = profile.nickname
	nickname.max_length = 12
	nickname.alignment = HORIZONTAL_ALIGNMENT_CENTER
	nickname.tooltip_text = "Traveller name shown in solo, shared PC and LAN games"
	search = field(515, 169, 468, 49, "Search by item or country")
	search.text_changed.connect(
		func(_query):
			page = 0
			draw_grid()
	)
	search.text_submitted.connect(
		func(_query):
			var choices = filtered()
			if choices:
				select(choices[0])
	)
	if code:
		for slot in 3:
			if g.tour.stars(code)[slot]:
				wearable[slot] = code
			if not reward or g.tour.stars(code)[slot]:
				look[slot] = code
	refresh()


func refresh():
	draw_grid()
	draw_model()


func filtered():
	var query = search.text.strip_edges().to_lower()
	var earned = []
	var locked = []
	for code in g.tour.codes:
		var idx = g.tour.codes.find(code)
		var item = Clothes.catalog[code]
		var text = (
			Places.names[idx]
			+ " "
			+ code
			+ " "
			+ (" ".join(item.names) if tab < 0 else Clothes.name_of(code, tab))
		)
		if query and query not in text.to_lower():
			continue
		var stars = g.tour.stars(code)
		if stars.has(true) if tab < 0 else stars[tab]:
			earned.append(code)
		elif not owned:
			locked.append(code)
	var codes = earned + locked
	if focus in codes:
		codes.erase(focus)
		codes.push_front(focus)
	return codes


func thumbnail(parent, code, slot, x, y, size):
	var view = g.world.portrait_view(224)
	parent.add_child(view)
	if slot < 0:
		var outfit = [code, code, code]
		if owned:
			for i in 3:
				if not g.tour.stars(code)[i]:
					outfit[i] = ""
		g.world.portrait_model(view, avatar, 0, outfit)
	else:
		var animal = (
			avatar
			if is_instance_valid(panel) and panel.is_visible_in_tree()
			else g.tour.profile.avatar
		)
		Clothes.new(g.world).display_piece(view, code, slot, animal == Pet.Kind.BIRD)
	g.portrait_image(parent, view.get_texture(), x, y, size)


func draw_grid():
	if is_instance_valid(grid):
		grid.hide()
		grid.queue_free()
	grid = g.frame(panel, Color.TRANSPARENT, 515, 96, 694, 641, 0)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 4:
		var selected = i - 1 == tab
		var b = g.btn(
			grid,
			["Outfits", "Shoes", "Tops", "Headwear"][i],
			i * 176,
			0,
			164,
			52,
			change_tab.bind(i - 1),
			g.INK if selected else g.SKY,
			22,
			g.PAPER if selected else g.INK
		)
		b.add_theme_stylebox_override("normal", g.style(g.INK if selected else g.SKY, 19))
	g.btn(grid, "Show locked" if owned else "Earned only", 485, 73, 207, 49, toggle, g.SKY, 21)
	var codes = filtered()
	var pages = maxi(1, ceili(float(codes.size()) / LIMIT))
	page = clampi(page, 0, pages - 1)
	for i in mini(LIMIT, codes.size() - page * LIMIT):
		var code = codes[page * LIMIT + i]
		var stars = g.tour.stars(code)
		var have = stars.has(true) if tab < 0 else stars[tab]
		var picked = look.count(code) == 3 if tab < 0 else look[tab] == code
		var b = g.btn(
			grid, "", (i % 3) * 235, 141 + (i / 3) * 178, 221, 165, select.bind(code), g.SKY
		)
		g.choice_style(b, picked)
		thumbnail(b, code, tab, 60, 3, 101)
		var place = Places.names[g.tour.codes.find(code)]
		var caption = place if tab < 0 else Clothes.name_of(code, tab)
		var sub = "%d / 3 pieces" % stars.count(true) if tab < 0 else place
		if not have:
			sub = "Locked" if tab < 0 else place + "  •  Locked"
		g.txt(b, caption, 6, 99, 209, 32, mini(21, int(350.0 / caption.length())), g.INK)
		g.txt(b, sub, 6, 129, 209, 26, mini(17, int(350.0 / sub.length())), g.BLUE)
		if not have:
			b.tooltip_text = "Win the race for shoes" if tab < 0 else RULES[tab]
	if not codes:
		var message = "No matching items" if search.text else "No pieces earned here yet"
		g.txt(grid, message, 0, 233, 690, 66, 28, g.BLUE)
		if owned:
			g.btn(grid, "Browse all items", 192, 317, 308, 60, toggle, g.SKY, 23)
	if pages > 1:
		g.btn(grid, "<", 0, 502, 59, 44, turn.bind(-1), g.SKY, 22).disabled = page == 0
		g.txt(grid, "%d / %d" % [page + 1, pages], 63, 502, 99, 44, 20, g.BLUE)
		g.btn(grid, ">", 166, 502, 59, 44, turn.bind(1), g.SKY, 22).disabled = page + 1 >= pages
	if (tab < 0 and look != Clothes.EMPTY) or (tab >= 0 and look[tab]):
		g.btn(
			grid,
			"Clear outfit" if tab < 0 else ["Remove shoes", "Remove top", "Remove hat"][tab],
			481,
			502,
			211,
			44,
			clear,
			g.SKY,
			19
		)
	var preview = look != wearable
	var tip = ""
	if preview:
		tip = (
			"Preview only. "
			+ (
				RULES[tab] + "."
				if tab >= 0 and look[tab] != wearable[tab]
				else "Unlock each piece by earning stars."
			)
		)
	elif look[2] and g.tour.profile.gear in [6, 7, Clothes.CROWN]:
		tip = "Saving replaces your equipped headgear."
	elif not g.tour.star_count():
		tip = "Win a World Tour race to earn your first pair of shoes."
	g.txt(grid, tip, 0, 560, 383, 64, 19, g.BLUE, 0, true)
	g.btn(
		grid,
		"End preview" if preview else "Save traveller",
		403,
		563,
		289,
		59,
		end_preview if preview else save,
		g.GOLD,
		25
	)


func draw_model():
	if is_instance_valid(details):
		details.hide()
		details.queue_free()
	details = g.frame(panel, Color.TRANSPARENT, 0, 0, 492, 578, 0)
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.frame(details, g.SKY, 39, 96, 440, 466, 55)
	var gear = g.tour.profile.gear
	if look[2] and gear in [6, 7, Clothes.CROWN]:
		gear = 0
	g.animated_pet(details, avatar, Pet.Mood.IDLE, false, Vector2(47, 29), 1.37, gear, look)
	g.btn(details, "<", 52, 284, 51, 51, change_pet.bind(-1), g.INK, 22, g.PAPER)
	g.btn(details, ">", 414, 284, 51, 51, change_pet.bind(1), g.INK, 22, g.PAPER)
	g.txt(details, Race.SPECIES[avatar], 56, 465, 405, 35, 23)
	g.txt(details, Race.BIO[avatar], 70, 501, 380, 62, 17, g.BLUE, 1, true)
	g.txt(details, "Traveller name", 43, 648, 435, 39, 19, g.BLUE)


func change_pet(by):
	avatar = Race.CAST[posmod(Race.CAST.find(avatar) + by, Race.CAST.size())]
	nickname.placeholder_text = Race.NAMES[avatar]
	refresh()


func change_tab(value):
	tab = value
	page = 0
	search.text = ""
	draw_grid()


func toggle():
	owned = not owned
	page = 0
	end_preview()


func turn(by):
	page += by
	draw_grid()


func end_preview():
	look = wearable.duplicate()
	refresh()


func clear():
	if tab < 0:
		wearable = Clothes.EMPTY.duplicate()
	else:
		wearable[tab] = ""
	end_preview()


func select(code):
	look = wearable.duplicate()
	for slot in 3:
		if tab >= 0 and tab != slot:
			continue
		if g.tour.stars(code)[slot]:
			wearable[slot] = code
			look[slot] = code
		elif not owned:
			look[slot] = code
	refresh()


func save():
	var profile = g.tour.profile
	if not g.tour.save_traveller(wearable, avatar, nickname.text):
		return
	g.net.traveller(profile)
	g.dismiss()
	if g.screen == "room":
		g.travel.room()
	elif g.screen == "collection":
		g.travel.collection(g.travel.collection_page)
	elif g.screen == "tour":
		g.travel.draw_ticket()
	elif g.screen == "home":
		g.home()
