class_name WorldMapFactionColorDistance
extends RefCounted

## Queue 62: the distance the coaches use to tell faction colours apart - OKLab, times 100, on the plain sRGB colours
## (Drive 310 / 311). Rule: every pair with a colour confirmed in queue 62 is at least MIN_PAIR apart; neighbouring
## factions of the start placement at least MIN_NEIGHBOUR. tools/faction_color_distance.py prints the same numbers.

const MIN_PAIR := 8.0
const MIN_NEIGHBOUR := 14.0


static func _linear(channel: float) -> float:
	return channel / 12.92 if channel <= 0.04045 else pow((channel + 0.055) / 1.055, 2.4)


static func _cube_root(value: float) -> float:
	return pow(value, 1.0 / 3.0) if value >= 0.0 else -pow(-value, 1.0 / 3.0)


static func oklab(color: Color) -> Vector3:
	var r := _linear(color.r)
	var g := _linear(color.g)
	var b := _linear(color.b)
	var l := _cube_root(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
	var m := _cube_root(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
	var s := _cube_root(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


static func distance(a: Color, b: Color) -> float:
	return 100.0 * oklab(a).distance_to(oklab(b))
