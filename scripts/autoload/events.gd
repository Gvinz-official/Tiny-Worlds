extends Node
## Global signal bus.
##
## Systems emit and listen here instead of holding direct references to each
## other. Add signals as systems need them; keep each one documented.

## A user setting changed. [param key] is a key of [code]Settings.DEFAULTS[/code].
signal setting_changed(key: StringName, value: Variant)

## The active UI language changed (after TranslationServer was updated).
signal locale_changed(locale: String)

## A new in-game day began (day counter starts at 1).
signal day_started(day: int)

## Time of day moved to another phase (DayNightCycle.Phase).
signal time_phase_changed(phase: int)

## The island's land shape changed (a plot was unlocked) and was re-rendered.
signal island_shape_changed()

## The island scene switched between walking and building (IslandWorld.Mode).
signal play_mode_changed(mode: int)

## The player cleared an obstacle (its id and top-left tile).
signal obstacle_cleared(obstacle_id: StringName, cell: Vector2i)

## A species appeared on the island for the first time.
signal creature_discovered(species_id: StringName)

## Something dropped rewards: Array of {"reward": StringName, "amount": int}.
## The wallet (milestone 6) adds them; the HUD shows "+N" popups.
signal rewards_dropped(rewards: Array, world_position: Vector2)
