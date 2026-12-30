extends "res://src/dustoff/Canvas.gd"

const Sortie = preload("res://src/dustoff/Sortie.gd")
const Pilot = preload("res://src/dustoff/Pilot.gd")
const MAX_LOOK_AHEAD := 0.008 # Fraction of each pilot's view, independent of zoom.
var sim: Sortie
var pilot: Pilot
var w: float
var t: float
var cam: float
var origin: Vector2
var zoom: float
var lighting: Color
var touch: bool

func _draw() -> void:
	t = sim.duration
	zoom = pilot.zoom
	var travel := clampf(pilot.vel.x / pilot.speed, -1.0, 1.0)
	var lead := travel * w * MAX_LOOK_AHEAD / zoom
	cam = clampf(pilot.pos.x + lead, w*0.38/zoom, sim.edge-w*0.27/zoom)
	origin = Vector2(w*0.5,380)-Vector2(cam,380)*zoom
	if pilot.shake>0 and Dustoff.shake:
		origin += Vector2.from_angle(t*117)*pilot.shake
	var light: String = sim.mission.light
	if pilot.model==3 and sim.night: light = "Dawn"
	lighting = scene_color(light)
	panorama(sim.biome,light,t,cam-400)
	if sim.blackout: box(0,0,w,720,Color(INK,0.4))
	world()
	terrain()
	for z in sim.zones:
		if absf(z.x-cam)<w*0.65+230: site(z)
	encounters()
	for p in sim.pilots:
		if p.respawn>0: continue
		var at: Vector2 = p.pos
		draw_set_transform(origin+Vector2(at.x,592)*zoom,0,Vector2(zoom,0.12))
		draw_circle(Vector2.ZERO,58,Color(INK,0.32))
		world()
		if sim.night or sim.weather>0.2:
			var end := at.x+p.facing*(595-at.y)*0.39
			poly([at.x+38*p.facing,at.y-15,end-76,591,end+76,591],Color(LIGHT,0.18))
			line(Vector2(end-68,590),Vector2(end+68,590),Color(LIGHT,0.32),5)
		if p.target>=0 and sim.zones[p.target].type!="land":
			var z: Dictionary = sim.zones[p.target]
			line(at-Vector2(0,20),Vector2(z.x,z.y),LIGHT,1.5)
			sprite("hostage/load",Vector2(z.x,z.y).lerp(at,p.boarding),28)
		if p.invulnerable<=0 or sin(t*30)>-0.35:
			var scale_px: float = [0.83,0.70,0.98,0.8,0.91,0.79][p.model]
			aircraft(origin+at*zoom,p.model,t,zoom*scale_px,p.facing,p.vel.x*0.00026,p.load_count)
		world()
		if sim.pilots.size()>1:
			text_at(at.x-12,at.y-77,"P%d" % (p.id+1),16,MINT if p.id==0 else GOLD,true)
	# Put the queue on the near side of the aircraft so the cabin never hides it.
	for z in sim.zones:
		if z.left and not z.hidden and absf(z.x-cam)<w*0.65+230:
			crew(z)
	particles()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	atmosphere()
	hud()

func world() -> void:
	draw_set_transform(origin,0,Vector2.ONE*zoom)

