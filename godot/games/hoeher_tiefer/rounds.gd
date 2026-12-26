extends RefCounted
## Picks groups and builds the chain of items for a round. No item comes back
## until everything was used, and then the oldest first; remembered in user:// so a restart is fine too.

const ITEMS := "res://games/hoeher_tiefer/items.json"
const STORE := "user://hoeher_tiefer_used%s.cfg"


## n rounds: [{group fields…, "chain": [item, …]}], each from another group.
static func plan(n: int, chain_len: int) -> Array:
	var groups: Array = Locale.pack(ITEMS).groups
	var cfg := ConfigFile.new()
	# Item names are localised. Keep the original history for German.
	var store := STORE % ("" if Locale.code == "de" else "_" + Locale.code)
	var testing := "--no-net" in OS.get_cmdline_user_args()
	if not testing:
		cfg.load(store)
	var out := _pick(groups, cfg, n, chain_len)
	while out.size() < n:  # everything was used: the older half of each topic comes back
		for g in groups:
			var had: Array = cfg.get_value("used", g.id, [])
			cfg.set_value("used", g.id, had.slice(ceili(had.size() / 2.0)))
		out = _pick(groups, cfg, n, chain_len)
	for r in out:
		var used: Array = cfg.get_value("used", r.id, [])
		for item in r.chain:
			used.append(item.name)
		cfg.set_value("used", r.id, used)
	if not testing:
		cfg.save(store)
	return out


## Groups with the fewest used items first, so topics return as late as possible.
static func _pick(groups: Array, cfg: ConfigFile, n: int, chain_len: int) -> Array:
	var order := groups.duplicate()
	order.shuffle()
	order.sort_custom(func(a, b): return cfg.get_value("used", a.id, []).size() < cfg.get_value("used", b.id, []).size())
	var out := []
	for g in order:
		var used: Array = cfg.get_value("used", g.id, [])
		var chain := build(g, g.items.filter(func(i): return i.name not in used), chain_len)
		if chain.size() == chain_len:
			var r: Dictionary = g.duplicate()
			r["chain"] = chain
			out.append(r)
			if out.size() == n:
				break
	out.shuffle()
	return out


## Random chain in which neighbours always differ clearly. Later pairs are closer.
static func build(g: Dictionary, pool: Array, chain_len: int) -> Array:
	for attempt in 60:
		var left := pool.duplicate()
		left.shuffle()
		if left.size() < chain_len:
			return []
		var chain := [left.pop_back()]
		while chain.size() < chain_len:
			var last: float = chain[-1].value
			var ok := left.filter(func(i): return clear_gap(g, last, i.value))
			if ok.is_empty():
				break
			ok.sort_custom(func(a, b): return distance(g, last, a.value) > distance(g, last, b.value))
			# from anything (first pair) to the closest third (last pair)
			var from := int(ok.size() * 0.66 * (chain.size() - 1) / maxf(1.0, chain_len - 2))
			var next: Dictionary = ok[randi_range(from, ok.size() - 1)]
			chain.append(next)
			left.erase(next)
		if chain.size() == chain_len:
			return chain
	return []


static func distance(g: Dictionary, a: float, b: float) -> float:
	return absf(a - b) if g.kind == "year" else maxf(a, b) / minf(a, b)


static func clear_gap(g: Dictionary, a: float, b: float) -> bool:
	return distance(g, a, b) >= g.gap


## "4'634 m ü. M.", "1952", "57.1 km"
static func number(g: Dictionary, item: Dictionary) -> String:
	if item.has("show"):
		return item.show
	var v: float = item.value
	if g.kind == "year":
		return str(int(v))
	if absf(v - roundf(v)) > 0.001:
		var value := str(snappedf(v, 0.1))
		return value.replace(".", ",") if Locale.code in ["fr", "it", "es"] else value
	var s := str(int(v))
	var out := ""
	var separator: String = {"de": "'", "en": ",", "it": "."}.get(Locale.code, "\u00a0")
	while s.length() > 3:
		out = separator + s.right(3) + out
		s = s.left(-3)
	return s + out
