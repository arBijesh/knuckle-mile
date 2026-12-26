class_name RoadWords
extends RefCounted
## Every word standing on a board, a frame over the road or a shop. Code that shows them: road_boards.gd and town.gd.

const START := "THE MILE"
const FINISH := "FINISH" ## race.gd looks for this text when it opens the road for a free ride

## Names on the boards over the road, in turn.
const OVERHEAD: Dictionary[String, Array] = {
	"saltpan": ["SALTPAN 12", "LAST WATER 40", "DRY SPOKE 8", "BONEYARD RD"],
	"cutter": ["CUTTER'S GORGE", "OLD QUARRY 6", "REDWALL PASS", "RIM ROAD"],
	"pinehollow": ["PINE HOLLOW", "SAWMILL RD 3", "CAMP TINDER 9", "LOOKOUT 5"],
	"gullcoast": ["GULL COAST", "LANTERN BAY 7", "NORTH STRAND 15", "CHANDLER POINT"],
	"ironside": ["FOUNDRY ST", "DOCK 9", "IRONSIDE CTR", "MILL BRIDGE"],
}

## Original, fictional advertisers: headline, small print, background, ink.
const ADS: Array[Array] = [
	["MOXLEY'S AXLE BUTTER", "Slick where it counts.", Color(0.62, 0.20, 0.15), Color(0.93, 0.88, 0.76)],
	["DENTED MOON MOTEL", "Cold rooms. No questions.", Color(0.13, 0.19, 0.32), Color(0.93, 0.82, 0.50)],
	["LUNG DUST TYRES", "They let go eventually.", Color(0.85, 0.66, 0.20), Color(0.12, 0.11, 0.10)],
	["BRISKET & SON BAIL", "We open early for you.", Color(0.87, 0.85, 0.79), Color(0.48, 0.15, 0.13)],
	["STATIC HILL RADIO", "Mostly weather. Mostly wrong.", Color(0.13, 0.32, 0.31), Color(0.90, 0.90, 0.85)],
	["OLD GRUDGE COFFEE", "Still bitter.", Color(0.26, 0.17, 0.12), Color(0.92, 0.82, 0.64)],
	["NINE TOE BOOTS", "One toe less. Same price.", Color(0.70, 0.37, 0.18), Color(0.95, 0.92, 0.85)],
	["CALDER MUTUAL", "You will need us.", Color(0.85, 0.87, 0.88), Color(0.15, 0.23, 0.35)],
	["PUDDLE JUMP COLA", "Now with a lid.", Color(0.17, 0.42, 0.51), Color(0.95, 0.92, 0.80)],
	["HARLAN'S USED TEETH", "Ask about our gold plan.", Color(0.88, 0.81, 0.60), Color(0.30, 0.16, 0.24)],
]

const SHOP_SIGNS: Array[String] = ["BREAD", "FOOD", "BAR", "LAUNDRY", "BOOKS", "TYRES", "CLOTHES", "BARBER", "TO LET", "PAWN"] ## by trade, see Town._trades()
const TALL_SIGNS: Array[String] = ["HOTEL", "ROOMS", "POOL", "DANCE", "TOOLS"]

## Painted pictures for the same boards: road id -> {"ads", "overhead", "bends", "shops", "tall": [picture ids], "start", "finish": id}.
## Empty until the sign sheets and their class RoadSigns are in the project; nothing reads it yet. RoadBoards._label() is the
## one place that makes letters today, so a board changes over where it calls that.
const PICTURES: Dictionary[String, Dictionary] = {}
