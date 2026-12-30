extends Node

const Dispatch = preload("res://src/dustoff/Dispatch.gd")
const HUB = "res://src/dustoff/Hub.tscn"
const FLIGHT = "res://src/dustoff/Flight.tscn"
const SAVE = "user://dustoff.cfg"
# Cabin, cruise speed, hull, lift, sound pitch, campaign clears needed
const FLEET = [
	["Kestrel",16,390,5,252,1.0,0,"Balanced rescue helicopter"],
	["Hornet",8,520,3,325,1.22,0,"Sprint between small teams"],
	["Mammoth",32,315,8,212,0.79,0,"Heavy lift and reinforced hull"],
	["Phantom",12,460,5,285,1.1,5,"Night vision and fast climbs"],
	["Pelican",20,365,6,245,0.9,10,"Amphibious with a fast winch"],
	["Prototype X",16,490,6,310,1.32,20,"Stabilized against gravity surges"],
]
const COLORS = ["Rescue white","Coast gold","Glacier blue","Signal violet"]
const PAINT = [Color.WHITE,Color("ffc266"),Color("76defb"),Color("df9cff")]
const MARKS = ["Clean","Cross","Lightning","Star"]
const GEAR = ["Standard","Armor  +2 hull","Rapid hoist","Stabilizer"]
const ROLES = ["Medic","Engineer","Intel","Pilot","Scientist","Journalist"]
const PERKS = ["Hull +1","Fuel restored","Patrols jammed","Speed boost","Storm shield","Press bonus"]
const CHAINS = [1.0,1.5,2.0,3.0,5.0]
const MEDALS = ["First delivery","Full cabin","Without a scratch","No one behind","Close call","Five in a row","Saved 64","Wingmates","First contact","Archivist"]

var cleared := 0
var rescued := 0
var aircraft := 0
var paint := 0
var mark := 0
var gear := 0
var music := true
var shake := true
var touch := false
var medals := []
var patches := []
var mastery := [0,0,0,0,0,0]
var boards := {}
var logbook := []
var mission := {}
var report := {}
var coop := false
var save_error := false

func _ready() -> void:
	restore()

func restore(path := SAVE) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for key in ["rescued","cleared","aircraft","gear","mark","paint","music","shake","touch"]:
		var value = cfg.get_value("pilot",key,get(key))
		if typeof(value) == typeof(get(key)):
			set(key,value)
	cleared = clampi(cleared,0,25)
	rescued = maxi(0,rescued)
	for key in ["medals","patches","mastery","boards","logbook"]:
		var raw = cfg.get_value("pilot",key,"null")
		if not raw is String: continue
		var data = JSON.parse_string(raw)
		if typeof(data) != typeof(get(key)):
			continue
		match key:
			"medals","patches":
				var list := []
				for item in data:
					if typeof(item) == TYPE_FLOAT and int(item) >= 0 and int(item) < (25 if key == "patches" else MEDALS.size()) and not list.has(int(item)):
						list.append(int(item))
				set(key,list)
			"mastery":
				for i in mini(6,data.size()):
					if typeof(data[i]) == TYPE_FLOAT:
						mastery[i] = maxi(0,int(data[i]))
			"boards":
				boards = {}
				for board in data:
					if data[board] is Array:
						boards[board] = data[board].filter(func(n): return typeof(n) == TYPE_FLOAT and n >= 0).map(func(n): return int(n)).slice(0,5)
			"logbook": logbook = data.filter(func(s): return s is String).slice(0,20)
	if aircraft < 0 or aircraft >= FLEET.size() or cleared < FLEET[aircraft][6]:
		aircraft = 0
	gear = clampi(gear,0,gear_count()-1)
	paint = clampi(paint,0,paint_count()-1)
	mark = clampi(mark,0,mark_count()-1)

func save(path := SAVE) -> void:
	var cfg := ConfigFile.new()
	for key in ["rescued","cleared","aircraft","gear","mark","paint","music","shake","touch"]:
		cfg.set_value("pilot",key,get(key))
	for key in ["medals","patches","mastery","boards","logbook"]:
		cfg.set_value("pilot",key,JSON.stringify(get(key)))
	save_error = cfg.save(path) != OK
	if save_error:
		push_warning("Dustoff profile could not be written")

func gear_count() -> int:
	return mini(4,1 + floori(cleared/2.0))

func paint_count() -> int:
	return (4 if patches.size() >= 5 else (3 if rescued >= 64 else 2))

func mark_count() -> int:
	return mini(4,1 + floori(mastery[aircraft]/12.0))

func prepare(mode: String, index: int) -> void:
	var route_seed := Time.get_date_string_from_system(true).replace("-","").to_int() if mode == "Daily" else int(randi() % 90000) + 10000
	mission = Dispatch.mission(mode,index,route_seed)
	if coop:
		mission.key += " DUO"

func record(stats: Dictionary, path := SAVE) -> void:
	report = stats
	report.awards = []
	report.best = false
	if mission.mode == "Free Flight":
		return
	var craft: int = 0 if mission.mode == "Daily" else aircraft
	rescued += stats.saved
	mastery[craft] += stats.saved
	if mission.mode == "Campaign" and stats.won and mission.id<=cleared:
		cleared = maxi(cleared,mission.id+1)
		if stats.patch and not patches.has(mission.id):
			patches.append(mission.id)
			report.awards.append("Patch %02d" % (mission.id+1))
	var earned := [stats.saved>0,stats.full,stats.won and stats.hits==0,stats.won and stats.lost==0,
		stats.near,stats.streak>=5,stats.saved>=64,coop and stats.won,cleared==25,patches.size()>=5]
	for i in earned.size():
		if earned[i] and not medals.has(i):
			medals.append(i)
			report.awards.append(MEDALS[i])
	var scores: Array = boards.get(mission.key,[])
	report.best = scores.is_empty() or stats.points > scores[0]
	scores.append(stats.points)
	scores.sort()
	scores.reverse()
	boards[mission.key] = scores.slice(0,5)
	logbook.push_front("%s    %s    /    %s    /    %d home    /    %d pts" % [stats.rank,mission.title,FLEET[craft][0],stats.saved,stats.points])
	logbook.resize(mini(20,logbook.size()))
	save(path)
