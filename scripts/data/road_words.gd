class_name RoadWords
extends RefCounted
## Which painted board stands where. The words themselves are in signs_in.gd, the pictures in assets/textures/signs.
## Code that places them: road_boards.gd and town.gd.

const START := "line_start"
const FINISH := "line_finish"

const ADS: Array[String] = ["ad_tyre", "ad_coffee", "ad_paint", "ad_oil", "ad_soda", "ad_cement", "ad_radio", "ad_space"]

## Per road: "over" the green name boards over the lanes, "caution" and "way" the small ones on the riders' own side, in turn,
## and "bends" where every bend has a board with its number.
const BOARDS: Dictionary[String, Dictionary] = {
	"saltpan": {"over": ["road_saltpan_1", "road_saltpan_2", "road_saltpan_3", "road_saltpan_4"],
		"caution": ["caution_camel", "caution_speed", "caution_wind"], "way": ["way_salt", "way_water", "way_saltpan", "way_tea"]},
	"cutter": {"over": ["road_cutter_1", "road_cutter_2", "road_cutter_3", "road_cutter_4"],
		"caution": ["caution_slow", "caution_rocks", "caution_accident"], "way": ["way_nungu", "way_water", "way_tea"]},
	"pinehollow": {"over": ["road_pinehollow_1", "road_pinehollow_2", "road_pinehollow_3", "road_pinehollow_4"],
		"caution": ["caution_mist", "caution_slow", "caution_speed"], "way": ["way_tea", "way_teaestate", "way_vadai"], "bends": true},
	"gullcoast": {"over": ["road_gullcoast_1", "road_gullcoast_2", "road_gullcoast_3", "road_gullcoast_4"],
		"caution": ["caution_slow", "caution_wind", "caution_speed"], "way": ["way_coconut", "way_fish", "way_nungu", "way_tea"]},
	"ironside": {"over": ["road_ironside_1", "road_ironside_2", "road_ironside_3", "road_ironside_4"],
		"caution": ["caution_slow", "caution_accident", "caution_speed"], "way": []},
}

## By trade, see Town._trades(): two boards over the shop, and the lit sign standing out from its wall.
const TRADES: Array[Array] = [
	["shop_tea", "shop_bakery", "blade_tea"], ["shop_fruit", "shop_grocer", "blade_fruit"], ["shop_meals", "shop_juice", "blade_meals"],
	["shop_laundry", "shop_dryclean", "blade_laundry"], ["shop_books", "shop_oldbooks", "blade_books"], ["shop_tyre", "shop_hardware", "blade_tyre"],
	["shop_cloth", "shop_tailor", "blade_cloth"], ["shop_barber", "shop_saloon", "blade_barber"],
]
const CLOSED: Array[String] = ["shop_flower", "shop_pharmacy", "shop_lodge", "shop_sweets"] ## over shuttered and dark shops
const TALL: Array[String] = ["tall_lodge", "tall_meals", "tall_pharmacy", "tall_cloth", "tall_sweets"]
