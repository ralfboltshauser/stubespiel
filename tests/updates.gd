extends SceneTree

const Updates := preload("res://core/updates.gd")

func _initialize() -> void:
	var release := {"tag_name":"v1.10.0", "draft":false, "prerelease":false,
		"assets":[{"name":Updates.PACKAGES[OS.get_name()], "state":"uploaded"}]}
	var ok := Updates.available("1.9.9", release) == "1.10.0"
	for system in Updates.PACKAGES:
		var only := release.merged({"assets": [{"name": Updates.PACKAGES[system], "state": "uploaded"}]}, true)
		for client in Updates.PACKAGES:
			ok = ok and Updates.available("1.9.9", only, client) == ("1.10.0" if client == system else "")
		only.assets[0].state = "uploading"
		ok = ok and Updates.available("1.9.9", only, system) == ""
	ok = ok and Updates.available("1.9.9", release, "Android") == ""
	for current in ["1.10.0", "1.10.1", "2.0.0"]:
		ok = ok and Updates.available(current, release) == ""
	for tag in ["v1.10", "v2.0.0-rc", "v2.0.0/..", "2.0.0", "v999999999.0.0"]:
		ok = ok and not Updates.newer("1.0.0", tag)
	for patch in [{"prerelease":true}, {"draft":true}, {"assets":[]}, {"assets":null}, {"assets":[{}]}]:
		ok = ok and Updates.available("1.0.0", release.merged(patch, true)) == ""
	if ok:
		print("OK stable desktop update selection")
	else:
		push_error("Invalid release filtering")
	quit(0 if ok else 1)
