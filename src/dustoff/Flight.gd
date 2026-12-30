extends "res://src/dustoff/Canvas.gd"

const Sortie = preload("res://src/dustoff/Sortie.gd")
const View = preload("res://src/dustoff/View.gd")
var sim: Sortie
var views := []
var layers := []
var engine: AudioStreamPlayer
var wind: AudioStreamPlayer
static var wind_stream: AudioStreamWAV
var paused := false
var leaving := false
var selected := 0
var overlay: Control
var old_rate: int
var touch := false
var outro := 0.0

func _ready() -> void:
	SceneTransition.apply_scale_mode_for(scene_file_path)
	old_rate = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 60
	if Dustoff.mission.is_empty(): Dustoff.prepare("Campaign",0)
	sim = Sortie.new(Dustoff.mission,Dustoff.coop,Dustoff.aircraft,Dustoff.gear)
	touch = Dustoff.touch or DisplayServer.is_touchscreen_available()
	var span := 1280.0/sim.pilots.size()
	for p in sim.pilots:
		var frame := Control.new()
		frame.clip_contents = true
		frame.position.x = p.id*span
		frame.size = Vector2(span,720)
		add_child(frame)
		var view := View.new()
		view.sim = sim
		view.pilot = p
		view.w = span
		view.touch = touch
		view.size = frame.size
		frame.add_child(view)
		views.append(view)
	overlay = Control.new()
	add_child(overlay)
	overlay.draw.connect(draw_overlay)
	for layer in ["calm","tension","action"]:
		if Dustoff.music: layers.append(loop_audio("music/music_%s_%s" % [sim.biome,layer],"Music"))
	engine = loop_audio("sfx/engine_loop","SFX")
	wind = AudioStreamPlayer.new()
	wind.bus = "SFX"
	if wind_stream==null: wind_stream = windy_air()
	wind.stream = wind_stream
	wind.volume_db = -55
	add_child(wind)
	wind.play()

