extends Node
## Autoload "Save": money, bikes, progress, grudges and settings.
## Stored as versioned JSON in user://. Writes go to a temporary file which is then renamed over the
## real one, and the previous good save is kept as a backup.

signal changed
signal settings_changed(settings: Dictionary)

const VERSION := 1
const VENUES: Array[String] = ["saltpan", "cutter", "pinehollow", "gullcoast", "ironside"]
const TIERS := 3
const QUALIFY_PLACE := 4
const START_CASH := 1450

const WIN_PRIZE: Array[int] = [1000, 2500, 5000]      ## by tier 1..3
const PLACE_SHARE: Array[float] = [1.0, 0.7, 0.5, 0.35]
const ALSO_RAN_SHARE := 0.1                           ## fifth and below
const BONUS_SHARE := 0.25                              ## most that fights and close passes can add, of the win prize
const FINES: Array[int] = [200, 500, 1000]
const REPAIR_PRICE_SHARE := 0.05                      ## full damage, as a share of the bike's price
const REPAIR_CAP := 0.25                              ## never more than this share of the winnings
const TIER_LENGTH_KM: Array[int] = [5, 7, 9]

const DEFAULT_SETTINGS := {
	"master": 0.9, "sfx": 0.9, "engine": 0.8, "music": 0.7,
	"fullscreen": true, "camera_shake": 1.0, "difficulty": "normal", "steering_help": "low",
	"graphics": "high", "render_scale": 1.0, "motion_blur": 0.5,
	"vibration": true,
	"frame_rate": "vsync", "dynamic_scale": false, "perf_overlay": false,
}
## Allowed values for the settings that are words.
const CHOICES := {
	"difficulty": ["easy", "normal", "hard"],
	"steering_help": ["off", "low", "high"],
	"graphics": ["medium", "high", "ultra"],
	"frame_rate": ["vsync", "60", "120", "uncapped"],
}

## Riders of saves from before 6.4, and what they are called now.
const OLD_RIDERS := {
	"Dutch Marrow": "Lorry Mani",
	"Sister Voltage": "Current Kala",
	"Pike Odom": "Soda Kathir",
	"Lacey Quill": "Nila Vaani",
	"Big Tamsin": "Periya Ponni",
	"Hollis Crane": "Kanakku Master",
	"Juno Rask": "Idi Yazhini",
}

var path := "user://knuckle_mile_save.json"
var cash: int = START_CASH
var owned: Array[String] = [Bikes.STARTER]
var current_bike: String = Bikes.STARTER
var tier: int = 1                      ## highest open tier, 1..3
var results: Dictionary = {}           ## results["1"]["saltpan"] = {"place": int, "time": float}
var grudges: Dictionary = {}           ## rival name -> 0..1
var settings: Dictionary = DEFAULT_SETTINGS.duplicate()
var races: int = 0                     ## races finished, however they ended
var _fullscreen_applied := -1
var load_note := ""                    ## set when a damaged save had to be recovered or replaced


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":   # tests without a window never see the player's save
		path = "user://headless_save.json"
	load_game()
	apply_settings.call_deferred()


# --- Bikes and money -------------------------------------------------------------------------

## Full stats dictionary for the bike the player rides now.
func bike() -> Dictionary:
	return Bikes.by_id(current_bike)


func owns(id: String) -> bool:
	return owned.has(id)


## What a bike costs now, with or without the current bike in part exchange.
func buy_cost(id: String, trade_in: bool) -> int:
	return Bikes.price(id) - (Bikes.resale(current_bike) if trade_in else 0)


func can_buy(id: String, trade_in: bool = false) -> bool:
	return Bikes.has(id) and not owns(id) and cash >= buy_cost(id, trade_in)


## Buys a bike and makes it the current one. The new bike arrives in the same step the old one
## leaves, so there is never a moment without a bike.
func buy(id: String, trade_in: bool = false) -> bool:
	if not can_buy(id, trade_in):
		return false
	cash -= buy_cost(id, trade_in)
	if trade_in:
		owned.erase(current_bike)
	owned.append(id)
	current_bike = id
	_commit()
	return true


