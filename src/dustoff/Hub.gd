extends "res://src/dustoff/Canvas.gd"

var page := "home"
var region := 0
var t := 0.0
var buttons := []
var focus := 0
var log_page := 0
var gallery := 0
var record_index := 0
var axis_latched := false
var sting: AudioStreamPlayer

func _ready() -> void:
	SceneTransition.apply_scale_mode_for(scene_file_path)
	region = mini(4,floori(Dustoff.cleared/5.0))
	if not Dustoff.report.is_empty():
		page = "report"
		region = Dustoff.mission.region
		if Dustoff.music:
			sting = AudioStreamPlayer.new()
			sting.bus = "Music"
			sting.stream = load("res://assets/audio/music/music_sting_%s.ogg" % ("victory" if Dustoff.report.won else "loss"))
			sting.volume_linear = Settings.master_volume*Settings.music_volume
			add_child(sting)
			sting.play()

func _process(dt: float) -> void:
	t += dt
	queue_redraw()

func _draw() -> void:
	buttons.clear()
	if page=="home":
		home()
	else:
		var where: int = Dustoff.mission.region if page=="brief" else region
		panorama(Dispatch.TERRAIN[where],"Sunset",t)
		box(0,0,1280,720,Color(INK,0.84))
		box(0,0,1280,81,INK)
		wings(65,39)
		text_at(128,54,"DUSTOFF",36,LIGHT,true)
		text_at(307,50,"/     "+page.to_upper(),20,GOLD,true)
		text_at(738,49,"%03d  RESCUED      /      %02d  OF  25  CLEARED" % [Dustoff.rescued,Dustoff.cleared],18,MUTED,true,481,HORIZONTAL_ALIGNMENT_RIGHT)
		match page:
			"campaign": campaign()
			"brief": briefing()
			"modes": modes()
			"hangar": hangar()
			"logbook": logbook()
			"gallery": archive()
			"report": report()
			"options": options()
		button(52,635,175,54,"<   BACK","back")
	if Dustoff.save_error:
		text_at(486,711,"Could not save pilot profile",17,RED,true)

func wings(x: float,y: float) -> void:
	for side in [-1,1]:
		for j in 3:
			line(Vector2(x+side*14,y-8+7*j),Vector2(x+side*(38-6*j),y-8+7*j),GOLD,4)
	draw_arc(Vector2(x,y),11,0,TAU,32,GOLD,3,true)
	box(x-6,y-2,12,4,GOLD)
	box(x-2,y-6,4,12,GOLD)

func button(x: float,y: float,w: float,h: float,label: String,action: String,sub := "",locked := false) -> void:
	var current := buttons.size()==focus
	buttons.append([Rect2(x,y,w,h),action,locked])
	var bg := GOLD if current else Color("102635ee")
	var fg := INK if current else LIGHT
	if locked:
		fg = MUTED
		bg = Color("324050") if current else Color("101e2abf")
	box(x,y,w,h,bg)
	if current or not locked: box(x,y,4,h,LIGHT if current else Color("315464"))
	var px := 24 if h>=60 else 21
	text_at(x+20,y+h/2+px*0.34,label,px,fg,true,w-26)
	if sub!="":
		text_at(x+12,y+h/2+6,sub,16,INK if current and not locked else MUTED,true,w-32,HORIZONTAL_ALIGNMENT_RIGHT)

func home_rows() -> Array:
	return [
		["CAMPAIGN","campaign","%02d / 25" % Dustoff.cleared],
		["FLIGHT MODES","modes","08"],
		["HANGAR","hangar",Dustoff.FLEET[Dustoff.aircraft][0]],
		["PILOT LOG","logbook","%d medals" % Dustoff.medals.size()],
		["OPTIONS","options",""],
	]

