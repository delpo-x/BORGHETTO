extends RefCounted
## Keyword screen for malevolent or illicit intentions (D-100). A text that
## matches does not go to remote services: the local model interprets it.
## A false positive only costs speed, so the lists are long on purpose.
## Three levels (sensitive_words.json): "words" (clear roots) and
## "contextual" (slang, idioms, indirect threats) match with one entry;
## "weak" entries are common in harmless talk and need two different ones.
## Before matching, deliberate spellings are undone: digits and symbols for
## letters (fr3g4re, truff@re), stretched letters (ammazzzare) and words
## split by spaces or dots (ammaz zare, ammaz.zare).
## Pure logic: no nodes, no autoloads.

const DEFAULT_PATH := "res://data/definitions/ai/sensitive_words.json"
## Joined-text matching only for entries this long: shorter roots would
## match across innocent word boundaries.
const JOINED_MIN := 6
const LEET := {"4": "a", "@": "a", "3": "e", "1": "i", "!": "i", "0": "o", "5": "s", "$": "s", "7": "t"}

static var _words: PackedStringArray = PackedStringArray()
static var _weak: PackedStringArray = PackedStringArray()


## Single-hit entries (words + contextual).
static func load_words(path: String = DEFAULT_PATH) -> PackedStringArray:
	if not _words.is_empty():
		return _words
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) == TYPE_DICTIONARY:
		for key in ["words", "contextual"]:
			for w in data.get(key, []):
				_add(_words, w)
		for w in data.get("weak", []):
			_add(_weak, w)
	return _words


static func load_weak(path: String = DEFAULT_PATH) -> PackedStringArray:
	load_words(path)
	return _weak


static func _add(list: PackedStringArray, w: Variant) -> void:
	var s := str(w).to_lower()
	if not s.strip_edges().is_empty():
		list.append(s)


## Lower case, symbols inside words read as letters, letters repeated three
## or more times reduced to two.
static func normalize(text: String) -> String:
	var out := ""
	var letter := RegEx.create_from_string("\\p{L}")
	for m in RegEx.create_from_string("[\\p{L}\\p{N}@$!]+|[^\\p{L}\\p{N}@$!]+").search_all(text.to_lower()):
		var tok: String = m.get_string()
		if letter.search(tok) != null:
			for k in LEET:
				tok = tok.replace(k, LEET[k])
		out += tok
	return RegEx.create_from_string("(\\p{L})\\1\\1+").sub(out, "$1$1", true)


## The first matching entry, or "" when the text looks harmless.
## With a custom list only that list is used, on single hits.
static func match_text(text: String, words: PackedStringArray = PackedStringArray()) -> String:
	var custom := not words.is_empty()
	var list := words if custom else load_words()
	var norm := normalize(text)
	# padded and with punctuation as spaces, so "word " entries also match
	# at the end of a sentence
	var low := " " + RegEx.create_from_string("[^\\p{L}\\p{N}']+").sub(norm, " ", true) + " "
	for w in list:
		if low.contains(" " + w):
			return w
	var joined := RegEx.create_from_string("[^\\p{L}]+").sub(norm, "", true)
	for w in list:
		if not " " in w and not "'" in w and w.length() >= JOINED_MIN and joined.contains(w):
			return w
	if custom:
		return ""
	var hits: PackedStringArray = PackedStringArray()
	for w in _weak:
		if low.contains(" " + w) and not w in hits:
			hits.append(w)
			if hits.size() >= 2:
				return " + ".join(hits)
	return ""


static func is_sensitive(text: String) -> bool:
	return not match_text(text).is_empty()
