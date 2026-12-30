extends RefCounted

const THEATERS = ["Operation Dustoff", "Emerald Thunder", "Whiteout", "Island Fury", "First Contact"]
const TERRAIN = ["desert", "jungle", "arctic", "tropical", "alien"]
const WEATHER = ["Sandstorm", "Monsoon", "Blizzard", "Hurricane", "Gravity surge"]
const SIGNALS = [
	"01 / 05    A pulse every eleven seconds. No callsign.",
	"02 / 05    That rhythm is a distress code. One of ours.",
	"03 / 05    The signal predates our first flight by 600 years.",
	"04 / 05    Translation complete. THEY ARE CARRYING OUR LOST.",
	"05 / 05    They heard our first broadcast. Bring them home.",
]
const MODES = ["Campaign", "Arcade", "Survival", "Time Attack", "Daily", "Dispatch", "Ironman", "Free Flight", "Rescue Trials"]
const DESCRIPTIONS = [
	"Five theaters. Twenty-five rescue operations.",
	"Clear all four outposts and bring back 64 people.",
	"Endless waves. Each flight brings a shorter deadline.",
	"Beat the clock. Every second left earns 100 points.",
	"One route and one Kestrel loadout worldwide each UTC day.",
	"Fly a freshly generated rescue route.",
	"One airframe. One chance. No replacements.",
	"Explore without threats, deadlines or fuel limits.",
	"Set down gently on three narrow pads in sequence.",
]
# Callsign, local light, objective, seconds, groups [distance, passengers], briefing.
# Distances are relative to the first home pad. Order also determines special crew.
const ROUTES = [
	["First Light","Sunset","storm",0,[[930,8],[1710,8]],"Two survey teams are waving us in. Get them out before the dust rolls over the ridge."],
	["Broken Arrow","Dawn","beacon",0,[[1380,1],[2020,9]],"A pilot is down beyond the dunes. Follow the pulse and get close to reveal the landing site."],
	["No One Behind","Day","perfect",0,[[860,6],[1620,10],[2550,6]],"A mobile clinic needs a clean evacuation. Losing even one patient ends the mission."],
	["Night Shift","Night","blackout",110,[[1200,12],[2200,12]],"The grid is failing. Use your searchlight and return before the generators run dry."],
	["The Long Way Home","Sunset","divert",140,[[1180,14],[2150,10],[3010,8]],"The front is moving. Expect to divert to the far side of the canyon after your first delivery."],
	["River Teeth","Day","rain",0,[[1070,8],[1820,8],[2320,4]],"Monsoon winds hit hardest above the canopy. Keep low between clearings."],
	["Canopy Zero","Dawn","air",105,[[1320,6],[2020,8]],"A tethered research basket is trapped above the trees. Hold still over the blue marker to winch."],
	["Echo Down","Sunset","crash",0,[[920,8],[2270,6]],"Echo Flight missed a check-in. Watch for smoke and pick up any additional crew."],
	["Signal Fire","Night","beacon",120,[[1590,2],[2340,10],[2930,6]],"Find the missing scouts. Their beacon only resolves at close range."],
	["Flash Flood","Twilight","flood",125,[[960,12],[1810,12],[2700,8]],"Floodwater is rising. Ground rescues will turn into winch lifts when the river breaks."],
	["Thin Ice","Dawn","storm",0,[[1230,10],[2080,10]],"A glacier is moving. A blizzard will cover the return route."],
	["Cold Front","Day","perfect",115,[[920,4],[1750,8],[2460,4]],"Every researcher must make it. Watch for turbulence on the ice shelf."],
	["Polar Night","Night","blackout",135,[[1100,11],[2050,5],[2850,9]],"Find three relay teams in the dark. Base lights are running on battery."],
	["Icefall","Twilight","air",120,[[1580,8],[2330,8],[3100,4]],"Winch the cable car crew out first or pick them up on the return leg."],
	["White Silence","Night","divert",155,[[1200,14],[2260,10],[3390,10]],"The ice runway is cracking. Once you unload, cross the whiteout to the new strip."],
	["Sea Legs","Day","ship",0,[[1010,8],[2110,8]],"Follow the decks as they drift. Hover above each lifeboat to run the winch."],
	["Castaways","Sunset","beacon",105,[[1550,3],[2570,12]],"Locate the missing crew in the swells. Look for the flashing beacon."],
	["Eye Wall","Dawn","rain",135,[[890,8],[1800,8],[2600,8]],"A hurricane is driving the convoy off course. Match its drift and stay clear of the sea."],
	["Lost Squadron","Twilight","crash",135,[[1170,12],[2480,10]],"An escort is losing altitude. Find the crew before the weather closes in."],
	["Last Ferry","Night","sink",120,[[1110,10],[1990,10],[2820,12]],"Three ferries are taking on water. Rescue everyone before the decks disappear."],
	["Strange Attractor","Twilight","storm",0,[[1260,8],[2410,8]],"The canyon bends gravity. Counter the vertical pull during a surge."],
	["Second Sun","Day","air",125,[[1170,8],[2310,8],[3000,6]],"A survey capsule is hanging in midair. Approach from above and stabilize."],
	["Numbers Station","Night","beacon",140,[[1630,4],[2520,12],[3240,6]],"The coded signal is coming from a human beacon. Find its source."],
	["Event Horizon","Sunset","perfect",155,[[960,8],[1780,8],[2500,8],[3260,8]],"The visitors are watching. Get all four teams back alive."],
	["Bring Them Home","Night","contact",200,[[1150,12],[1980,12],[2700,12],[3520,12]],"The visitors have found our lost flight. Reach their craft and winch the last crew home."],
]

static func mission(mode: String, index: int, route_seed: int) -> Dictionary:
	var row: Array = ROUTES[index]
	var m := {"mode":mode, "id":index, "title":row[0], "light":row[1], "event":row[2],
		"limit":row[3], "groups":row[4].duplicate(true), "brief":row[5],
		"region":floori(index / 5.0), "seed":route_seed, "key":"%s-%d" % [mode,index]}
	if mode == "Campaign":
		m.seed = 8100 + index
		return m
	m.title = mode
	m.brief = DESCRIPTIONS[MODES.find(mode)]
	m.key = mode
	m.limit = 0
	m.event = "clear"
	m.groups = [[960,8],[1780,8],[2550,8]]
	m.light = "Sunset"
	m.seed = 42
	m.region = 0
	match mode:
		"Daily","Dispatch":
			var rng := RandomNumberGenerator.new()
			rng.seed = route_seed
			m.seed = route_seed
			m.region = rng.randi_range(0,4)
			m.light = ["Night","Twilight","Day","Dawn"][rng.randi_range(0,3)]
			m.event = ["air","beacon","crash","storm","divert"][rng.randi_range(0,4)]
			m.groups = []
			var at := 200
			for i in rng.randi_range(2,4):
				at += rng.randi_range(610,860)
				m.groups.append([at,rng.randi_range(5,12)])
			m.title = "%s  /  %s" % [mode, route_seed]
			if mode == "Daily":
				m.key = m.title
		"Arcade": m.groups = [[900,16],[1630,16],[2390,16],[3120,16]]
		"Survival":
			m.groups = [[1480,8]]
			m.limit = 54
		"Time Attack": m.limit = 75
		"Ironman":
			m.region = 2
			m.event = "storm"
		"Free Flight": m.region = floori(index / 5.0)
		"Rescue Trials": m.groups = [[940,1],[1650,1],[2420,1]]
	return m