## Sells a spare. The bike being ridden cannot be sold.
func sell(id: String) -> bool:
	if not owns(id) or id == current_bike:
		return false
	owned.erase(id)
	cash += Bikes.resale(id)
	_commit()
	return true


func ride(id: String) -> bool:
	if not owns(id):
		return false
	current_bike = id
	_commit()
	return true


## Prize money for a clean finish.
func prize_for(race_tier: int, place: int) -> int:
	var win := WIN_PRIZE[clampi(race_tier, 1, TIERS) - 1]
	if place < 1:
		return 0
	return int(round(win * (PLACE_SHARE[place - 1] if place <= QUALIFY_PLACE else ALSO_RAN_SHARE)))


## Most a race can pay for takedowns and close passes together.
func bonus_cap(race_tier: int) -> int:
	return int(WIN_PRIZE[clampi(race_tier, 1, TIERS) - 1] * BONUS_SHARE)


func fine_for(race_tier: int) -> int:
	return FINES[clampi(race_tier, 1, TIERS) - 1]


## Repair bill. A race with no winnings is capped as if it had paid third place.
func repair_cost(race_tier: int, bike_health: float, prize: int) -> int:
	var damage := 1.0 - clampf(bike_health, 0.0, 100.0) / 100.0
	var bill := damage * REPAIR_PRICE_SHARE * Bikes.price(current_bike)
	var basis := prize if prize > 0 else prize_for(race_tier, 3)
	return int(floor(minf(bill, REPAIR_CAP * basis)))


## Whole repair at a fuel station in free roam: the same share of the bike's price, without a cap.
func service_price(bike_health: float) -> int:
	return ceili((1.0 - clampf(bike_health, 0.0, 100.0) / 100.0) * REPAIR_PRICE_SHARE * Bikes.price(current_bike))


## Pays for something on the road. Never more than there is.
func spend(amount: int) -> int:
	var paid := clampi(amount, 0, cash)
	if paid > 0:
		cash -= paid
		_commit()
	return paid


## Call once when a race ends. Pays the prize, takes the fine and repairs, records the place, opens
## tiers and saves. result: {place, time, busted, wrecked, bike_health,
## bonus, takedowns, passes}, the last three optional. Returns the ledger that the
## results screen shows. A player who cannot cover the bills has the rest written off.
func settle_race(venue_id: String, race_tier: int, result: Dictionary) -> Dictionary:
	race_tier = clampi(race_tier, 1, TIERS)
	var busted := bool(result.get("busted", false))
	var wrecked := bool(result.get("wrecked", false))
	var place := int(result.get("place", 8))
	var time := float(result.get("time", 0.0))
	var clean := not busted and not wrecked
	var qualified := clean and place >= 1 and place <= QUALIFY_PLACE
	var health := 0.0 if wrecked else float(result.get("bike_health", 70.0))
	var before := cash
	var prize := prize_for(race_tier, place) if clean else 0
	var bonus := clampi(int(result.get("bonus", 0)), 0, bonus_cap(race_tier)) if clean else 0
	var fine := fine_for(race_tier) if busted else 0
	var repairs := repair_cost(race_tier, health, prize)
	var owed := fine + repairs
	var waived := maxi(0, owed - (before + prize + bonus))
	cash = maxi(0, before + prize + bonus - owed)
	races += 1

	var old := result_for(venue_id, race_tier)
	var old_place := int(old.get("place", 0))
	var best_place := qualified and (old_place == 0 or place < old_place)
	var old_time := float(old.get("time", 0.0))
	var best_time := qualified and time > 0.0 and (old_time <= 0.0 or time < old_time)
	var had_finished := tier_complete(race_tier)
	if qualified and VENUES.has(venue_id):
		var key := str(race_tier)
		if not results.has(key):
			results[key] = {}
		results[key][venue_id] = {
			"place": place if best_place else old_place,
			"time": time if best_time else old_time,
		}
	var completed := not had_finished and tier_complete(race_tier)
	var opened := 0
	if completed and race_tier < TIERS and tier < race_tier + 1:
		tier = race_tier + 1
		opened = tier
	_commit()
	return {
		"venue": venue_id, "tier": race_tier, "place": place, "time": time, "busted": busted,
		"wrecked": wrecked, "qualified": qualified, "prize": prize, "bonus": bonus,
		"takedowns": int(result.get("takedowns", 0)), "passes": int(result.get("passes", 0)), "fine": fine, "repairs": repairs,
		"waived": waived, "net": cash - before, "cash_before": before, "cash_after": cash,
		"best_place": best_place, "best_time": best_time, "tier_opened": opened,
		"champion": completed and race_tier == TIERS,
	}