func home() -> void:
	var bg := GameState.modern_tex("biome_desert/backdrop.png")
	draw_texture_rect(bg,Rect2(-12-7*sin(t*0.2),-9,-1330,745),false)
	var fade := Color(INK,0)
	box(0,0,143,720,Color(INK,0.96))
	draw_polygon(PackedVector2Array([Vector2(143,0),Vector2(764,0),Vector2(764,720),Vector2(143,720)]),
		PackedColorArray([Color(INK,0.96),fade,fade,Color(INK,0.96)]))
	draw_polygon(PackedVector2Array([Vector2(0,445),Vector2(1280,445),Vector2(1280,684),Vector2(0,684)]),
		PackedColorArray([fade,fade,INK,INK]))
	box(0,684,1280,36,INK)
	for i in 54:
		var x := fposmod(125*i-t*(32+i),1320)
		var y := 586+i*39%150+31*sin(t+i)
		line(Vector2(x,y),Vector2(x+4,y),Color(GOLD,0.4),1.5)
	aircraft(Vector2(881,411+8*sin(t*1.4)),Dustoff.aircraft,t,2.89,1,0.039+0.02*sin(t))
	wings(98,68)
	text_at(158,76,"AIR RESCUE     /     01",21,GOLD,true)
	text_at(51,201,"DUSTOFF",123,LIGHT,true)
	text_at(63,243,"B R I N G    T H E M    H O M E",21,GOLD,true)
	var rows := home_rows()
	for i in rows.size():
		button(62,286+i*57,389,49,rows[i][0],rows[i][1],rows[i][2])
	text_at(62,681,"SELECT    /    Enter or A             BACK    /    Esc or B",16,MUTED,true)
	button(926,605,291,58,"CREW","crew","2P   SPLIT SCREEN" if Dustoff.coop else "1P   SOLO")
	text_at(704,654,"LOCAL PLAY",16,MUTED,true,200,HORIZONTAL_ALIGNMENT_RIGHT)

func campaign() -> void:
	text_at(56,151,Dispatch.THEATERS[region].to_upper(),49,LIGHT,true)
	text_at(57,187,"THEATER  %02d   /   05     •     %s" % [region+1,Dispatch.WEATHER[region].to_upper()],17,GOLD,true)
	for i in 5:
		var index := region*5+i
		var locked := Dustoff.cleared<index
		var status := "LOCKED" if locked else ("CLEARED" if index<Dustoff.cleared else "NEXT")
		if Dustoff.patches.has(index): status = "PATCH   /   "+status
		button(55,220+i*75,520,65,"%02d    %s" % [index+1,Dispatch.ROUTES[index][0]],"route%d" % index,status,locked)
	# Flight chart with the five selectable waypoints for this theater.
	var chart := Rect2(620,127,605,454)
	draw_texture_rect(GameState.modern_tex("biome_"+Dispatch.TERRAIN[region]+"/backdrop.png"),chart,false,Color("889fb4"))
	draw_rect(chart,Color(INK,0.21))
	for i in 12:
		box(620+i*50,127,1,454,Color(LIGHT,0.12))
		if i<10: box(620,127+i*50,605,1,Color(LIGHT,0.12))
	var prev := Vector2.ZERO
	for i in 5:
		var pos := Vector2(703+i*109,375+91*sin(i*1.7+region))
		var index := region*5+i
		var col := GOLD if focus==i else (MINT if index<=Dustoff.cleared else MUTED)
		if i:
			var inset := prev.direction_to(pos)*25
			draw_dashed_line(prev+inset,pos-inset,LIGHT,2,9)
		draw_circle(pos,24,INK)
		draw_arc(pos,24,0,TAU,36,col,3,true)
		text_at(pos.x-20,pos.y+7,"%02d" % (index+1),19,col,true,40,HORIZONTAL_ALIGNMENT_CENTER)
		buttons.append([Rect2(pos-Vector2(26,26),Vector2(52,52)),"route%d" % index,index>Dustoff.cleared])
		prev = pos
	text_at(644,167,"FLIGHT CHART   /   "+Dispatch.TERRAIN[region].to_upper(),18,LIGHT,true)
	button(620,635,290,54,"<   PREV THEATER","prev")
	button(929,635,296,54,"NEXT THEATER   >","next")

