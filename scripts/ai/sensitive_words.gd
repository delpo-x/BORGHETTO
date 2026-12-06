extends RefCounted
## Keyword screen for malevolent or illicit intentions (D-098). A text that
## contains one of the listed word beginnings does not go to remote services:
## the local model interprets it. A false positive only costs speed, so the
## list is long on purpose. Pure logic: no nodes, no autoloads.

const DEFAULT_PATH := "res://data/definitions/ai/sensitive_words.json"

static var _words: PackedStringArray = PackedStringArray()


static func load_words(path: String = DEFAULT_PATH) -> PackedStringArray:
	if not _words.is_empty():
		return _words
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) == TYPE_DICTIONARY:
		for w in data.get("words", []):
			var s := str(w).to_lower()
			if not s.strip_edges().is_empty():
				_words.append(s)
	return _words


## The first matching entry, or "" when the text looks harmless.
static func match_text(text: String, words: PackedStringArray = PackedStringArray()) -> String:
	var list := words if not words.is_empty() else load_words()
	# padded and with punctuation as spaces, so "word " entries also match
	# at the end of a sentence
	var low := " " + RegEx.create_from_string("[^\\p{L}\\p{N}']+").sub(text.to_lower(), " ", true) + " "
	for w in list:
		if low.contains(" " + w):
			return w
	return ""


static func is_sensitive(text: String) -> bool:
	return not match_text(text).is_empty()
