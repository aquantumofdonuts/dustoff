extends RefCounted

const Pilot = preload("res://src/dustoff/Pilot.gd")
const Dispatch = preload("res://src/dustoff/Dispatch.gd")
const FLOOR_Y = 590.0
const START = 300.0
const ROLES = Dustoff.ROLES
var mission: Dictionary
var pilots: Array[Pilot] = []
var zones := []
var patrols := []
var rounds := []
var effects := []
var rng := RandomNumberGenerator.new()
var home := START
var edge := 0.0
var duration := 0.0
var remaining := 0.0
var weather := 0.0
var flash := 0.0
var blackout := false
var crashed := false
var patch := false
var patch_x := 0.0
var jammer := 0.0
var radio := ""
var radio_time := 0.0
var points := 0
var goal := 0
var saved := 0
var lost := 0
var hits := 0
var ships := 3
var chain := 0
var streak := 0
var full := false
var closest := INF
var wave := 1
var done := false
var won := false
var ending := ""
var free := false
var trials := false
var sea := false
var biome: String
var night := false
var distress_time := 0.0
var distress_x := 0.0
var storm_time := 0.0
var lightning := 0.0
var delivered_at := -99.0

func _init(order: Dictionary, duo: bool, craft: int, kit: int) -> void:
	mission = order
	rng.seed = order.seed
	remaining = order.limit
	free = order.mode == "Free Flight"
	trials = order.mode == "Rescue Trials"
	sea = order.region == 3
	night = order.light in ["Night","Twilight"]
	biome = Dispatch.TERRAIN[order.region]
	ships = 1 if order.mode == "Ironman" else 3
	storm_time = 8.0 if order.event == "storm" else rng.randf_range(14,25)
	distress_time = 8.0 if order.event == "crash" else 13.0
	distress_x = START + 1650 if order.event == "crash" else START + 4200
	if order.event in ["crash","contact"]:
		goal += 4
	for group in order.groups:
		var type := "ship" if sea else "land"
		if order.event == "air" and zones.is_empty():
			type = "air"
		add_zone(START + group[0],group[1],type)
	edge = maxf(zones.back().x,distress_x if order.event == "contact" else 0.0) + 750
	patch_x = edge - 150
	for i in (2 if duo else 1):
		var p := Pilot.new(i,0 if order.mode == "Daily" else craft,0 if order.mode == "Daily" else kit)
		p.pos = Vector2(home+i*65,FLOOR_Y)
		pilots.append(p)
	if not free and not trials:
		for i in zones.size():
			if order.mode == "Campaign" and order.id == 0 and i == 0:
				continue
			add_patrol(zones[i].x-290,i)
	say("Tower   /   We see you. Bring them home.")

func add_zone(x: float, count: int, type: String) -> void:
	var i := zones.size()
	zones.append({"x":x,"origin":x,"y":FLOOR_Y,"left":count,"count":count,"type":type,
		"hidden":mission.event=="beacon" and i==0,"role":(i+mission.seed)%6,
		"panic":0.0,"injured":count>3})
	goal += count

func add_patrol(x: float, i: int) -> void:
	patrols.append({"pos":Vector2(x,210+90*(i%3)), "origin":x, "phase":rng.randf_range(0,TAU),
		"cool":rng.randf_range(1.5,3.0),"down":0.0,"warning":false})

func say(line: String) -> void:
	radio = line
	radio_time = 4.2

func effect(kind: String, pos: Vector2, life: float, velocity := Vector2.ZERO, label := "") -> void:
	effects.append({"kind":kind,"pos":pos,"time":life,"life":life,"vel":velocity,"label":label})

func burst(pos: Vector2) -> void:
	effect("blast",pos,0.48)
	for i in 15:
		effect("spark",pos,randf_range(0.3,0.9),Vector2(randf_range(-220,220),randf_range(-320,0)))
	AudioManager.play_sfx("explosion")