func briefing() -> void:
	var m := Dustoff.mission
	var daily: bool = m.mode=="Daily"
	var craft := 0 if daily else Dustoff.aircraft
	var total := 4 if m.event in ["crash","contact"] else 0
	for group in m.groups: total += group[1]
	var rect := Rect2(55,127,566,310)
	draw_texture_rect(GameState.modern_tex("biome_"+Dispatch.TERRAIN[m.region]+"/backdrop.png"),rect,false,scene_color(m.light))
	aircraft(Vector2(336,327+5*sin(t)),craft,t,1.96,1,0.06)
	box(55,437,566,147,PANEL)
	if Dustoff.touch or DisplayServer.is_touchscreen_available():
		text_at(79,478,"Drag the left circle to fly. Tap FIRE on the right.",19,LIGHT,true)
		text_at(79,516,"Release to hover. Tap II to pause.",18,MUTED)
	else:
		text_at(79,478,"P1   WASD + Space     /     P2   Arrows + Enter",19,LIGHT,true)
		text_at(79,516,"Gamepad   /   Left stick to fly, A to fire. Release to hover.",17,MUTED)
	text_at(79,551,"Gold pads need a landing. Blue rings need a hover.",18,MUTED)
	text_at(670,155,"%s    /    %s" % [Dispatch.THEATERS[m.region].to_upper(),m.light.to_upper()],20,GOLD,true)
	text_at(668,225,m.title.to_upper(),47,LIGHT,true,561)
	draw_multiline_string(ThemeDB.fallback_font,Vector2(670,280),m.brief,HORIZONTAL_ALIGNMENT_LEFT,537,23)
	if m.mode in ["Dispatch","Daily"]:
		text_at(670,362,"EVENT   /   "+m.event.to_upper(),18,ICE,true)
	text_at(670,407,"%d  TO RESCUE     /     %s" % [total,("%d SEC" % m.limit) if m.limit else "OPEN CLOCK"],21,MINT,true)
	text_at(670,452,"%s   /   %d seats   /   %s" % [Dustoff.FLEET[craft][0],Dustoff.FLEET[craft][1],Dustoff.GEAR[0 if daily else Dustoff.gear]],21,LIGHT,true)
	var scores: Array = Dustoff.boards.get(m.key,[])
	text_at(670,496,"BEST    %06d" % (scores[0] if scores else 0),19,MUTED,true)
	button(672,534,544,67,"LAUNCH","fly","2P   /   CO-OP" if Dustoff.coop else "1P   /   SOLO")
	button(672,635,259,54,"AIRCRAFT","plane",Dustoff.FLEET[craft][0],daily)
	button(950,635,266,54,"CREW","crew","2P" if Dustoff.coop else "1P")

func modes() -> void:
	text_at(55,158,"FLIGHT MODES",51,LIGHT,true)
	for i in 8:
		var x := 55+(i/4)*600
		var y := 204+i%4*100
		button(x,y,566,54,Dispatch.MODES[i+1].to_upper(),"mode%d" % (i+1))
		text_at(x+5,y+81,Dispatch.DESCRIPTIONS[i+1],17,MUTED)
	button(655,635,565,54,"FREE FLIGHT THEATER","next",Dispatch.TERRAIN[region].to_upper())

func hangar() -> void:
	var spec: Array = Dustoff.FLEET[Dustoff.aircraft]
	text_at(58,157,"SELECT AIRCRAFT",45,LIGHT,true)
	for i in Dustoff.FLEET.size():
		var plane: Array = Dustoff.FLEET[i]
		var locked: bool = plane[6]>Dustoff.cleared
		button(56,185+i*65,385,57,plane[0],"craft%d" % i,("%d CLEARS" % plane[6]) if locked else ("ACTIVE" if i==Dustoff.aircraft else "%d SEATS" % plane[1]),locked)
	box(483,116,738,443,Color(INK,0.54))
	for i in 12: box(502+i*62,122,1,430,Color(ICE,0.08))
	text_at(512,168,spec[0].to_upper(),40,GOLD,true)
	text_at(520,163,"MASTERY   /   %d HOME" % Dustoff.mastery[Dustoff.aircraft],18,MINT,true,666,HORIZONTAL_ALIGNMENT_RIGHT)
	aircraft(Vector2(866,393+6*sin(t*1.7)),Dustoff.aircraft,t,2.53)
	text_at(514,467,spec[7],24,LIGHT,true)
	text_at(514,508,"%d SEATS     /     %d HULL     /     %d SPEED" % [spec[1],spec[3],spec[2]],20,MUTED,true)
	button(263,635,302,54,"PAINT","paint",Dustoff.COLORS[Dustoff.paint])
	button(580,635,283,54,"NOSE ART","mark",Dustoff.MARKS[Dustoff.mark])
	button(878,635,344,54,"KIT","gear",Dustoff.GEAR[Dustoff.gear])
	text_at(56,603,"New kits every 2 clears   /   Nose art every 12 rescues per aircraft   /   Paint at 64 rescues and 5 patches",18,MUTED)