func terrain() -> void:
	var start := cam-950
	var prefix := "biome_"+sim.biome+"/"
	if sim.sea:
		box(start,584,2000,280,Color("12687d")*lighting)
		for i in 125:
			var x := start+fposmod(i*137-t*26-start,1900)
			var y := 590+i*i%104+4*sin(t*3+i)
			line(Vector2(x,y),Vector2(x+18+i%48,y-2),Color(ICE,0.44),2)
	else:
		draw_texture_rect(GameState.modern_tex(prefix+"ground.png"),Rect2(start,590,2000,225),false,lighting)
		for i in range(floori(start/84),ceili((start+2000)/84)):
			var x := i*84
			if sim.biome=="jungle":
				for j in 3:
					draw_circle(Vector2(x-22+j*19,574),21+12*sin(i+j),Color("15423c")*lighting)
			if i%4==0:
				sprite(prefix+"fence",Vector2(x,593),44,lighting)
			for j in 4:
				var h := 9+5*sin(i+j)
				line(Vector2(x+j*4,592),Vector2(x+j*4+3*sin(t*3+i),592-h),Color(INK,0.42),2)
	if sim.home>Sortie.START:
		sprite("chopper/wreck",Vector2(Sortie.START,590),58)
		sprite("fx/flame",Vector2(Sortie.START,580),80+9*sin(t*12))
	if absf(sim.home-cam)<1050:
		var x := sim.home
		sprite(prefix+"base",Vector2(x-93,597),155,lighting)
		box(x-155,586,310,15,INK)
		box(x-146,586,292,3,MINT)
		for side in [-1,1]:
			glow(Vector2(x+side*140,582),18+5*sin(t*6),MINT)
		for i in mini(5,1+floori(Dustoff.cleared/5.0)):
			var pole := x-190+i*19
			line(Vector2(pole,588),Vector2(pole,494),INK)
			poly([pole,495,pole+17,498+sin(t*6)*3,pole,506],GOLD)
		if Dustoff.cleared>=2 or sim.saved>0:
			var ax := x-145+minf(1,(t-sim.delivered_at)/3)*57
			box(ax-35,556,53,25,LIGHT)
			box(ax+16,566,18,15,LIGHT)
			box(ax-20,561,5,15,RED)
			box(ax-25,566,15,5,RED)
			for side in [-1,1]: draw_circle(Vector2(ax+side*21,581),6,INK)
			if not sim.blackout: glow(Vector2(ax+8,554),10,RED if sin(t*11)>0 else ICE)
		for i in mini(7,1+sim.saved):
			sprite("hostage/wave_%d" % (1+int(t*5+i)%3),Vector2(x-125+i*17,587-absf(sin(i+t*6))*6),29)
		tag(x,397,"HQ  /  REPAIR",MINT)
	if sim.mission.mode=="Campaign":
		var x := sim.patch_x
		if sim.sea:
			poly([x-85,590,x+85,590,x+63,611,x-71,611],INK)
			box(x-81,588,162,4,MUTED)
		if sim.patch: return
		glow(Vector2(x,554),22,Color("dc93ff"))
		draw_arc(Vector2(x,554),17,t,t+5.2,16,LIGHT,1.6,true)
		if absf(x-pilot.pos.x)<240: tag(x,492,"SECRET  /  LAND",LIGHT)

func tag(x: float,y: float,label: String,col: Color) -> void:
	var wide := TITLE.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+22
	box(x-wide/2,y-21,wide,29,INK)
	text_at(x-wide/2,y+1,label,17,col,true,wide,HORIZONTAL_ALIGNMENT_CENTER)

func site(z: Dictionary) -> void:
	var x: float = z.x
	var y: float = z.y
	if z.hidden:
		if int(t*3)%2: glow(Vector2(x,550),32,GOLD)
		return
	var color := GOLD if z.type=="land" else ICE
	if z.type=="land":
		sprite("biome_"+sim.biome+"/house",Vector2(x+103,595),115,lighting)
		if sim.crashed and x==sim.distress_x:
			sprite("chopper/wreck",Vector2(x-120,589),54)
			for i in 7:
				var age := fmod(t+i*0.48,3.36)
				draw_circle(Vector2(x-120+age*30,556-age*100),15+age*7,Color(INK,0.6-age*0.17))
	else:
		if z.type=="ship":
			poly([x-118,y,x+112,y,x+84,y+32,x-89,y+32],INK)
			box(x-83,y-31,52,31,LIGHT*lighting)
			box(x-77,y-25,38,9,INK)
			line(Vector2(x-60,y-30),Vector2(x-60,y-56),LIGHT)
			glow(Vector2(x-60,y-56),13,RED)
		else:
			sprite("alien/saucer" if sim.biome=="alien" else "fx/helipad",Vector2(x,y+29),40)
			if sim.biome!="alien":
				for side in [-1,1]: line(Vector2(x+side*100,y),Vector2(x+side*154,-100),INK,3)
		if z.left>0:
			draw_arc(Vector2(x,sim.pad_height(z)),40+4*sin(t*4),0,TAU,40,ICE,3,true)
	if z.left<=0: return
	if sim.trials:
		for site_data in sim.zones:
			if site_data==z: break
			if site_data.left>0:
				tag(x,y-108,"STANDBY",MUTED)
				return
	var extent := 39 if sim.trials else 103
	box(x-extent,y-2,extent*2,4,color)
	glow(Vector2(x-extent,y-5),15,color)
	glow(Vector2(x+extent,y-5),15,color)
	var action := "LAND" if z.type=="land" else "HOVER"
	tag(x,sim.pad_height(z)-108,"%s   /   %d" % [action,z.left],color)