# --- Progress --------------------------------------------------------------------------------

func result_for(venue_id: String, race_tier: int) -> Dictionary:
	var by_tier: Variant = results.get(str(race_tier), {})
	if by_tier is Dictionary and (by_tier as Dictionary).get(venue_id) is Dictionary:
		return by_tier[venue_id]
	return {}


## Best qualifying place at a venue, or 0 if not yet qualified there.
func place_at(venue_id: String, race_tier: int) -> int:
	return int(result_for(venue_id, race_tier).get("place", 0))


func qualified_count(race_tier: int) -> int:
	var n := 0
	for v in VENUES:
		if place_at(v, race_tier) > 0:
			n += 1
	return n


func tier_complete(race_tier: int) -> bool:
	return qualified_count(race_tier) == VENUES.size()


func tier_open(race_tier: int) -> bool:
	return race_tier >= 1 and race_tier <= tier


func has_progress() -> bool:
	return races > 0 or owned.size() > 1 or current_bike != Bikes.STARTER


func grudge(rival_name: String) -> float:
	return float(grudges.get(rival_name, 0.0))


## Changes a grudge in memory. It is written to disk with the next settle_race().
func add_grudge(rival_name: String, amount: float) -> void:
	grudges[rival_name] = clampf(grudge(rival_name) + amount, 0.0, 1.0)


# --- Settings --------------------------------------------------------------------------------

func set_setting(key: String, value: Variant) -> void:
	if not DEFAULT_SETTINGS.has(key):
		push_warning("Save: unknown setting " + key)
		return
	settings[key] = _clean_setting(key, value)
	apply_settings()
	settings_changed.emit(settings)
	save_game()


## Applies volumes and fullscreen. Graphics, frame rate, blur and shake are applied by their own
## systems, which listen to settings_changed and read `settings` once at start.
func apply_settings() -> void:
	_set_bus(["Master"], float(settings["master"]))
	_set_bus(["SFX", "Sfx"], float(settings["sfx"]))
	_set_bus(["Engine", "Engines"], float(settings["engine"]))
	_set_bus(["Music"], float(settings["music"]))
	# Test runs and runs from the editor keep the window they were given.
	if DisplayServer.get_name() == "headless" or OS.has_feature("editor") or OS.get_cmdline_user_args().has("autotest"):
		return
	# Only when the option itself changes, so full screen from the green window button is left alone.
	var full := bool(settings["fullscreen"])
	if _fullscreen_applied == int(full):
		return
	_fullscreen_applied = int(full)
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)


func _set_bus(names: Array[String], level: float) -> void:
	for n in names:
		var i := AudioServer.get_bus_index(n)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(level, 0.0001)))
			AudioServer.set_bus_mute(i, level <= 0.001)
			return


# --- Disk ------------------------------------------------------------------------------------

## Clears progress and money. Settings are kept.
func new_game() -> void:
	cash = START_CASH
	owned = [Bikes.STARTER]
	current_bike = Bikes.STARTER
	tier = 1
	results = {}
	grudges = {}
	races = 0
	_commit()


func _commit() -> void:
	save_game()
	changed.emit()