func award(value: int, label: String, p: Pilot, offset := 0) -> void:
	if free: return
	points += value
	effect("score",p.pos-Vector2(0,112+offset*26),1.7,Vector2(0,-38),"+%d  %s" % [value,label])

func step(dt: float) -> void:
	if done: return
	duration += dt
	radio_time -= dt
	jammer -= dt
	flash = maxf(0,flash-dt*3)
	if mission.limit:
		remaining = maxf(0,remaining-dt)
		if remaining <= 0:
			finish(false,"Ferries submerged" if mission.event=="sink" else "Time expired")
			return
	events(dt)
	for p in pilots:
		fly(p,dt)
		if done: return
	traffic(dt)
	if done: return
	for i in range(effects.size()-1,-1,-1):
		var e: Dictionary = effects[i]
		e.time -= dt
		e.pos += e.vel*dt
		if e.kind == "spark": e.vel.y += 590*dt
		if e.time <= 0: effects.remove_at(i)

func events(dt: float) -> void:
	var event: String = mission.event
	# A brief transmission announces the final contact before the aircraft appears.
	if event=="contact" and duration-dt<6 and duration>=6:
		say("Unknown   /   05  14  20  05  18     /     We hear you.")
		AudioManager.play_sfx("alien_crackle_mid")
	if duration >= storm_time and not free and not trials:
		if weather == 0:
			say("Tower   /   %s approaching. Hold steady." % Dispatch.WEATHER[mission.region])
		weather = minf(1,weather+dt*0.36)
		if event not in ["rain","flood","divert","storm","sink","contact"] and duration > storm_time+10:
			storm_time = duration + rng.randf_range(18,32)
	elif event != "rain":
		weather = maxf(0,weather-dt*0.27)
	else:
		weather = 0.65
	lightning -= dt
	if weather > 0.6 and lightning <= 0:
		lightning = rng.randf_range(5.0,11.0)
		flash = 0.3
		AudioManager.play_sfx("explosion_small")
	if event == "blackout" and duration > 9 and not blackout:
		blackout = true
		say("Tower   /   Grid down. Follow the runway strobes.")
	if event in ["crash","contact"] and duration >= distress_time and not crashed:
		crashed = true
		if event == "crash":
			burst(Vector2(distress_x,FLOOR_Y-35))
			say("Echo   /   We're down! Four aboard. Follow the smoke.")
		else:
			say("Unknown   /   We brought them back. Prepare the winch.")
		goal -= 4 # Already counted in the initial manifest.
		add_zone(distress_x,4,"air" if event=="contact" else ("ship" if sea else "land"))
	for i in zones.size():
		var z: Dictionary = zones[i]
		z.panic = maxf(0,z.panic-dt)
		if event == "flood" and duration >= storm_time and z.type == "land":
			z.type = "ship"
			say("Tower   /   River breached! Winch from the boats.")
		if z.type == "ship":
			z.x = z.origin+sin(duration*0.39+i)*92
			z.y = FLOOR_Y-20+sin(duration*2+i)*5
			if event=="sink": z.y += 28*(1-remaining/mission.limit)
		if z.type == "air":
			z.y = 370 + 21*sin(duration+i)
		if z.hidden:
			for p in pilots:
				if absf(p.pos.x-z.x) < 265:
					z.hidden = false
					say("Beacon   /   Visual contact. We're right below you.")