# Two filtered noise bands. Generate a short loop once so gusts need no audio thread work.
static func windy_air() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 16000
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = 32000
	var data := PackedByteArray()
	data.resize(stream.loop_end*2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 1001
	var lo := 0.0
	var hi := 0.0
	for sample in stream.loop_end:
		var white := noise.randf_range(-1,1)
		lo = lerpf(lo,white,0.085)
		hi = lerpf(hi,lo,0.018)
		var fade := clampf(mini(sample,stream.loop_end-1-sample)/160.0,0,1)
		data.encode_s16(sample*2,int((lo-hi)*15000*fade))
	stream.data = data
	return stream

func loop_audio(path: String, bus_name: String) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.bus = bus_name
	var stream: AudioStreamOggVorbis = load("res://assets/audio/"+path+".ogg")
	stream.loop = true
	voice.stream = stream
	voice.volume_db = -55
	add_child(voice)
	voice.play()
	return voice

func _exit_tree() -> void:
	Engine.physics_ticks_per_second = old_rate

func _physics_process(dt: float) -> void:
	if paused or leaving or GameState.input_locked: return
	if sim.done:
		outro += dt
		if outro>=1.1: complete()
		return
	var layer := 0
	var pitch := 0.0
	for p in sim.pilots:
		p.controls(Dustoff.coop)
		if p.hull<=1 or p.threat>0 or (sim.mission.limit and sim.remaining<16):
			layer = 2
		elif p.load_count>0 or sim.weather>0.6: layer = maxi(1,layer)
		pitch = maxf(pitch,0.76 if p.grounded else 1.0+p.vel.length()*0.0006)
	engine.pitch_scale = lerpf(engine.pitch_scale,pitch*Dustoff.FLEET[sim.pilots[0].model][5],dt*4)
	engine.volume_db = linear_to_db(Settings.master_volume*Settings.sfx_volume*0.31)
	wind.pitch_scale = (1.3 if sim.sea else 0.84)+0.23*sin(sim.duration*1.1)+sim.weather*0.47
	wind.volume_linear = Settings.master_volume*Settings.sfx_volume*(0.05+sim.weather*0.48+(0.19 if sim.sea else 0.0))
	for i in layers.size():
		var volume := Settings.master_volume*Settings.music_volume*0.68 if i==layer else 0.0
		layers[i].volume_linear = move_toward(layers[i].volume_linear,volume,dt*0.92)
	sim.step(dt)
	for view in views: view.queue_redraw()
	overlay.queue_redraw()

func complete() -> void:
	Dustoff.record(sim.results())
	leave(Dustoff.HUB)

func leave(path: String) -> void:
	leaving = true
	engine.stop()
	wind.stop()
	for player in layers: player.stop()
	AudioManager.stop_gameplay_audio()
	SceneTransition.transition_to(path)

func draw_overlay() -> void:
	if Dustoff.coop: overlay.draw_rect(Rect2(638,0,4,720),INK)
	if not paused and not sim.done: return
	overlay.draw_rect(Rect2(0,0,1280,720),Color(INK,0.67))
	overlay.draw_rect(Rect2(345,126,590,468),PANEL)
	overlay.draw_rect(Rect2(345,126,590,5),GOLD)
	var heading := "FLIGHT PAUSED" if paused else sim.ending.to_upper()
	overlay.draw_string(TITLE,Vector2(372,207),heading,HORIZONTAL_ALIGNMENT_CENTER,536,44,LIGHT)
	if not paused:
		overlay.draw_string(TITLE,Vector2(382,385),"%06d" % sim.points,HORIZONTAL_ALIGNMENT_CENTER,516,84,GOLD)
		return
	for i in 3:
		var label: String = ["Resume","Restart","End flight"][i]
		overlay.draw_rect(Rect2(410,241+i*76,460,61),GOLD if selected==i else INK)
		overlay.draw_string(TITLE,Vector2(410,281+i*76),label,HORIZONTAL_ALIGNMENT_CENTER,460,26,INK if selected==i else LIGHT)
	overlay.draw_string(ThemeDB.fallback_font,Vector2(370,516),"P1   WASD + Space      /      P2   Arrows + Enter",HORIZONTAL_ALIGNMENT_CENTER,540,19,MUTED)
	overlay.draw_string(ThemeDB.fallback_font,Vector2(370,553),"Land to board. Hover inside blue rings to winch.",HORIZONTAL_ALIGNMENT_CENTER,540,19,MUTED)

func pause_flight() -> void:
	paused = not paused
	selected = 0
	for p in sim.pilots:
		p.touch_id = -1
		p.fire_id = -1
		p.stick = Vector2.ZERO
	engine.stream_paused = paused
	wind.stream_paused = paused
	for voice in layers: voice.stream_paused = paused
	overlay.queue_redraw()

func choose() -> void:
	match selected:
		0: pause_flight()
		1: leave(Dustoff.FLIGHT)
		2:
			if sim.mission.mode=="Survival" and sim.saved>0:
				sim.finish(false,"Stood down")
				complete()
			else: leave(Dustoff.HUB)

func _input(event: InputEvent) -> void:
	if GameState.input_locked or leaving or sim.done: return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		pause_flight()
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		touch = true
		for view in views: view.touch = true
		if not paused:
			touch_control(event)
			return
	var click: bool = event is InputEventScreenTouch and event.pressed or event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION
	if not paused:
		if click and event.position.y<80 and fposmod(event.position.x,views[0].w)>views[0].w-75: pause_flight()
		return
	if event.is_action_pressed("ui_down"): selected = (selected+1)%3
	if event.is_action_pressed("ui_up"): selected = (selected+2)%3
	if event.is_action_pressed("ui_accept"): choose()
	if click or event is InputEventMouseMotion:
		for i in 3:
			if Rect2(410,241+i*76,460,61).has_point(event.position):
				selected = i
				if click: choose()
	overlay.queue_redraw()

func touch_control(event: InputEvent) -> void:
	var w: float = views[0].w
	for p in sim.pilots:
		var local: Vector2 = event.position-Vector2(p.id*w,0)
		if event is InputEventScreenTouch:
			if not event.pressed:
				if p.touch_id==event.index:
					p.touch_id = -1
					p.stick = Vector2.ZERO
				if p.fire_id==event.index: p.fire_id = -1
			elif local.x>=0 and local.x<w:
				if local.y<80 and local.x>w-75:
					pause_flight()
					return
				if local.x<w*0.5: p.touch_id = event.index
				else: p.fire_id = event.index
		if p.touch_id==event.index: p.stick = ((local-Vector2(88,551))/55).limit_length()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not paused and not leaving and not sim.done:
		pause_flight()
