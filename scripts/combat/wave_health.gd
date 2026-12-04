extends RefCounted

const HEALTH_CAP := 99999.0
const FAMILY_HEALTH := [1.55, 0.9, 1.0]
const NORMAL_MULTIPLIER := 8.0
const BOSS_MULTIPLIER := 30.0
const LATE_BOSS_HEALTH := {30: 82000.0, 40: 99999.0}
const BOSS_DIFFICULTY_FACTOR := 0.5


static func normal(round_number: int, family: int) -> float:
	var rounds_since_first := maxi(0, round_number - 1)
	var base_hp := 14.0 + round_number * 2.50 + 0.055 * round_number * round_number
	base_hp += 0.18 * rounds_since_first * rounds_since_first
	var hp := minf(base_hp * NORMAL_MULTIPLIER * FAMILY_HEALTH[family], HEALTH_CAP)
	if round_number >= 1 and round_number <= 15:
		hp *= 0.25 if round_number <= 5 else 0.5
	return hp


static func round_boss(round_number: int, family: int) -> float:
	var base_hp: float = 630.0 * pow(round_number / 10.0, 1.86) * FAMILY_HEALTH[family]
	if round_number == 10:
		base_hp *= 0.70
	var hp: float = LATE_BOSS_HEALTH.get(round_number, base_hp * BOSS_MULTIPLIER)
	return minf(hp, HEALTH_CAP) * BOSS_DIFFICULTY_FACTOR


static func bounty_boss(base_hp: float) -> float:
	return minf(base_hp * BOSS_MULTIPLIER, HEALTH_CAP) * BOSS_DIFFICULTY_FACTOR