func fly(p: Pilot, dt: float) -> void:
	if p.respawn > 0:
		p.respawn -= dt
		if p.respawn <= 0:
			p.pos = Vector2(home,FLOOR_Y)
			p.grounded = true
			p.vel = Vector2.ZERO
			p.invulnerable = 3
			repair(p)
		return
	p.shake = maxf(0,p.shake-30*dt)
	p.escort -= dt
	p.shield -= dt
	p.invulnerable -= dt
	p.threat -= dt
	p.fire_cd -= dt
	var wind := weather if p.shield<=0 and p.kit!=3 else 0.0
	if mission.region==1 and p.pos.y>370: wind *= 0.3
	var drift := sin(duration*1.9)*wind*66.0
	if p.hull <= p.max_hull-3: drift += 50*sin(duration*4)
	var climb := p.lift*(0.74 if p.hull<=p.max_hull-2 else 1.0)
	var motion := Vector2(p.stick.x*p.speed*(1.18 if p.escort>0 else 1.0),p.stick.y*climb)
	if not p.grounded or p.stick.y < 0:
		motion.x += drift
		if mission.region==4 and p.model!=5: motion.y += 100*wind*sin(duration*2)
		if p.hull == 1: motion.y += 56
		if p.fuel<=0: motion.y = 145
	else:
		motion.x = 0
	if absf(p.stick.x)>0.1: p.facing = signi(roundi(p.stick.x*10))
	p.vel = p.vel.lerp(motion,1-exp(-dt*(7 if p.model!=2 else 5)))
	p.pos += p.vel*dt
	p.pos.x = clampf(p.pos.x,80,edge)
	p.pos.y = maxf(180,p.pos.y)
	var at_base := absf(p.pos.x-home)<138
	var at_signal: bool = mission.mode=="Campaign" and absf(p.pos.x-patch_x)<80
	var water := sea and not at_base and not at_signal
	if p.pos.y >= FLOOR_Y:
		if not p.grounded:
			p.perfect = absf(p.vel.x)<73 and p.vel.y<130
			p.emergency = p.hull==1 or p.fuel<=0
			p.rumble(0.18)
			AudioManager.play_sfx("landing")
		p.grounded = true
		p.pos.y = FLOOR_Y
		p.vel = Vector2.ZERO
		if water and p.model!=4:
			p.vel.y = -215
			p.pos.y -= 6
			p.grounded = false
			hit(p)
			if done or p.respawn>0: return
	else:
		p.grounded = false
	if not free and not p.grounded:
		var fuel_before := p.fuel
		p.fuel = maxf(0,p.fuel-dt*(1.9 if p.hull<=p.max_hull-4 else 0.48))
		if p.fuel<20 and fuel_before>=20:
			AudioManager.play_sfx("fuel_low")
			say("Tower   /   Low fuel. Return to HQ.")
	if p.grounded and at_base:
		if p.load_count>0: deliver(p)
		elif p.hull < p.max_hull: say("Ground crew   /   Repairs complete.")
		repair(p)
		if done: return
	elif p.grounded and p.fuel<=0:
		# Reserve power allows a controlled landing. Call for a replacement once down.
		p.hull = 1
		hit(p)
		if done or p.respawn>0: return
	elif at_signal and not patch and p.grounded:
		patch = true
		say(Dispatch.SIGNALS[mission.region])
		award(1250,"HIDDEN SIGNAL",p)
	if p.firing and p.fire_cd<=0 and not p.grounded:
		p.fire_cd = 0.18
		rounds.append({"pos":p.pos+Vector2(54*p.facing,-18),"vel":Vector2(p.facing*850,0),"age":0.0,"friend":true})
		AudioManager.play_sfx("bullet_fire")
	boarding(p,dt)
	p.zoom = lerpf(p.zoom,1.09-0.23*minf(1,absf(p.vel.x)/400),dt*2)
	if int(duration*60)%3 == 0:
		if p.pos.y > 430:
			for side in [-1,1]:
				effect("spray" if water else "dust",Vector2(p.pos.x+side*35,FLOOR_Y),0.66,Vector2(side*randf_range(80,235),randf_range(-64,-14)))
		if p.hull < p.max_hull:
			effect("smoke",p.pos-Vector2(22*p.facing,44),0.8,Vector2(-p.vel.x*0.24,-75))

func repair(p: Pilot) -> void:
	p.hull = p.max_hull
	p.fuel = 100

func pad_height(z: Dictionary) -> float:
	return z.y if z.type=="land" else z.y-95.0