func crew(z: Dictionary) -> void:
	var x: float = z.x
	var y: float = z.y
	var boarding = null
	for p in sim.pilots:
		if p.target>=0 and sim.zones[p.target]==z: boarding = p
	for i in mini(z.left,9):
		var at := Vector2(x-55+i*14,y+2)
		var path := "wave_%d" % (1+int(t*5+i)%3)
		var height := 32.0
		if z.panic>0:
			height = 20
			at.x += sin(i+t*18)*6
		if boarding and z.type=="land":
			var side := -1 if boarding.pos.x>x else 1
			at.x = x+side*(48+i*12)
		if boarding and z.type=="land" and i<3:
			var support: bool = z.injured and z.left==2
			if support and i==0: height = 24
			at.x = lerpf(at.x,boarding.pos.x,boarding.boarding*(1 if support else 1-i*0.22))
			path = "run_%d" % (1+int(t*11+i)%4)
		sprite("hostage/"+path,at,height,GOLD if i==0 and z.left==z.count else Color.WHITE)

func encounters() -> void:
	if sim.mission.event=="contact" and not sim.crashed:
		var progress := smoothstep(0,sim.distress_time,t)
		var craft := Vector2(lerpf(230,sim.distress_x,progress),lerpf(165,385,progress))
		sprite("alien/saucer",craft,62)
		glow(craft,29,Color("da87ff"))
	if sim.mission.event=="crash" and not sim.crashed:
		var d := sim.distress_time-t
		sprite("jet/jet",Vector2(sim.distress_x-d*240,561-d*62),49)
		sprite("fx/flame",Vector2(sim.distress_x-d*240-52,560-d*62),45)
	if sim.mission.mode=="Campaign" and sim.mission.id%5==4 and t<15:
		sprite("alien/saucer",Vector2(sim.edge-t*350,155+18*sin(t)),32,Color(LIGHT,0.7))
	for drone in sim.patrols:
		if drone.down>0: continue
		var at: Vector2 = drone.pos
		sprite("alien/saucer" if sim.biome=="alien" else "jet/jet",at+Vector2(0,19),38,MUTED if sim.jammer>0 else Color.WHITE)
		if drone.warning and sim.jammer<=0:
			glow(at,35,RED)
			draw_arc(at,42,0,TAU,32,RED,2,true)
	for r in sim.rounds:
		line(r.pos,r.pos-r.vel*0.035,GOLD if r.friend else RED,5)
		glow(r.pos,13 if r.friend else 22,LIGHT if r.friend else RED)

func particles() -> void:
	for e in sim.effects:
		var a: float = e.time/e.life
		var at: Vector2 = e.pos
		match e.kind:
			"blast": sprite("fx/explosion_%d" % clampi(5-int(a*5),1,5),at+Vector2(0,60),130)
			"spark": line(at,at-e.vel*0.05,Color(GOLD,a),3)
			"score": tag(at.x,at.y,e.label,LIGHT)
			"smoke": draw_circle(at,19-13*a,Color(INK,0.51*a))
			_:
				var c: Color = [GOLD,MINT,LIGHT,ICE,Color("ea93fa")][sim.mission.region]
				if e.kind=="spray": c = ICE
				elif sim.biome=="jungle":
					line(at,at+Vector2(6,3*sin(t*8)),Color(MINT,a*0.85),3)
					continue
				draw_circle(at,14-10*a,Color(c,a*0.48))

func atmosphere() -> void:
	var weather := sim.weather
	if weather>0:
		var col: Color = [GOLD,ICE,LIGHT,ICE,Color("df86fe")][sim.mission.region]
		box(0,0,w,720,Color(col,weather*0.12))
		for i in int(190*weather):
			var v := Vector2(-273,555) if sim.mission.region in [1,3] else Vector2(-408,73)
			if sim.mission.region==4: v.y = -220
			var point := Vector2(i*139,i*79)+v*t*(0.7+0.08*(i%7))
			var at := Vector2(fposmod(point.x,w),fposmod(point.y,720))
			line(at,at+v*(0.01 if sim.mission.region==2 else 0.036),Color(col,0.45),2)
	if sim.flash>0 and Dustoff.shake:
		if sim.mission.region in [1,3,4]:
			var tip := Vector2(w*0.79,0)
			for i in 9:
				var to := tip+Vector2(52*sin(t*2+i*4),35)
				line(tip,to,Color(ICE,sim.flash*1.8),7)
				line(tip,to,Color(LIGHT,sim.flash*3),2)
				tip = to
		box(0,0,w,720,Color(LIGHT,sim.flash))
	if pilot.shake>0: box(0,0,w,720,Color(RED,pilot.shake*0.025))
	for i in 14:
		var x := fposmod(i*169-cam*1.7,1720)-120
		poly([x-94,740,x-34,682+19*sin(i),x+12,653+i%4*11,x+88,740],Color(INK,0.6))

