class_name DevMode
extends RefCounted
## Developer mode is on in debug builds (running from the Godot editor) and,
## in a release build, after the author types the secret phrase in the main
## menu (7 quick clicks on the version label open a hidden field). Only a
## salted, many-times-hashed digest of the phrase is in the game, so reading
## the code or the build doesn't reveal it. It lasts until the game closes:
## nothing is stored, so no settings file can switch it on.

const SALT := "tiny-worlds/dev/7f3c"
const ROUNDS := 20000

## The digest to match (a test may swap it).
static var expected: String = DevPhrase.HASH
static var unlocked := false


static func enabled() -> bool:
	return OS.is_debug_build() or unlocked


## Salted SHA-256, re-hashed ROUNDS times (the same as set_dev_phrase.py).
static func digest(phrase: String) -> String:
	var h := (SALT + phrase.strip_edges()).sha256_text()
	for i in ROUNDS:
		h = h.sha256_text()
	return h


## Switches developer mode on if [param phrase] is the secret one.
static func try_unlock(phrase: String) -> bool:
	if expected.is_empty() or phrase.strip_edges().is_empty():
		return false
	if digest(phrase) == expected:
		unlocked = true
	return unlocked