func logbook() -> void:
	text_at(54,154,"PILOT LOG",49,LIGHT,true)
	text_at(56,194,"MEDALS   /   %d OF 10" % Dustoff.medals.size(),18,GOLD,true)
	for i in 10:
		var x := 62+(i/5)*255
		var y := 236+(i%5)*49
		var earned := Dustoff.medals.has(i)
		draw_circle(Vector2(x+9,y-7),11,GOLD if earned else MUTED,false,3,true)
		if earned: draw_circle(Vector2(x+9,y-7),5,GOLD)
		text_at(x+35,y,Dustoff.MEDALS[i],19,LIGHT if earned else MUTED,true)
	text_at(56,502,"MISSION PATCHES    /    %d OF 25" % Dustoff.patches.size(),18,GOLD,true)
	for i in 25:
		var x := 62+i%13*37
		var y := 539+(i/13)*40
		var c := MINT if Dustoff.patches.has(i) else MUTED
		poly([x,y-17,x+31,y-17,x+31,y+4,x+15,y+12,x,y+4],c if Dustoff.patches.has(i) else INK)
		text_at(x,y+3,"%02d" % (i+1),15,INK if Dustoff.patches.has(i) else c,true,31,HORIZONTAL_ALIGNMENT_CENTER)
	box(591,114,633,476,PANEL)
	var keys := Dustoff.boards.keys()
	if log_page<2:
		text_at(618,157,"RECENT FLIGHTS    /    %d OF 2" % (log_page+1),21,MINT,true)
		for i in 10:
			if i+log_page*10<Dustoff.logbook.size():
				text_at(618,199+39*i,Dustoff.logbook[i+log_page*10],17,LIGHT,false,586)
		if not Dustoff.logbook: text_at(618,234,"Fly a mission to start your log.",20,MUTED)
	elif keys:
		var key: String = keys[record_index%keys.size()]
		var label := key
		if key.begins_with("Campaign-"):
			label = Dispatch.ROUTES[clampi(key.get_slice("-",1).to_int(),0,24)][0]
			if key.ends_with(" DUO"): label += " DUO"
		text_at(618,163,"LOCAL TOP FIVE   /   "+label.to_upper(),23,GOLD,true)
		for i in Dustoff.boards[key].size():
			text_at(618,230+i*56,"%02d      %06d" % [i+1,Dustoff.boards[key][i]],32,LIGHT,true)
		button(618,503,572,56,"NEXT LEADERBOARD","board")
	else: text_at(618,164,"No local scores yet.",20,MUTED)
	button(265,635,278,54,"ART GALLERY","gallery")
	button(591,635,633,54,["OLDER FLIGHTS","LOCAL LEADERBOARDS","RECENT FLIGHTS"][log_page],"logs")

func first_exhibit() -> Dictionary:
	return {"title":"Rescue wings", "caption":"The cross on the flight badge marks your mission. Every seat is a chance to bring someone home."}

