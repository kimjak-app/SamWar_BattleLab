class_name WorldMapUiText
extends RefCounted
## Shared Korean UI grammar. Hangul syllables have 28 final-consonant states.
static func particle(word: String, with_final: String, without_final: String) -> String:
	var clean := word.strip_edges()
	if clean.is_empty():
		return ""
	var cp := clean.unicode_at(clean.length()-1)
	if cp >= 0xAC00 and cp <= 0xD7A3:
		return with_final if (cp-0xAC00)%28 != 0 else without_final
	# Pronunciation of non-Hangul strings is not inferable; use a neutral paired form.
	return with_final+"("+without_final+")"

static func with_topic(word: String) -> String:
	return word+particle(word,"은","는")

static func turn_words(turns: int) -> String:
	match turns:
		1: return "한 턴"
		2: return "두 턴"
		3: return "세 턴"
		4: return "네 턴"
		_: return "%d턴"%turns


## A decimal integer's Korean reading: 이/사/오/구 have no final consonant;
## zero and place-value endings (십/백/천/만... ) do.
static func number_particle(value: int, with_final: String, without_final: String) -> String:
	return without_final if absi(value) % 10 in [2, 4, 5, 9] else with_final
