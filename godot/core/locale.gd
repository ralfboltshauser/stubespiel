extends Node
## One language per room. German originals are lookup keys, never translated
## after inserting player names, answers or scores.

signal changed(lang: String)

const LANGUAGES := {"de": "Deutsch", "en": "English", "fr": "Français", "it": "Italiano", "es": "Español"}
const COLUMNS := ["en", "fr", "it", "es"]
const SETTINGS := "user://language.cfg"
const PACKS := "res://i18n/packs/"

var code := "de"
var _strings := {}
var _column := -1


func _ready() -> void:
	var settings := ConfigFile.new()
	var lang := "de"
	var args := OS.get_cmdline_user_args()
	if "--no-net" not in args and settings.load(SETTINGS) == OK:
		lang = settings.get_value("room", "language", "de")
	for arg in args:
		if arg.begins_with("--lang="):
			lang = arg.trim_prefix("--lang=")
	select(lang, false)


func select(lang: String, remember := true) -> void:
	if lang not in LANGUAGES or lang == code:
		return
	code = lang
	_column = COLUMNS.find(lang)
	_strings.clear()
	if _column >= 0:
		for file in ResourceLoader.list_directory("res://i18n"):
			if file.ends_with(".json"):
				var catalog: Dictionary = (load("res://i18n/" + file) as JSON).data
				for key in catalog:
					_strings[key] = catalog[key][_column]
	if remember and "--no-net" not in OS.get_cmdline_user_args():
		var settings := ConfigFile.new()
		settings.set_value("room", "language", code)
		settings.save(SETTINGS)
	changed.emit(code)


func t(original: String) -> String:
	return _strings.get(original, original)


## Keep the German source and its metadata intact. Only load the selected
## language's prompts when a round starts, not every deck on every language change.
func pack(path: String) -> Variant:
	var source: Variant = (load(path) as JSON).data
	if code == "de" or path.ends_with("/songs.json"):
		return source
	var game := path.get_base_dir().get_file()
	if game == "hoeher_tiefer":
		return _comparison_pack(source)
	var deck := path.get_file().get_basename() if game == "schwindler" else game
	var translated := PACKS + deck + "." + code + ".json"
	if not ResourceLoader.exists(translated):
		push_warning("Missing question pack: " + translated)
		return source
	var entries: Array = (load(translated) as JSON).data
	if entries.size() != source.size():
		push_warning("Incomplete question pack: " + translated)
		return source
	if game == "bluff":
		var facts: Array = source.duplicate(true)
		for i in facts.size():
			facts[i].merge(entries[i], true)
		return facts
	return entries


func _comparison_pack(source: Dictionary) -> Dictionary:
	var data := source.duplicate(true)
	# E.g. "Tiefer" means "lower" for mountain peaks and "deeper" for lakes.
	var catalog: Dictionary = (load(PACKS + "hoeher_tiefer.json") as JSON).data
	for group in data.groups:
		var terms: Dictionary = catalog.get(group.id, {})
		for field in ["title", "question", "up", "down", "unit"]:
			if group.has(field) and terms.has(group[field]):
				group[field] = terms[group[field]][_column]
		for item in group.items:
			for field in ["name", "show"]:
				if item.has(field) and terms.has(item[field]):
					item[field] = terms[item[field]][_column]
			# This deck uses single words with precomposed accented letters.
			if group.id == "buchstaben":
				item.value = item.name.length()
	return data