func draw_first_exhibit() -> void:
	draw_set_transform(Vector2(405,383),0,Vector2.ONE*6)
	wings(0,0)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func archive() -> void:
	var exhibit := first_exhibit()
	var captions := [exhibit.caption,
		"The first Modern helicopter painted every panel into a fixed sprite.",
		"The new aircraft uses separate shapes for glass, fins and cabin. Count the heads in the windows.",
		"The last light on the dunes frames the first rescue.", "Low flight shelters you from the monsoon.",
		"Snow hides the horizon. The runway lights keep their color.", "The deck moves under the winch. Follow its rhythm.",
		"Look beyond the last beacon. Every route hides a signal."]
	var names := [exhibit.title,"Modern","Dustoff"]+Dispatch.THEATERS
	text_at(53,154,names[gallery].to_upper(),47,LIGHT,true)
	box(55,190,700,395,INK)
	match gallery:
		0: draw_first_exhibit()
		1: sprite("chopper/side",Vector2(398,499),223)
		2: aircraft(Vector2(408,481),Dustoff.aircraft,t,2.48)
		_: draw_texture_rect(GameState.modern_tex("biome_"+Dispatch.TERRAIN[gallery-3]+"/backdrop.png"),Rect2(55,190,700,395),false)
	draw_multiline_string(ThemeDB.fallback_font,Vector2(800,243),captions[gallery],HORIZONTAL_ALIGNMENT_LEFT,380,22)
	if gallery>=3:
		for patch_id in Dustoff.patches:
			if patch_id/5==gallery-3:
				draw_multiline_string(TITLE,Vector2(800,460),Dispatch.SIGNALS[gallery-3],HORIZONTAL_ALIGNMENT_LEFT,380,21,-1,MINT)
				break
	button(581,635,291,54,"<   PREVIOUS","older")
	button(895,635,314,54,"NEXT   >","newer","%02d / 08" % (gallery+1))

func report() -> void:
	var result := Dustoff.report
	var m := Dustoff.mission
	text_at(58,149,m.title.to_upper(),49,LIGHT,true)
	box(55,177,370,404,PANEL)
	text_at(55,234,result.reason.to_upper(),22,MINT if result.won else GOLD,true,370,HORIZONTAL_ALIGNMENT_CENTER)
	text_at(55,436,result.rank,184,GOLD,true,370,HORIZONTAL_ALIGNMENT_CENTER)
	text_at(55,514,"%06d PTS" % result.points,39,LIGHT,true,370,HORIZONTAL_ALIGNMENT_CENTER)
	if result.best: text_at(55,551,"PERSONAL BEST",19,MINT,true,370,HORIZONTAL_ALIGNMENT_CENTER)
	var labels := ["BROUGHT HOME","CASUALTIES","FLIGHT TIME","DAMAGE TAKEN","BEST STREAK","CLOSEST ESCAPE"]
	var values := [str(result.saved),str(result.lost),"%02d:%02d" % [result.time/60,result.time%60],str(result.hits),str(result.streak),"%d m" % result.gap if result.near else "—"]
	for i in labels.size():
		var y := 218+48*i
		text_at(491,y,labels[i],21,MUTED,true)
		text_at(744,y,values[i],24,LIGHT,true,439,HORIZONTAL_ALIGNMENT_RIGHT)
		box(489,y+12,697,1,Color(MUTED,0.29))
	var rewards: Array = result.awards.duplicate()
	if result.won:
		if result.hits==0: rewards.append("Clean flight  +2,000")
		if result.lost==0: rewards.append("All safe  +5,000")
		if result.saved>=64: rewards.append("64 home  +10,000")
	if m.mode=="Campaign" and result.won and m.id in [4,9,19]:
		rewards.append("Aircraft  /  "+Dustoff.FLEET[{4:3,9:4,19:5}[m.id]][0])
	draw_multiline_string(TITLE,Vector2(490,517),"    •    ".join(rewards),HORIZONTAL_ALIGNMENT_LEFT,702,19,4,GOLD)
	if m.mode=="Campaign" and result.won and m.id<24: button(884,635,336,54,"NEXT MISSION   >","advance")
	button(546,635,313,54,"FLY AGAIN","fly")

func options() -> void:
	text_at(55,161,"OPTIONS",48,LIGHT,true)
	button(55,197,470,65,"Music","music","ON" if Dustoff.music else "OFF")
	button(55,276,470,65,"Shake and flashes","shake","ON" if Dustoff.shake else "OFF")
	button(55,355,470,65,"Touch controls","touch","ALWAYS" if Dustoff.touch else "AUTO")
	if not OS.has_feature("web"): button(55,434,470,65,"Quit game","quit")
	var lines := ["FLIGHT SCHOOL","WASD or arrows to fly. Release to hover.","Space or gamepad A to fire. Esc pauses.","In co-op, P2 flies with arrows and Enter.","One gamepad in co-op controls P2.","","Land at HQ to unload, repair and refuel.","Gold means land. Blue means hover.","Lift off and try again after a hard trial landing.","Look past the last site for a hidden signal."]
	for i in lines.size(): text_at(615,184+i*41,lines[i],21,GOLD if not i else LIGHT,not i)