func destination(p: Pilot) -> int:
	if p.load_count>=p.seats: return -1
	var best := INF
	var next := -1
	for i in zones.size():
		var z: Dictionary = zones[i]
		if z.left<=0: continue
		var dist := absf(z.x-p.pos.x)
		if dist<best:
			best = dist
			next = i
		if trials: break
	if p.load_count>0 and absf(p.pos.x-home)<best: return -1
	return next

func boarding(p: Pilot, dt: float) -> void:
	var i := destination(p)
	var z: Dictionary = zones[i] if i>=0 else {}
	var prev := p.target
	p.target = -1
	p.hint = "Fly to a beacon"
	if i<0:
		p.hint = "Land at HQ" if p.load_count else ("Explore  /  Pause to exit" if free else "Await crew")
	elif absf(p.pos.x-z.x)<(39 if trials else 103) and not z.hidden:
		if z.type == "land":
			p.hint = "Land by the beacon"
			if trials: p.hint = "Touch down gently"
			if p.grounded and (not trials or p.perfect): p.target = i
		else:
			p.hint = "Hover in the blue ring"
			if absf(p.pos.y-pad_height(z))<48 and p.vel.length()<130 or (p.model==4 and p.grounded and z.type=="ship"):
				p.target = i
	if p.target!=prev: p.boarding = 0
	if p.target < 0: return
	var injured: bool = z.injured and z.left==2
	var rate := 0.27 if z.type=="land" else 0.46
	if p.kit==2 or (p.model==4 and z.type=="ship"): rate *= 0.63
	if injured: rate *= 1.85
	p.hint = "Helping injured" if injured else ("Boarding" if z.type=="land" else "Winching")
	p.boarding += dt/rate
	if p.boarding<1: return
	p.boarding = 0
	if z.left==z.count:
		perk(z.role,p)
	z.left -= 1
	p.load_count += 1
	AudioManager.play_sfx("hostage_board")
	if z.left==0 and not free:
		award(1500,"SITE CLEAR",p)
		for other in pilots:
			if other.target==i: other.target = -1
	if p.load_count>=p.seats:
		say("Cabin   /   Full load. Return to HQ.")

func perk(role: int, p: Pilot) -> void:
	match role:
		0: p.hull = mini(p.hull+1,p.max_hull)
		1: p.fuel = 100
		2: jammer = 12
		3: p.escort = 18
		4: p.shield = 20
		5: award(500,"PRESS",p,1)
	say("%s   /   %s" % [ROLES[role],Dustoff.PERKS[role]])

func deliver(p: Pilot) -> void:
	delivered_at = duration
	saved += p.load_count
	chain += 1
	streak = maxi(streak,chain)
	var factor: float = Dustoff.CHAINS[mini(4,chain-1)]
	award(roundi(p.load_count*100*factor),"%d HOME  ×%s" % [p.load_count,factor],p)
	if p.load_count==p.seats:
		award(1000,"FULL CABIN",p,1)
		full = true
	if p.perfect: award(250,"SOFT LANDING",p,2)
	if p.threat>0: award(500,"UNDER FIRE",p,3)
	if p.emergency: award(750,"EMERGENCY",p,4)
	p.load_count = 0
	AudioManager.play_sfx("hostage_rescued")
	say("Tower   /   %d home. Great work, pilot." % saved)
	if mission.event=="divert" and home==START and saved+lost<goal:
		burst(Vector2(home,FLOOR_Y-45))
		home = edge-330
		say("Mayday   /   HQ lost. Divert to the east runway!")
	if saved+lost>=goal:
		if mission.mode=="Survival":
			wave += 1
			remaining = maxf(25,54-wave*2)
			zones.clear()
			add_zone(START+rng.randi_range(920,2080),mini(16,6+wave),"land")
			if patrols.size()<7: add_patrol(zones.back().x-280,wave)
			say("Tower   /   Wave %d inbound." % wave)
		elif not free:
			var success: bool = saved>0 and (mission.mode!="Arcade" or saved==64)
			finish(success,"Operation complete" if success else "Rescue incomplete")