func to_dict() -> Dictionary:
	return {
		"version": VERSION, "cash": cash, "owned": owned, "current_bike": current_bike, "tier": tier,
		"results": results, "grudges": grudges, "races": races, "settings": settings,
	}


func save_game() -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Save: cannot write %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.flush()
	var err := f.get_error()
	f.close()
	if err != OK or _read(tmp).is_empty():
		push_warning("Save: the new save did not verify, keeping the old one")
		return false
	if not _read(path).is_empty():
		DirAccess.copy_absolute(path, path + ".bak")
	err = DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_warning("Save: could not replace the save (%s)" % error_string(err))
	return err == OK


func load_game() -> void:
	load_note = ""
	var data := _read(path)
	if data.is_empty() and FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".damaged")
		data = _read(path + ".bak")
		load_note = "Your save was damaged, so the last backup was loaded." if not data.is_empty() \
				else "Your save was damaged and could not be read. A new one was started."
		push_warning("Save: " + load_note)
	elif data.is_empty():
		data = _read(path + ".bak")
	_apply(data)
	changed.emit()


## Reads a save file. Returns {} for anything missing or malformed.
func _read(from: String) -> Dictionary:
	if not FileAccess.file_exists(from):
		return {}
	var text := FileAccess.get_file_as_bytes(from).get_string_from_utf8()
	var json := JSON.new()
	if text.is_empty() or json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var d: Dictionary = json.data
	return d if d.has("version") else {}


## Copies loaded values in, checking every type and range.
func _apply(d: Dictionary) -> void:
	cash = int(clampf(_num(d.get("cash"), START_CASH), 0.0, 99_999_999.0))
	races = int(clampf(_num(d.get("races"), 0), 0.0, 1_000_000.0))
	owned = []
	if d.get("owned") is Array:
		for id: Variant in d["owned"]:
			if id is String and Bikes.has(id) and not owned.has(id):
				owned.append(id)
	if owned.is_empty():
		owned.append(Bikes.STARTER)
	current_bike = owned[0]
	if d.get("current_bike") is String and owned.has(d["current_bike"]):
		current_bike = d["current_bike"]
	results = {}
	if d.get("results") is Dictionary:
		for t in range(1, TIERS + 1):
			var row: Variant = (d["results"] as Dictionary).get(str(t))
			if not row is Dictionary:
				continue
			for v in VENUES:
				var r: Variant = (row as Dictionary).get(v)
				if not r is Dictionary:
					continue
				var place := int(_num(r.get("place"), 0))
				if place >= 1 and place <= QUALIFY_PLACE:
					if not results.has(str(t)):
						results[str(t)] = {}
					results[str(t)][v] = {"place": place, "time": maxf(0.0, _num(r.get("time"), 0.0))}
	# The open tier follows from the results, so the two can never disagree.
	tier = 1
	while tier < TIERS and tier_complete(tier):
		tier += 1
	grudges = {}
	if d.get("grudges") is Dictionary:
		var kept: Dictionary = d["grudges"]
		for k: Variant in kept:
			var who := str(OLD_RIDERS.get(str(k), k))
			if who == str(k) or not kept.has(who):      # a value under the new name is the later one
				grudges[who] = clampf(_num(kept[k], 0.0), 0.0, 1.0)
	settings = DEFAULT_SETTINGS.duplicate()
	if d.get("settings") is Dictionary:
		for k: String in DEFAULT_SETTINGS:
			if (d["settings"] as Dictionary).has(k):
				settings[k] = _clean_setting(k, d["settings"][k])


func _clean_setting(key: String, value: Variant) -> Variant:
	var fallback: Variant = DEFAULT_SETTINGS[key]
	if fallback is bool:
		return value if value is bool else fallback
	if CHOICES.has(key):
		return value if value is String and (CHOICES[key] as Array).has(value) else fallback
	return clampf(_num(value, float(fallback)), 0.5 if key == "render_scale" else 0.0, 1.0)


func _num(v: Variant, fallback: float) -> float:
	if (v is float or v is int) and is_finite(float(v)):
		return float(v)
	return fallback