func hud() -> void:
	var p := pilot
	var next := sim.destination(p)
	var x: float = sim.home if next<0 else sim.zones[next].x
	var hint := p.hint
	if next>=0 and sim.zones[next].hidden: hint = "Search for the beacon"
	if p.grounded and absf(p.pos.x-sim.home)<148:
		hint = "Lift off   /   W or Up" if not touch else "Drag up to lift off"
	if p.respawn>0: hint = "Rescue crew inbound"
	var ratio := float(p.hull)/p.max_hull
	var color := MINT if ratio>0.45 else RED
	box(0,0,w,78,Color(INK,0.94))
	text_at(22,30,"P%d   /   %s" % [p.id+1,Dustoff.FLEET[p.model][0].to_upper()],19,LIGHT,true)
	for i in p.max_hull: box(22+i*126.0/p.max_hull,42,119.0/p.max_hull-2,10,color if i<p.hull else Color("354251"))
	box(22,58,124,4,Color("354251"))
	box(22,58,p.fuel*1.24,4,GOLD)
	text_at(168,30,"CABIN",15,MUTED,true)
	text_at(168,62,"%d / %d" % [p.load_count,p.seats],25,GOLD,true)
	text_at(264,30,"HOME",15,MUTED,true)
	text_at(264,62,"%d / %d" % [sim.saved,sim.goal],25,MINT,true)
	text_at(362,30,"%d SHIPS" % sim.ships,15,MUTED,true)
	text_at(362,62,"%06d" % sim.points,25,LIGHT,true)
	if w>700:
		text_at(485,30,"FLIGHT   /   %s" % sim.mission.title.to_upper(),17,LIGHT,true)
		text_at(485,58,"STREAK  ×%s     /     %s" % [Dustoff.CHAINS[mini(4,maxi(0,sim.chain-1))],p.damage() if p.damage() else "NOMINAL"],16,color,true)
	var secs := ceili(sim.remaining) if sim.mission.limit else int(t)
	text_at(w-155,51,"%02d:%02d" % [secs/60,secs%60],28,RED if sim.mission.limit and secs<20 else LIGHT,true)
	text_at(w-64,50,"II",28,LIGHT,true,56,HORIZONTAL_ALIGNMENT_CENTER)
	if sim.radio_time>0:
		tag(w*0.5,111,sim.radio,MINT)
	elif sim.mission.mode=="Survival":
		tag(w*0.5,111,"WAVE  %02d" % sim.wave,GOLD)
	elif p.hull<p.max_hull and w<700:
		tag(w*0.5,111,p.damage()+"   /   REPAIR AT HQ",RED)
	var arrow := ">" if x>p.pos.x else "<"
	var dist := int(absf(x-p.pos.x))
	var nav := hint
	if dist>108: nav = "%s    %s   %d m" % [hint,arrow,dist]
	if p.target>=0 and p.target<sim.zones.size():
		var z: Dictionary = sim.zones[p.target]
		var end: int = z.count
		nav = "%s   /   %d waiting" % [hint,z.left]
		box(w*0.5-77,606,154,9,INK)
		box(w*0.5-75,608,150.0*clampf((end-z.left+p.boarding)/maxi(1,end),0,1),5,MINT)
	if p.fuel<20: nav = "LOW FUEL   /   HQ %s  %d m" % [">" if sim.home>p.pos.x else "<",absf(sim.home-p.pos.x)]
	tag(w*0.5,648,nav,GOLD)
	var left := w*0.18
	var span := w*0.64
	box(left-16,667,span+32,35,PANEL)
	box(left,684,span,2,MUTED)
	box(left+sim.home/sim.edge*span-6,678,12,12,MINT)
	for z in sim.zones:
		if z.left:
			var dot := Vector2(left+z.x/sim.edge*span,684)
			if z.hidden:
				draw_arc(dot,9+4*sin(t*5),0,TAU,20,GOLD,2,true)
			else:
				draw_circle(dot,6,GOLD if z.type=="land" else ICE)
	for q in sim.pilots:
		var px: float = left+q.pos.x/sim.edge*span
		poly([px-6,671,px+6,671,px,681],LIGHT if q==pilot else RED)
	if touch:
		for center in [Vector2(88,551),Vector2(w-88,551)]:
			draw_circle(center,61,Color(INK,0.45))
			draw_arc(center,61,0,TAU,48,LIGHT,2,true)
		draw_circle(Vector2(88,551)+p.stick*43,23,Color(LIGHT,0.62))
		text_at(w-125,558,"FIRE",20,LIGHT,true,74,HORIZONTAL_ALIGNMENT_CENTER)
