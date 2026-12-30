extends Control

const INK = Color("0a1926")
const PANEL = Color("0c1c29ef")
const LIGHT = Color("fff4dd")
const GOLD = Color("ffbd51")
const MINT = Color("6fead0")
const RED = Color("ff6051")
const ICE = Color("94dbff")
const MUTED = Color("adc4cf")
const TITLE = preload("res://assets/fonts/NotoSans-CondensedBlack.ttf")
const Dispatch = preload("res://src/dustoff/Dispatch.gd")

func text_at(x: float, y: float, label: String, px := 20, color := LIGHT, bold := false, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(TITLE if bold else ThemeDB.fallback_font,Vector2(x,y),label,align,width,px,color)

func box(x: float,y: float,w: float,h: float,color := PANEL) -> void:
	draw_rect(Rect2(x,y,w,h),color)

func line(a: Vector2,b: Vector2,color: Color,weight := 2.0) -> void:
	draw_line(a,b,color,weight,true)

func poly(coords: Array,col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(0,coords.size(),2):
		pts.append(Vector2(coords[i],coords[i+1]))
	draw_colored_polygon(pts,col)
	pts.append(pts[0])
	draw_polyline(pts,col,0.8,true)

func glow(at: Vector2, radius: float, color: Color) -> void:
	for i in 6:
		draw_circle(at,radius*(1-i*0.16),Color(color,0.045+i*0.025))
	draw_circle(at,radius*0.12,color)

func sprite(path: String, at: Vector2, height: float, tint := Color.WHITE) -> void:
	var tex := GameState.modern_tex(path+".png")
	var src := Rect2(GameState.used_rect(tex))
	var size_px := src.size*(height/maxf(1,src.size.y))
	draw_texture_rect_region(tex,Rect2(at-Vector2(size_px.x*0.5,height),size_px),src,tint)

func scene_color(light: String) -> Color:
	match light:
		"Night": return Color("47547e")
		"Twilight": return Color("9775ac")
		"Dawn": return Color("ffcfbc")
		"Day": return Color(1.11,1.12,1.18)
	return Color.WHITE

func panorama(biome: String,light: String,t: float,camera := 0.0) -> void:
	var tint := scene_color(light)
	var tex := GameState.modern_tex("biome_"+biome+"/backdrop.png")
	var x := fposmod(camera*0.24,2760)
	for i in 3:
		var start := i*1380-x
		if start>1280 or start < -1380: continue
		draw_texture_rect(tex,Rect2(start,0,-1381 if i%2 else 1381,726),false,tint)
	if light in ["Night","Twilight"]:
		for i in 100:
			draw_circle(Vector2(fposmod(i*349-camera*0.1,1280),i*i%235),1.2,Color(1,1,1,0.45+0.31*sin(i+t)))
	for i in 6:
		var cx := fposmod(i*341-t*7-camera*0.35,1710)-190
		var cy := 84+i*37
		poly([cx-155,cy,cx-20,cy-5,cx+45,cy-4,cx+125,cy],Color(LIGHT,0.08))

func rotor(at: Vector2,scale_factor: float,t: float) -> void:
	var dx := scale_factor*cos(t*37)
	for i in 4:
		var span := cos(t*37-i*0.32)*scale_factor
		line(at-Vector2(span,0),at+Vector2(span,0),Color(INK,0.12),4)
	line(at-Vector2(dx,0),at+Vector2(dx,0),INK,2.6)
	for side in [-1,1]:
		line(at+Vector2(dx*side*0.87,0),at+Vector2(dx*side,0),GOLD,2)

# Local coordinates have the skids at y=0 and the rotor hub at (4,-69).
func aircraft(at: Vector2, model: int, t: float, factor: float, direction := 1, tilt := 0.0, boarded := 0) -> void:
	draw_set_transform(at,tilt,Vector2(direction*factor,factor))
	var body: Color = Dustoff.PAINT[Dustoff.paint]
	var stripe: Color = [Color("ef4228"),Color("fa6331"),Color("145060"),Color("614bb4"),Color("087495"),Color("9327ff")][model]
	if model==3: body = body*Color("7780a8")
	var shade := body*Color("8396ab")
	var glass := Color("102439")
	var heavy := model in [2,4]
	var back := -62 if heavy else (-28 if model==1 else -40)
	var tail := -114 if heavy else -102
	var nose := 79 if model in [1,3,5] else 69
	# Tail boom, fin, rudder and driven tail rotor
	poly([back,-26,tail,-44,tail-8,-63,tail+3,-63,tail+19,-48,back,-46],shade)
	poly([back,-34,tail,-45,tail-8,-63,tail+3,-63,tail+19,-48,back,-46],body)
	poly([tail+27,-40,tail,-44,tail-8,-63,tail+3,-63,tail+19,-48],stripe)
	poly([tail,-46,tail+8,-45,tail+4,-28,tail-2,-29],stripe.darkened(0.3))
	var hub := Vector2(tail+3,-47)
	draw_arc(hub,12,0,TAU,32,body,2,true)
	draw_circle(hub,10,glass)
	for i in 5:
		line(hub,hub+Vector2.from_angle(t*31+i*TAU/5)*9,shade,1.8)
	draw_circle(hub,2,body)
	# Landing gear and engine housing
	for x in [-19,32]:
		line(Vector2(x,-17),Vector2(x-4,-2),glass,3.0)
		line(Vector2(x+7,-17),Vector2(x+4,-2),shade,2.0)
	if model==4:
		poly([-54,-8,58,-9,52,-1,-49,0],stripe)
		box(-42,-8,86,2,body)
	elif model==2:
		for x in [-37,38]:
			draw_circle(Vector2(x,-6),6,INK)
			draw_circle(Vector2(x,-6),2,shade)
	else:
		line(Vector2(-39,-2),Vector2(51,-2),glass,3)
		line(Vector2(51,-2),Vector2(57,-6),glass,3)
		line(Vector2(-36,-3),Vector2(49,-3),body,1)
	box(1,-69,6,19,glass)
	box(3,-68,2,14,shade)
	poly([back-4,-48,back-8,-57,-5,-59,18,-50],glass)
	poly([back,-51,back+12,-61,8,-61,26,-52,20,-46],stripe)
	for i in 5:
		line(Vector2(back+12+i*3,-58),Vector2(back+10+i*3,-54),glass,1.5)
	poly([back-9,-36,back,-51,31,-53,46,-49,nose,-28,nose-2,-19,54,-13,-16,-12,back,-21],shade)
	poly([back-9,-36,back,-51,31,-53,46,-49,nose,-28,57,-20,-21,-20,back,-25],body)
	poly([back-8,-36,back,-50,back+17,-51,back+2,-27,46,-26,64,-22,55,-18,-23,-18,back,-23],stripe)
	poly([24,-50,34,-50,45,-47,nose-2,-28,54,-26,27,-28],glass)
	poly([40,-47,45,-46,nose-5,-29,58,-30],Color("337396"))
	poly([28,-47,35,-47,44,-34,30,-38],Color("4585a1"))
	line(Vector2(43,-48),Vector2(nose-5,-30),Color("fff1cb"),1.6)
	poly([nose-17,-25,nose,-28,nose-1,-22,nose-6,-19],glass)
	for i in (4 if heavy else (1 if model==1 else 2)):
		var x := 6-i*15
		box(x,-46,12,15,glass)
		poly([x+1,-45,x+11,-45,x+11,-42,x+1,-38],Color("376881"))
		if boarded>i:
			draw_circle(Vector2(x+6,-36),3,GOLD)
			box(x+2,-33,8,2,GOLD)
	box(21,-48,1,27,shade)
	box(13,-28,6,1,glass)
	line(Vector2(back+1,-51),Vector2(30,-53),LIGHT,1.4)
	if model==5:
		poly([-32,-26,23,-26,4,-18,-44,-15],stripe)
		line(Vector2(-38,-17),Vector2(9,-23),ICE,2)
	match Dustoff.mark:
		1:
			box(-3,-26,9,3,LIGHT)
			box(0,-29,3,9,LIGHT)
		2: poly([-5,-26,4,-29,0,-25,6,-25,-5,-20,0,-24],GOLD)
		3:
			for i in 5:
				line(Vector2(0,-25),Vector2(0,-25)+Vector2.from_angle(i*TAU/5-1.57)*5,LIGHT,2)
	if model==2:
		box(-51,-68,5,13,glass)
		rotor(Vector2(-49,-68),63,t+0.3)
		rotor(Vector2(4,-72),90,t)
	else:
		rotor(Vector2(4,-69),104,t)
	draw_circle(Vector2(4,-69),3,shade)
	if fmod(t,1.2)<0.22: glow(Vector2(tail-6,-63),12,RED)
	glow(Vector2(nose-9,-21),6,LIGHT)
	draw_set_transform_matrix(Transform2D.IDENTITY)
