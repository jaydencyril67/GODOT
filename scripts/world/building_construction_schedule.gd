extends RefCounted
class_name BuildingConstructionSchedule
## Converts the complete paid building cost into the authoritative in-game
## construction duration. $15,000 purchases 30 in-game construction days.

const COST_PER_INTERVAL_USD := 15000.0
const DAYS_PER_INTERVAL := 30.0
const SECONDS_PER_GAME_DAY := 86400.0


static func get_duration_days(total_building_cost: int) -> float:
	if total_building_cost <= 0:
		return 0.0
	return maxf(
		1.0,
		float(total_building_cost) * DAYS_PER_INTERVAL / COST_PER_INTERVAL_USD
	)


static func get_progress(
	started_at_game_date_unix: float,
	duration_days: float,
	current_game_date_unix: float
) -> float:
	if duration_days <= 0.0:
		return 1.0
	var elapsed_days := maxf(
		(current_game_date_unix - started_at_game_date_unix) / SECONDS_PER_GAME_DAY,
		0.0
	)
	return clampf(elapsed_days / duration_days, 0.0, 1.0)
