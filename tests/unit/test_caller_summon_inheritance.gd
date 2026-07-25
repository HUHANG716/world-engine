extends GutTest
## Documents ambient/outpost inheritance for Caller summons (wave-clear soft-lock fix).


func test_wave_caller_summon_stays_non_ambient() -> void:
	var caller := EnemyBase.new()
	add_child_autofree(caller)
	caller.is_ambient = false
	var summon := EnemyBase.new()
	add_child_autofree(summon)
	Caller.inherit_summon_from_caller(summon, caller)
	assert_false(summon.is_ambient)
	assert_false(summon.is_in_group("ambient_enemies"))
	assert_false(summon.is_in_group("outpost_guards"))


func test_ambient_caller_summon_is_ambient() -> void:
	var caller := EnemyBase.new()
	add_child_autofree(caller)
	caller.is_ambient = true
	caller.mark_ambient()
	var summon := EnemyBase.new()
	add_child_autofree(summon)
	Caller.inherit_summon_from_caller(summon, caller)
	assert_true(summon.is_ambient)
	assert_true(summon.is_in_group("ambient_enemies"))
	assert_false(summon.is_in_group("outpost_guards"))


func test_outpost_guard_caller_summon_inherits_group_and_meta() -> void:
	var caller := EnemyBase.new()
	add_child_autofree(caller)
	caller.is_ambient = true
	caller.mark_ambient()
	caller.add_to_group("outpost_guards")
	caller.set_meta("outpost_id", 4242)
	var summon := EnemyBase.new()
	add_child_autofree(summon)
	Caller.inherit_summon_from_caller(summon, caller)
	assert_true(summon.is_ambient)
	assert_true(summon.is_in_group("ambient_enemies"))
	assert_true(summon.is_in_group("outpost_guards"))
	assert_eq(int(summon.get_meta("outpost_id")), 4242)
