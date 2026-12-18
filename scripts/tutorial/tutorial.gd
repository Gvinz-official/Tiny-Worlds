class_name Tutorial
extends RefCounted
## The island spirit's first lessons, as data and rules only (no visuals).
##
## Steps run in order. Each step has one fact it watches; the director feeds
## the current facts in with [method check]. Counting facts (obstacles
## cleared, creatures petted, distance walked) must grow while the step is
## shown; state facts (flowers on the island, build mode) only have to hold.

## Step ids, in order. Each has TUT_<ID>_SAY and TUT_<ID>_GOAL texts.
const STEPS: Array[StringName] = [&"walk", &"clear", &"build", &"flowers", &"tree",
	&"butterfly", &"pet", &"board"]
## The fact each step watches and the value it needs.
const NEEDS := {
	&"walk": [&"moved", 64],
	&"clear": [&"cleared", 1],
	&"build": [&"building", 1],
	&"flowers": [&"flowers", 2],
	&"tree": [&"trees", 1],
	&"butterfly": [&"species", 1],
	&"pet": [&"petted", 1],
	&"board": [&"board", 1],
}
## Facts that count up: the step needs that much *more* than when it began.
const COUNTING: Array[StringName] = [&"moved", &"cleared", &"petted", &"board"]
## A step stays on screen at least this long, so its line can be read.
const MIN_SHOW := 2.5
const STEP_LEAVES := 10
const DONE_REWARDS := [{"reward": &"leaves", "amount": 40}, {"reward": &"stardust", "amount": 5}]

var step := 0
var finished := false
var skipped := false
## Facts as they were when the current step began (counting facts only).
var _base: Dictionary = {}
var _shown := 0.0


func is_active() -> bool:
	return not finished and step < STEPS.size()


func current() -> StringName:
	return STEPS[step] if is_active() else &""


## Feeds the latest facts. Returns true if the current step was completed
## (the tutorial moved on). [param delta] is time since the last call.
func check(facts: Dictionary, delta: float) -> bool:
	if not is_active():
		return false
	var id := current()
	var need: Array = NEEDS[id]
	var fact: StringName = need[0]
	var value := float(facts.get(fact, 0))
	if not _base.has(fact):
		_base[fact] = value if COUNTING.has(fact) else 0.0
	_shown += delta
	if value - float(_base[fact]) < float(need[1]) or _shown < MIN_SHOW:
		return false
	_next()
	return true


## The tutorial's 0..1 progress (for the bubble's little bar).
func progress() -> float:
	return 1.0 if finished else float(step) / STEPS.size()


func skip() -> void:
	finished = true
	skipped = true


func _next() -> void:
	step += 1
	_base.clear()
	_shown = 0.0
	if step >= STEPS.size():
		finished = true


func to_dict() -> Dictionary:
	return {"step": step, "finished": finished, "skipped": skipped}


static func from_dict(data: Dictionary) -> Tutorial:
	var t := Tutorial.new()
	var s: Variant = data.get("step", 0)
	t.step = clampi(int(s) if (s is int or s is float) else 0, 0, STEPS.size())
	t.finished = bool(data.get("finished", false)) or t.step >= STEPS.size()
	t.skipped = bool(data.get("skipped", false))
	return t
