extends RefCounted
## Only suggest a stable version with the expected desktop package. Never run code
## from the response or follow URLs supplied by release authors or mirrors.
const API := "https://api.github.com/repos/ralfboltshauser/stubespiel/releases/latest"
const RELEASE := "https://github.com/ralfboltshauser/stubespiel/releases/tag/v"
const PACKAGES := {
	"macOS": "Stubespiel-macOS.dmg",
	"Windows": "Stubespiel-Windows-Setup.exe",
	"Linux": "Stubespiel-Linux-x86_64.tar.gz",
}


static func newer(current: String, tag: String) -> bool:
	var stable := RegEx.create_from_string("^v?[0-9]{1,8}\\.[0-9]{1,8}\\.[0-9]{1,8}$")
	if not tag.begins_with("v") or not stable.search(tag) or not stable.search(current):
		return false
	var old := current.trim_prefix("v").split(".")
	var next := tag.trim_prefix("v").split(".")
	for i in 3:
		if int(next[i]) != int(old[i]):
			return int(next[i]) > int(old[i])
	return false


static func available(current: String, response: Variant, platform := OS.get_name()) -> String:
	if not PACKAGES.has(platform) or not response is Dictionary or response.get("prerelease", true) or response.get("draft", true):
		return ""
	var tag := str(response.get("tag_name", ""))
	if not newer(current, tag) or not response.get("assets") is Array:
		return ""
	for asset in response.assets:
		if asset is Dictionary and asset.get("name") == PACKAGES[platform] and asset.get("state") == "uploaded":
			return tag.substr(1)
	return ""
