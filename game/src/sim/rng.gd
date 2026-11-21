class_name SimRng
extends RefCounted
## Deterministic Mulberry32 PRNG using explicit 32-bit unsigned masking.

const MASK32: int = 0xFFFFFFFF

var state: int = 0


func _init(seed_value: int = 1) -> void:
	state = seed_value & MASK32


func clone() -> Variant:
	return get_script().new(state)


func next_u32() -> int:
	state = (state + 0x6D2B79F5) & MASK32
	var t: int = state
	t = _imul32(t ^ (t >> 15), t | 1)
	t = (t ^ ((t + _imul32(t ^ (t >> 7), t | 61)) & MASK32)) & MASK32
	return (t ^ (t >> 14)) & MASK32


func next_float() -> float:
	return float(next_u32()) / 4294967296.0


func next_int(limit: int) -> int:
	if limit <= 1:
		return 0
	return next_u32() % limit


static func _imul32(a: int, b: int) -> int:
	var a32: int = a & MASK32
	var b32: int = b & MASK32
	var ah: int = (a32 >> 16) & 0xFFFF
	var al: int = a32 & 0xFFFF
	var bh: int = (b32 >> 16) & 0xFFFF
	var bl: int = b32 & 0xFFFF
	var low: int = al * bl
	var mid: int = ((ah * bl + al * bh) & 0xFFFF) << 16
	return (low + mid) & MASK32