func open_page(target: String, selected := 0) -> void:
	page = target
	focus = selected
	buttons.clear()
	queue_redraw()

func back() -> void:
	match page:
		"brief":
			if Dustoff.mission.mode=="Campaign": open_page("campaign",Dustoff.mission.id%5)
			else: open_page("modes",Dispatch.MODES.find(Dustoff.mission.mode)-1)
		"gallery": open_page("logbook")
		"home": return
		_:
			Dustoff.report = {}
			open_page("home")

func activate(action: String) -> void:
	AudioManager.play_sfx("ui_confirm")
	match action:
		"back": back()
		"campaign":
			region = mini(4,Dustoff.cleared/5)
			open_page("campaign",mini(Dustoff.cleared,24)%5)
		"modes","hangar","logbook","gallery","options": open_page(action)
		"crew":
			Dustoff.coop = not Dustoff.coop
			if page=="brief":
				Dustoff.mission.key = Dustoff.mission.key.trim_suffix(" DUO")+(" DUO" if Dustoff.coop else "")
		"prev","next":
			region = posmod(region+(1 if action=="next" else -1),5)
			if page=="campaign": focus = 0
		"older","newer": gallery = posmod(gallery+(1 if action=="newer" else -1),8)
		"logs":
			log_page = (log_page+1)%3
			focus = 2 if log_page==2 and Dustoff.boards else 1
		"board": record_index += 1
		"music","shake","touch":
			Dustoff.set(action,not Dustoff.get(action))
			Dustoff.save()
		"paint","mark","gear":
			var count: int = Dustoff.call(action+"_count")
			Dustoff.set(action,(Dustoff.get(action)+1)%count)
			Dustoff.save()
		"plane":
			var next := (Dustoff.aircraft+1)%6
			select_craft(next if Dustoff.FLEET[next][6]<=Dustoff.cleared else 0)
		"advance":
			Dustoff.prepare("Campaign",Dustoff.mission.id+1)
			region = Dustoff.mission.region
			open_page("brief")
		"fly":
			Dustoff.report = {}
			SceneTransition.transition_to(Dustoff.FLIGHT)
		"quit": get_tree().quit()
		_:
			if action.begins_with("route"):
				Dustoff.prepare("Campaign",action.to_int())
				open_page("brief")
			elif action.begins_with("mode"):
				Dustoff.prepare(Dispatch.MODES[action.to_int()],region*5)
				open_page("brief")
			elif action.begins_with("craft"):
				select_craft(action.to_int())

func select_craft(index: int) -> void:
	Dustoff.aircraft = index
	Dustoff.mark = mini(Dustoff.mark,Dustoff.mark_count()-1)
	Dustoff.save()

func _input(event: InputEvent) -> void:
	if GameState.input_locked or buttons.is_empty(): return
	if event.is_action_pressed("ui_cancel"):
		back()
		return
	var click: bool = event is InputEventScreenTouch and event.pressed or event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION
	if click or event is InputEventMouseMotion:
		for i in buttons.size():
			if buttons[i][0].has_point(event.position):
				focus = i-5 if page=="campaign" and i>=5 and i<10 else i
				if click and not buttons[i][2]: activate(buttons[i][1])
				break
		return
	var direction := 0
	if event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]: return
		if absf(event.axis_value)<0.25: axis_latched = false
		if axis_latched or absf(event.axis_value)<0.6: return
		axis_latched = true
		direction = 1 if event.axis_value>0 else -1
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right"): direction = 1
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left"): direction = -1
	if direction!=0:
		focus = posmod(focus+direction,buttons.size())
		if page=="campaign" and focus>=5 and focus<10: focus = 10 if direction>0 else 4
		AudioManager.play_sfx("ui_select")
	elif event.is_action_pressed("ui_accept") and not buttons[focus][2]:
		activate(buttons[focus][1])
