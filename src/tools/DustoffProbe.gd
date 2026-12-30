extends Node

# Steer via the same stick and fire inputs as a player. No teleporting, invincibility,
# clock skips, or edits to the active mission. This probe never records a score.
const Sortie = preload("res://src/dustoff/Sortie.gd")
const Dispatch = preload("res://src/dustoff/Dispatch.gd")

func _ready() -> void:
	var failed := false
	for i in Dispatch.ROUTES.size():
		if not fly(Dispatch.mission("Campaign",i,0)):
			failed = true
		await get_tree().process_frame
	for mode in Dispatch.MODES.slice(1):
		if not fly(Dispatch.mission(mode,0,20261212)):
			failed = true
		await get_tree().process_frame
	AudioManager.stop_gameplay_audio()
	print("DUSTOFF FAIL" if failed else "DUSTOFF OK")
	await get_tree().create_timer(0.25).timeout
	get_tree().quit(1 if failed else 0)

func fly(order: Dictionary) -> bool:
	var sim := Sortie.new(order,false,0,0)
	var p := sim.pilots[0]
	var site := 0
	var wave := 1
	for tick in 18000:
		if sim.done or (sim.free and sim.saved==sim.goal) or sim.wave>=5: break
		if wave!=sim.wave:
			site = 0
			wave = sim.wave
		while site<sim.zones.size() and sim.zones[site].left==0:
			site += 1
		var target := sim.zones[site] as Dictionary if site<sim.zones.size() and p.load_count<p.seats else {}
		var x: float = target.x if target else sim.home
		var y := sim.pad_height(target) if target else Sortie.FLOOR_Y
		if absf(x-p.pos.x)>95: y = 380
		elif y==Sortie.FLOOR_Y: y += 5
		var diff := Vector2(x,y)-p.pos
		p.stick = Vector2(clampf((diff.x-p.vel.x*0.135)*0.027,-1,1),
			clampf((diff.y-p.vel.y*0.13)*0.035,-1,1)).limit_length()
		p.firing = true
		sim.step(1.0/60)
	var success := (sim.won or sim.free) and sim.saved==sim.goal or sim.wave>=5
	print("%s   %s   %d/%d   %ds   wave %d" % ["PASS" if success else "FAIL",order.title,sim.saved,sim.goal,sim.duration,sim.wave])
	return success