func hit(p: Pilot) -> void:
	if free or p.invulnerable>0 or (p.grounded and absf(p.pos.x-home)<138): return
	p.hull -= 1
	hits += 1
	chain = maxi(0,chain-1)
	p.invulnerable = 1.6
	p.shake = 10
	p.rumble(0.85)
	AudioManager.play_sfx("bullet_impact")
	for z in zones:
		if absf(z.x-p.pos.x)<360: z.panic = 2
	if p.hull>0:
		say("Cabin   /   %s damage. HQ can repair us." % p.damage().capitalize())
		return
	burst(p.pos)
	lost += p.load_count
	p.load_count = 0
	p.target = -1
	ships -= 1
	chain = 0
	p.respawn = 2.2
	if ships<=0 or (lost>0 and (mission.event=="perfect" or mission.mode=="Arcade")) or saved+lost>=goal:
		finish(false,"Aircraft lost")
	else:
		say("Tower   /   Replacement inbound. %d aircraft left." % ships)

func traffic(dt: float) -> void:
	for drone in patrols:
		drone.down -= dt
		if drone.down>0: continue
		drone.pos.x = drone.origin+sin(duration*0.83+drone.phase)*243
		drone.pos.y += cos(duration+drone.phase)*dt*62
		drone.cool -= dt
		if jammer>0: continue
		for p in pilots:
			if p.respawn>0 or absf(p.pos.x-drone.pos.x)>470 or absf(p.pos.x-home)<152: continue
			if drone.cool<0.75:
				p.threat = 3
				if not drone.warning:
					drone.warning = true
					AudioManager.play_sfx("fire_telegraph")
			if drone.cool<=0:
				var velocity: Vector2 = drone.pos.direction_to(p.pos-Vector2(0,22))*(215+mission.region*19+mini(wave,10)*4)
				rounds.append({"pos":drone.pos,"vel":velocity,"age":0.0,"friend":false,"near":false})
				drone.cool = rng.randf_range(2.7,4.1)-mission.region*0.22
				drone.warning = false
			break
	for i in range(rounds.size()-1,-1,-1):
		var r: Dictionary = rounds[i]
		r.pos += r.vel*dt
		r.age += dt
		if r.friend:
			for drone in patrols:
				if drone.down<=0 and drone.pos.distance_to(r.pos)<40:
					drone.down = 14
					drone.cool = 3
					drone.warning = false
					burst(drone.pos)
					r.age = 10
					break
		else:
			for p in pilots:
				if p.respawn>0: continue
				var gap: Vector2 = r.pos-p.pos+Vector2(0,22)
				if gap.length()<32:
					hit(p)
					r.age = 10
					break
				if not r.near and gap.length()<64 and gap.dot(r.vel)>0:
					closest = minf(closest,gap.length()-32)
					award(100,"NEAR MISS",p)
					r.near = true
		if r.age>4 or r.pos.y>FLOOR_Y: rounds.remove_at(i)
		if done: return

func finish(success: bool, reason: String) -> void:
	done = true
	won = success
	ending = reason
	if won:
		if hits==0: points += 2000
		if lost==0: points += 5000
		if saved>=64: points += 10000
		if mission.mode=="Time Attack": points += int(remaining)*100

func results() -> Dictionary:
	var rank := "F"
	if won:
		rank = "C" if lost else ("B" if hits>=4 else ("A" if hits else "S"))
		if not hits and not lost and (patch or full or streak>=3): rank = "S+"
	elif mission.mode=="Survival" and saved>0:
		rank = ["C","B","A","S","S+"][mini(4,wave-1)]
	return {"won":won,"reason":ending,"saved":saved,"lost":lost,"hits":hits,"points":points,
		"rank":rank,"streak":streak,"time":int(duration),"near":closest<INF,
		"gap":int(closest) if closest<INF else -1,"full":full,"patch":patch,"wave":wave}
