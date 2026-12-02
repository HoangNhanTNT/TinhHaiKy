extends RefCounted

const CONFIG = preload("res://data/characters/expedition-balance.json")
var elapsed := 0.0
var health := [0.0, 0.0]
var lost := [0.0, 0.0]

func reset() -> void:
	elapsed = 0.0
	health.fill(0.0)
	lost.fill(0.0)

func opening_seconds() -> float:
	return float(CONFIG.data.minimum_battle_seconds) * float(CONFIG.data.opening_max_speed)

func step_speed(requested: float) -> float:
	return minf(requested, CONFIG.data.opening_max_speed) if elapsed < opening_seconds() else requested

# Let individual units fall early. Limit opening burst across a whole side,
# including simultaneous hits and damage over time, until the opening ends.
func health_damage(side: int, hp: float, incoming: float) -> float:
	var amount := minf(hp, incoming)
	var duration := opening_seconds()
	if health[side] > 0.0 and elapsed < duration:
		var opening: float = CONFIG.data.opening_burst_fraction
		var fraction := lerpf(opening, 1.0, elapsed / duration)
		amount = minf(amount, maxf(0.0, health[side] * fraction - lost[side]))
	lost[side] += amount
	return amount
