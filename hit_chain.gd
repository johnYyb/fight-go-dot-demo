extends RefCounted

const WINDOW := 1.5
const RANKS := {1: "D", 3: "C", 5: "B", 7: "A", 12: "S", 20: "SS", 30: "SSS"}
var count := 0
var damage := 0
var rank := ""
var remaining := 0.0

func reset() -> void:
	count = 0
	damage = 0
	rank = ""
	remaining = 0

func tick(dt: float) -> void:
	if count > 0:
		remaining -= dt
		if remaining <= 0.000001:
			reset()

func record(amount: int) -> int:
	count += 1
	damage += amount
	remaining = WINDOW
	if RANKS.has(count):
		rank = RANKS[count]
		if count >= 7:
			return 3
	return 0
