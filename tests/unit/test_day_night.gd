extends TestCase


func test_phase_boundaries() -> void:
	assert_eq(DayNightCycle.phase_at(0.0), DayNightCycle.Phase.MORNING)
	assert_eq(DayNightCycle.phase_at(149.9), DayNightCycle.Phase.MORNING)
	assert_eq(DayNightCycle.phase_at(150.0), DayNightCycle.Phase.DAY)
	assert_eq(DayNightCycle.phase_at(510.0), DayNightCycle.Phase.EVENING)
	assert_eq(DayNightCycle.phase_at(660.0), DayNightCycle.Phase.NIGHT)
	assert_eq(DayNightCycle.phase_at(959.9), DayNightCycle.Phase.NIGHT)
	assert_eq(DayNightCycle.phase_at(960.0), DayNightCycle.Phase.MORNING, "wraps")


func test_day_is_11_minutes_and_night_is_5() -> void:
	var night_start: float = DayNightCycle.PHASE_STARTS[DayNightCycle.Phase.NIGHT]
	assert_almost_eq(night_start, 660.0)
	assert_almost_eq(DayNightCycle.CYCLE_SECONDS - night_start, 300.0)
	assert_almost_eq(DayNightCycle.CYCLE_SECONDS, 16.0 * 60.0)


func test_clock_mapping() -> void:
	assert_eq(DayNightCycle.clock_minutes(0.0), 6 * 60)
	assert_eq(DayNightCycle.clock_minutes(150.0), 9 * 60)
	assert_eq(DayNightCycle.clock_minutes(510.0), 18 * 60)
	assert_eq(DayNightCycle.clock_minutes(660.0), 21 * 60)
	assert_eq(DayNightCycle.clock_minutes(810.0), 1 * 60 + 30, "night passes midnight")
	assert_true(DayNightCycle.clock_minutes(959.0) < 6 * 60)


func test_advance_wraps_days_and_phases() -> void:
	var cycle := DayNightCycle.new()
	cycle.time_seconds = 900.0
	cycle.advance(120.0)
	assert_eq(cycle.day, 2)
	assert_almost_eq(cycle.time_seconds, 60.0)
	assert_eq(cycle.phase(), DayNightCycle.Phase.MORNING)
	cycle.advance(DayNightCycle.CYCLE_SECONDS * 2.0)
	assert_eq(cycle.day, 4)
	assert_eq(cycle.clock_text(), "%02d:%02d" % [6 + 1, 12])
	cycle.free()


func test_colors_are_continuous_at_wrap() -> void:
	var a := DayNightCycle.sample_color(DayNightCycle.TINT_KEYS, 0.0)
	var b := DayNightCycle.sample_color(DayNightCycle.TINT_KEYS, 959.999)
	assert_true(a.is_equal_approx(b) or (a - b).get_luminance() < 0.01)
	var noon := DayNightCycle.sample_color(DayNightCycle.TINT_KEYS, 300.0)
	assert_true(noon.is_equal_approx(Color.WHITE), "no tint at noon")
	var night := DayNightCycle.sample_color(DayNightCycle.TINT_KEYS, 800.0)
	assert_true(night.get_luminance() < 0.7, "night is darker")
