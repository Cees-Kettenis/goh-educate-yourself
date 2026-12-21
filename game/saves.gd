extends RefCounted
## Slot one keeps the original profile, passport and deck files in place.
const Tour = preload("res://game/tour.gd")
const COUNT = 3
const SLOT_FILES = [
	"passport.cfg",
	"general-history.cfg",
	"world-tour.cfg.tmp",
	"world-tour.cfg.bak",
	"world-tour.cfg"
]
var root: String
var active = 1


func _init(base = "user://"):
	root = base
	var cfg = ConfigFile.new()
	if cfg.load(root.path_join("active-save.cfg")) == OK:
		var choice = cfg.get_value("saves", "active", 1)
		if choice is int and choice >= 1 and choice <= COUNT:
			active = choice


func directory(slot):
	assert(slot >= 1 and slot <= COUNT)
	return root if slot == 1 else root.path_join("save-%d" % slot)


func read(slot):
	return Tour.new(directory(slot).path_join("world-tour.cfg"))


func has_data(slot):
	return not slot_files(DirAccess.open(directory(slot))).is_empty()


func slot_files(folder):
	if not folder:
		return []
	# Save 1 shares its folder with settings and the other two saves.
	var files = []
	var entries = folder.get_files()
	for file in entries:
		if (
			file.match("deck-*.cfg")
			and file.trim_prefix("deck-").trim_suffix(".cfg") in Tour.Places.names
		):
			files.append(file)
	# Remove the main profile last so it stays available if clearing history fails.
	for file in SLOT_FILES:
		if file in entries:
			files.append(file)
	return files


func delete_slot(slot):
	if slot < 1 or slot > COUNT:
		return false
	var base = DirAccess.open(root)
	if not base or (slot != 1 and base.is_link("save-%d" % slot)):
		return false
	var folder = DirAccess.open(directory(slot))
	if not folder:
		return false
	for file in slot_files(folder):
		if folder.remove(file) != OK:
			return false
	return true


func select(slot):
	if slot < 1 or slot > COUNT:
		return false
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory(slot))) != OK:
		return false
	var cfg = ConfigFile.new()
	cfg.set_value("saves", "active", slot)
	if cfg.save(root.path_join("active-save.cfg")) != OK:
		return false
	active = slot
	return true
