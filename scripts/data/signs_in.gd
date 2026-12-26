class_name SignsIn
extends RefCounted
## Every word on every board, wall, stone and vehicle of the Indian roads: Tamil first, small English under it.
## This is the only place where words are typed. tools/sign_sheet.gd exports the list, tools/signs/ paints it,
## and assets/textures/signs/signs.json says where each picture landed.
## Rules: Tamil and English only. No real maker, party, faith, film or police mark. Prices and names are invented.
## owner_checked stays false until a Tamil reader has approved the finished PICTURE, not only the typing.
##
## kind    ad, wall, fascia, blade, tall, gantry, line, bend, stone, caution, wayside, welcome, tea, bus, tail, auto, fuel
## look    flex (printed sheet), tin (hand-painted steel), wall (paint on plaster, see-through), road (reflecting
##         road board), stone, lit (backlit acrylic), chalk, wood, led
## size    metres wide and high; ground, ink, trim are the paints

const PLACES: Dictionary[String, Array] = {
	"saltpan": ["வெண்பாலை", "VENPAALAI"],
	"cutter": ["செம்பாறை", "SEMPARAI"],
	"pinehollow": ["முகில்மலை", "MUGILMALAI"],
	"gullcoast": ["நெய்தல் கரை", "NEITHAL KARAI"],
	"ironside": ["அல்லங்காடி", "ALLANGADI"],
}

const WORDS: Array[Dictionary] = [
	# ---- billboards beside the road, 7.0 x 3.0 m
	{"id": "ad_tyre", "kind": "ad", "look": "flex", "size": [7.0, 3.0], "ta": "புயல் டயர்ஸ்", "en": "PUYAL TYRES", "tag_ta": "பிடித்தால் விடாது. பெரும்பாலும்.", "tag_en": "Grips. Mostly.", "meaning": "Storm Tyres. Once it grips it never lets go. Mostly.", "ground": "#123a4c", "ink": "#ffd23a", "trim": "#e9f4f2"},
	{"id": "ad_coffee", "kind": "ad", "look": "flex", "size": [7.0, 3.0], "ta": "இடி காபி", "en": "IDI KAAPI", "tag_ta": "தூக்கம் ஓடிப்போச்சு!", "tag_en": "Sleep ran away.", "meaning": "Thunder Coffee. Sleep has run away!", "ground": "#f0dcb4", "ink": "#5a2413", "trim": "#c4551d"},
	{"id": "ad_paint", "kind": "ad", "look": "flex", "size": [7.0, 3.0], "ta": "மொட்டை மாடி பெயிண்ட்ஸ்", "en": "MOTTAI MAADI PAINTS", "tag_ta": "பக்கத்து வீட்டுக்காரர் ஏற்கனவே பார்த்துட்டார்!", "tag_en": "Your neighbour already looked.", "meaning": "Open Terrace Paints. The man next door has already looked!", "ground": "#8fd0e6", "ink": "#a3195b", "trim": "#ffffff"},
	{"id": "ad_oil", "kind": "ad", "look": "tin", "size": [7.0, 3.0], "ta": "ஒரு சொட்டு செயின் ஆயில்", "en": "ONE DROP CHAIN OIL", "tag_ta": "சத்தமும் இல்லை, சண்டையும் இல்லை.", "tag_en": "No squeak. No quarrel.", "meaning": "One Drop Chain Oil. No noise and no quarrel.", "ground": "#0d5a49", "ink": "#ffe08a", "trim": "#f6f0dc"},
	{"id": "ad_soda", "kind": "ad", "look": "tin", "size": [7.0, 3.0], "ta": "குளுகுளு சோடா", "en": "KULU KULU SODA", "tag_ta": "மூடி இலவசம்!", "tag_en": "Lid included.", "meaning": "Chilly-chilly Soda. The lid is free!", "ground": "#1573a8", "ink": "#ffffff", "trim": "#ffc928"},
	{"id": "ad_cement", "kind": "ad", "look": "tin", "size": [7.0, 3.0], "ta": "பாறை சிமெண்ட்", "en": "PAARAI CEMENT", "tag_ta": "மோதிப் பார்க்க வேண்டாம்.", "tag_en": "Please do not test by crashing.", "meaning": "Rock Cement. Do not try running into it.", "ground": "#efe3c8", "ink": "#1f3f6e", "trim": "#c8551f"},
	{"id": "ad_radio", "kind": "ad", "look": "flex", "size": [7.0, 3.0], "ta": "நாலு வழி ரேடியோ", "en": "NAALU VAZHI RADIO", "tag_ta": "நாலு வழியும் நெரிசல்!", "tag_en": "All four jammed.", "meaning": "Four Lane Radio. All four lanes are jammed!", "ground": "#5a2a7a", "ink": "#ffe36b", "trim": "#7fe0d0"},
	{"id": "ad_space", "kind": "ad", "look": "flex", "size": [7.0, 3.0], "ta": "இந்த இடம் விளம்பரத்திற்கு", "en": "THIS SPACE FOR ADVERTISEMENT", "tag_ta": "இடம் காலி", "tag_en": "Vacant", "meaning": "This place is for an advertisement. Vacant.", "ground": "#e8e4d8", "ink": "#1d3b78", "trim": "#b5391f"},

	# ---- adverts painted on compound walls, 5.0 x 2.0 m
	{"id": "wall_tyre", "kind": "wall", "look": "wall", "size": [5.0, 2.0], "ta": "புயல் டயர்ஸ்", "en": "PUYAL TYRES", "tag_ta": "பிடித்தால் விடாது", "tag_en": "", "meaning": "Storm Tyres. Once it grips it never lets go.", "ground": "#1c4f86", "ink": "#ffe27a", "trim": "#ffffff"},
	{"id": "wall_cement", "kind": "wall", "look": "wall", "size": [5.0, 2.0], "ta": "பாறை சிமெண்ட்", "en": "PAARAI CEMENT", "tag_ta": "பாறை போல் உறுதி", "tag_en": "", "meaning": "Rock Cement. Firm as rock.", "ground": "#f2d24c", "ink": "#1f3f6e", "trim": "#1f3f6e"},
	{"id": "wall_oil", "kind": "wall", "look": "wall", "size": [5.0, 2.0], "ta": "ஒரு சொட்டு", "en": "CHAIN OIL", "tag_ta": "செயின் ஆயில்", "tag_en": "", "meaning": "One Drop chain oil.", "ground": "#0f6a4c", "ink": "#fff6d8", "trim": "#ffd23a"},
	{"id": "wall_soda", "kind": "wall", "look": "wall", "size": [5.0, 2.0], "ta": "குளுகுளு சோடா", "en": "KULU KULU SODA", "tag_ta": "தாகம் தீரும்", "tag_en": "", "meaning": "Chilly-chilly Soda. Thirst is quenched.", "ground": "#e9efe8", "ink": "#0f6f9c", "trim": "#d1481f"},
	{"id": "wall_paint", "kind": "wall", "look": "wall", "size": [5.0, 2.0], "ta": "மொட்டை மாடி", "en": "PAINTS", "tag_ta": "பெயிண்ட்ஸ்", "tag_en": "", "meaning": "Open Terrace paints.", "ground": "#f6e8ef", "ink": "#a3195b", "trim": "#1c86a8"},
	{"id": "wall_nobills", "kind": "wall", "look": "wall", "size": [3.0, 0.9], "ta": "சுவரொட்டி ஒட்டாதீர்", "en": "STICK NO BILLS", "tag_ta": "", "tag_en": "", "meaning": "Do not paste posters.", "ground": "", "ink": "#23262b", "trim": "#23262b"},

	# ---- name boards over the 6.3 shops, 4.86 x 0.60 m; "trade" is the digit of _trades() in scenery.gd
	{"id": "shop_tea", "kind": "fascia", "look": "tin", "trade": 0, "size": [4.86, 0.6], "ta": "டீ ஸ்டால்", "en": "TEA STALL", "tag_ta": "டீ · காபி · வடை · பஜ்ஜி", "tag_en": "", "meaning": "Tea stall. Tea, coffee, vadai, bajji.", "ground": "#a92a1c", "ink": "#fff3cf", "trim": "#f3e9d2", "icon": "tea"},
	{"id": "shop_bakery", "kind": "fascia", "look": "lit", "trade": 0, "size": [4.86, 0.6], "ta": "பேக்கரி", "en": "BAKERY", "tag_ta": "கேக் · பன் · பிஸ்கட்", "tag_en": "", "meaning": "Bakery. Cake, buns, biscuits.", "ground": "#f3e3bd", "ink": "#7a2f12", "trim": "#c96a1f", "icon": "bread"},
	{"id": "shop_fruit", "kind": "fascia", "look": "tin", "trade": 1, "size": [4.86, 0.6], "ta": "பழக்கடை", "en": "FRUIT SHOP", "tag_ta": "வாழை · மாதுளை · திராட்சை", "tag_en": "", "meaning": "Fruit shop. Banana, pomegranate, grapes.", "ground": "#1f7a3c", "ink": "#fff2b0", "trim": "#ffffff", "icon": "fruit"},
	{"id": "shop_grocer", "kind": "fascia", "look": "tin", "trade": 1, "size": [4.86, 0.6], "ta": "மளிகைக் கடை", "en": "PROVISIONS", "tag_ta": "அரிசி · பருப்பு · எண்ணெய்", "tag_en": "", "meaning": "Grocery. Rice, lentils, oil.", "ground": "#f0c23c", "ink": "#6a1b2f", "trim": "#6a1b2f", "icon": "sack"},
	{"id": "shop_meals", "kind": "fascia", "look": "lit", "trade": 2, "size": [4.86, 0.6], "ta": "உணவகம்", "en": "RESTAURANT", "tag_ta": "சாப்பாடு தயார்", "tag_en": "MEALS READY", "meaning": "Restaurant. Meals ready.", "ground": "#175a9c", "ink": "#ffffff", "trim": "#ffd23a", "icon": "leafmeal"},
	{"id": "shop_juice", "kind": "fascia", "look": "tin", "trade": 2, "size": [4.86, 0.6], "ta": "ஜூஸ் கடை", "en": "JUICE SHOP", "tag_ta": "சாத்துக்குடி · கரும்புச்சாறு", "tag_en": "", "meaning": "Juice shop. Sweet lime, sugar cane juice.", "ground": "#e2761b", "ink": "#ffffff", "trim": "#1f6b38", "icon": "juice"},
	{"id": "shop_laundry", "kind": "fascia", "look": "lit", "trade": 3, "size": [4.86, 0.6], "ta": "சலவையகம்", "en": "LAUNDRY", "tag_ta": "துவைத்து இஸ்திரி போடப்படும்", "tag_en": "", "meaning": "Laundry. Washed and ironed here.", "ground": "#d8eef2", "ink": "#145a78", "trim": "#1d92b5", "icon": "shirt"},
	{"id": "shop_dryclean", "kind": "fascia", "look": "tin", "trade": 3, "size": [4.86, 0.6], "ta": "டிரை கிளீனர்ஸ்", "en": "DRY CLEANERS", "tag_ta": "பட்டுச் சேலை பாலிஷ்", "tag_en": "", "meaning": "Dry cleaners. Silk saree polishing.", "ground": "#6a2a78", "ink": "#ffe9f4", "trim": "#f2b8d2", "icon": "iron"},
	{"id": "shop_books", "kind": "fascia", "look": "tin", "trade": 4, "size": [4.86, 0.6], "ta": "புத்தகக் கடை", "en": "BOOK SHOP", "tag_ta": "நோட்டு · பேனா · அகராதி", "tag_en": "", "meaning": "Book shop. Notebooks, pens, dictionaries.", "ground": "#1c3f6b", "ink": "#ffe28a", "trim": "#e9eef5", "icon": "books"},
	{"id": "shop_oldbooks", "kind": "fascia", "look": "wood", "trade": 4, "size": [4.86, 0.6], "ta": "பழைய புத்தகக் கடை", "en": "OLD BOOKS", "tag_ta": "வாங்கப்படும் · விற்கப்படும்", "tag_en": "", "meaning": "Old book shop. Bought and sold.", "ground": "#6d4526", "ink": "#ffeec4", "trim": "#d9a441", "icon": "books"},
	{"id": "shop_tyre", "kind": "fascia", "look": "tin", "trade": 5, "size": [4.86, 0.6], "ta": "டயர் பஞ்சர்", "en": "TYRE PUNCTURE", "tag_ta": "பஞ்சர் ஒட்டப்படும் · காற்று", "tag_en": "AIR", "meaning": "Tyre puncture. Punctures patched, air.", "ground": "#f2c12e", "ink": "#1b1b1d", "trim": "#1b1b1d", "icon": "tyre"},
	{"id": "shop_hardware", "kind": "fascia", "look": "tin", "trade": 5, "size": [4.86, 0.6], "ta": "ஹார்டுவேர்ஸ்", "en": "HARDWARE", "tag_ta": "ஆணி · பைப் · பெயிண்ட்", "tag_en": "", "meaning": "Hardware. Nails, pipes, paint.", "ground": "#20606b", "ink": "#ffffff", "trim": "#f29a2e", "icon": "spanner"},
	{"id": "shop_cloth", "kind": "fascia", "look": "lit", "trade": 6, "size": [4.86, 0.6], "ta": "துணிக்கடை", "en": "TEXTILES", "tag_ta": "சேலை · வேட்டி · சட்டை", "tag_en": "", "meaning": "Cloth shop. Sarees, dhotis, shirts.", "ground": "#8a1550", "ink": "#ffe7a0", "trim": "#ffc83c", "icon": "cloth"},
	{"id": "shop_tailor", "kind": "fascia", "look": "tin", "trade": 6, "size": [4.86, 0.6], "ta": "தையல் கடை", "en": "TAILOR", "tag_ta": "ஆண்கள் · பெண்கள் · சீருடை", "tag_en": "", "meaning": "Tailor. Men, women, uniforms.", "ground": "#e8dcc0", "ink": "#1c4a7d", "trim": "#c23b28", "icon": "sewing"},
	{"id": "shop_barber", "kind": "fascia", "look": "tin", "trade": 7, "size": [4.86, 0.6], "ta": "முடி திருத்தகம்", "en": "HAIRDRESSER", "tag_ta": "முடி வெட்டு · சவரம்", "tag_en": "", "meaning": "Hairdresser. Haircut, shave.", "ground": "#d9e6ea", "ink": "#8e1f2c", "trim": "#1b4d86", "icon": "scissors"},
	{"id": "shop_saloon", "kind": "fascia", "look": "lit", "trade": 7, "size": [4.86, 0.6], "ta": "சலூன்", "en": "SALOON", "tag_ta": "ஏசி வசதி உண்டு", "tag_en": "A/C", "meaning": "Saloon (barber). Air conditioning available.", "ground": "#1b1d3a", "ink": "#8ff0ff", "trim": "#ff7ab8", "icon": "scissors"},
	{"id": "shop_flower", "kind": "fascia", "look": "tin", "trade": -1, "size": [4.86, 0.6], "ta": "பூக்கடை", "en": "FLOWER SHOP", "tag_ta": "மல்லிகை · சாமந்தி · மாலை", "tag_en": "", "meaning": "Flower shop. Jasmine, marigold, garlands.", "ground": "#c23a6e", "ink": "#fff7dc", "trim": "#ffce3d", "icon": "flower"},
	{"id": "shop_pharmacy", "kind": "fascia", "look": "lit", "trade": -1, "size": [4.86, 0.6], "ta": "மருந்தகம்", "en": "PHARMACY", "tag_ta": "24 மணி நேரமும்", "tag_en": "24 HOURS", "meaning": "Pharmacy. All 24 hours.", "ground": "#eef5ee", "ink": "#0f7a43", "trim": "#0f7a43", "icon": "pharmacy"},
	{"id": "shop_lodge", "kind": "fascia", "look": "lit", "trade": -1, "size": [4.86, 0.6], "ta": "தங்கும் விடுதி", "en": "LODGE", "tag_ta": "அறைகள் கிடைக்கும்", "tag_en": "ROOMS", "meaning": "Lodge. Rooms available.", "ground": "#253b6e", "ink": "#ffffff", "trim": "#f2c14a", "icon": "bed"},
	{"id": "shop_sweets", "kind": "fascia", "look": "lit", "trade": -1, "size": [4.86, 0.6], "ta": "இனிப்பகம்", "en": "SWEETS", "tag_ta": "லட்டு · மிக்சர் · முறுக்கு", "tag_en": "", "meaning": "Sweet shop. Laddu, mixture, murukku.", "ground": "#e9508a", "ink": "#ffffff", "trim": "#ffe27a", "icon": "sweets"},

	# ---- small lit boards standing out over the shops, 1.7 x 0.62 m, both sides alike
	{"id": "blade_tea", "kind": "blade", "look": "lit", "trade": 0, "size": [1.7, 0.62], "ta": "டீ", "en": "TEA", "meaning": "Tea", "ground": "#b02318", "ink": "#ffffff", "trim": "#f6efe2", "icon": "tea"},
	{"id": "blade_fruit", "kind": "blade", "look": "lit", "trade": 1, "size": [1.7, 0.62], "ta": "பழங்கள்", "en": "FRUIT", "meaning": "Fruits", "ground": "#1f7a3c", "ink": "#ffffff", "trim": "#ffe28a", "icon": "fruit"},
	{"id": "blade_meals", "kind": "blade", "look": "lit", "trade": 2, "size": [1.7, 0.62], "ta": "சாப்பாடு", "en": "MEALS", "meaning": "Meals", "ground": "#0f5fa0", "ink": "#ffffff", "trim": "#ffd23a", "icon": "leafmeal"},
	{"id": "blade_laundry", "kind": "blade", "look": "lit", "trade": 3, "size": [1.7, 0.62], "ta": "சலவை", "en": "LAUNDRY", "meaning": "Washing", "ground": "#e4f3f6", "ink": "#145a78", "trim": "#1d92b5", "icon": "shirt"},
	{"id": "blade_books", "kind": "blade", "look": "lit", "trade": 4, "size": [1.7, 0.62], "ta": "புத்தகம்", "en": "BOOKS", "meaning": "Book", "ground": "#20457a", "ink": "#ffe9a8", "trim": "#ffffff", "icon": "books"},
	{"id": "blade_tyre", "kind": "blade", "look": "lit", "trade": 5, "size": [1.7, 0.62], "ta": "பஞ்சர்", "en": "PUNCTURE", "meaning": "Puncture", "ground": "#f4c22c", "ink": "#1b1b1d", "trim": "#1b1b1d", "icon": "tyre"},
	{"id": "blade_cloth", "kind": "blade", "look": "lit", "trade": 6, "size": [1.7, 0.62], "ta": "ஜவுளி", "en": "TEXTILES", "meaning": "Textiles", "ground": "#8a1550", "ink": "#ffe7a0", "trim": "#ffc83c", "icon": "cloth"},
	{"id": "blade_barber", "kind": "blade", "look": "lit", "trade": 7, "size": [1.7, 0.62], "ta": "சலூன்", "en": "SALOON", "meaning": "Saloon (barber)", "ground": "#1b1d3a", "ink": "#8ff0ff", "trim": "#ff7ab8", "icon": "scissors"},
	{"id": "blade_pharmacy", "kind": "blade", "look": "lit", "trade": 8, "size": [1.7, 0.62], "ta": "மருந்து", "en": "MEDICINE", "meaning": "Medicine", "ground": "#0f7a43", "ink": "#ffffff", "trim": "#ffffff", "icon": "pharmacy"},
	{"id": "blade_flower", "kind": "blade", "look": "lit", "trade": 9, "size": [1.7, 0.62], "ta": "பூக்கள்", "en": "FLOWERS", "meaning": "Flowers", "ground": "#c23a6e", "ink": "#ffffff", "trim": "#ffe08a", "icon": "flower"},

	# ---- tall boards on the blocks of flats, one Tamil letter (with its vowel sign) under another
	{"id": "tall_lodge", "kind": "tall", "look": "lit", "size": [0.85, 2.6], "ta": "விடுதி", "en": "LODGE", "meaning": "Lodge", "ground": "#253b6e", "ink": "#ffffff", "trim": "#f2c14a"},
	{"id": "tall_meals", "kind": "tall", "look": "lit", "size": [0.85, 3.6], "ta": "உணவகம்", "en": "HOTEL", "meaning": "Restaurant (called hotel in Tamil Nadu)", "ground": "#a92318", "ink": "#ffffff", "trim": "#ffffff"},
	{"id": "tall_pharmacy", "kind": "tall", "look": "lit", "size": [0.85, 4.2], "ta": "மருந்தகம்", "en": "PHARMACY", "meaning": "Pharmacy", "ground": "#0f7a43", "ink": "#ffffff", "trim": "#dff5e4"},
	{"id": "tall_cloth", "kind": "tall", "look": "lit", "size": [0.85, 2.6], "ta": "ஜவுளி", "en": "TEXTILES", "meaning": "Textiles", "ground": "#8a1550", "ink": "#ffe7a0", "trim": "#ffc83c"},
	{"id": "tall_sweets", "kind": "tall", "look": "lit", "size": [0.85, 4.2], "ta": "இனிப்பகம்", "en": "SWEETS", "meaning": "Sweet shop", "ground": "#e2761b", "ink": "#ffffff", "trim": "#fff0b8"},

	# ---- green boards on the gantry over the road, 5.2 x 1.7 m
	{"id": "road_saltpan_1", "kind": "gantry", "look": "road", "venue": "saltpan", "size": [5.2, 1.7], "ta": "வெண்பாலை", "en": "VENPAALAI", "km": 12, "arrow": "up", "meaning": "White desert, 12 km"},
	{"id": "road_saltpan_2", "kind": "gantry", "look": "road", "venue": "saltpan", "size": [5.2, 1.7], "ta": "கடைசிக் குடிநீர்", "en": "LAST DRINKING WATER", "km": 40, "arrow": "up", "meaning": "Last drinking water, 40 km"},
	{"id": "road_saltpan_3", "kind": "gantry", "look": "road", "venue": "saltpan", "size": [5.2, 1.7], "ta": "உப்பளம்", "en": "SALT PANS", "km": 8, "arrow": "left", "meaning": "Salt pans, 8 km"},
	{"id": "road_saltpan_4", "kind": "gantry", "look": "road", "venue": "saltpan", "size": [5.2, 1.7], "ta": "ஒட்டகப் பாதை", "en": "CAMEL TRACK", "km": 0, "arrow": "right", "meaning": "Camel track"},
	{"id": "road_cutter_1", "kind": "gantry", "look": "road", "venue": "cutter", "size": [5.2, 1.7], "ta": "செம்பாறை", "en": "SEMPARAI GHAT", "km": 9, "arrow": "up", "meaning": "Red rock, 9 km"},
	{"id": "road_cutter_2", "kind": "gantry", "look": "road", "venue": "cutter", "size": [5.2, 1.7], "ta": "பழைய கல்குவாரி", "en": "OLD QUARRY", "km": 6, "arrow": "left", "meaning": "Old stone quarry, 6 km"},
	{"id": "road_cutter_3", "kind": "gantry", "look": "road", "venue": "cutter", "size": [5.2, 1.7], "ta": "மலைப்பாதை", "en": "GHAT ROAD", "km": 0, "arrow": "up", "meaning": "Hill road"},
	{"id": "road_cutter_4", "kind": "gantry", "look": "road", "venue": "cutter", "size": [5.2, 1.7], "ta": "பனங்காடு", "en": "PALMYRA GROVE", "km": 4, "arrow": "right", "meaning": "Palmyra grove, 4 km"},
	{"id": "road_pinehollow_1", "kind": "gantry", "look": "road", "venue": "pinehollow", "size": [5.2, 1.7], "ta": "முகில்மலை", "en": "MUGILMALAI GHAT", "km": 11, "arrow": "up", "meaning": "Cloud hill, 11 km"},
	{"id": "road_pinehollow_2", "kind": "gantry", "look": "road", "venue": "pinehollow", "size": [5.2, 1.7], "ta": "தேயிலைத் தோட்டம்", "en": "TEA ESTATE", "km": 3, "arrow": "left", "meaning": "Tea estate, 3 km"},
	{"id": "road_pinehollow_3", "kind": "gantry", "look": "road", "venue": "pinehollow", "size": [5.2, 1.7], "ta": "அருவி", "en": "WATERFALL", "km": 9, "arrow": "right", "meaning": "Waterfall, 9 km"},
	{"id": "road_pinehollow_4", "kind": "gantry", "look": "road", "venue": "pinehollow", "size": [5.2, 1.7], "ta": "காட்சி முனை", "en": "VIEW POINT", "km": 5, "arrow": "up", "meaning": "View point, 5 km"},
	{"id": "road_gullcoast_1", "kind": "gantry", "look": "road", "venue": "gullcoast", "size": [5.2, 1.7], "ta": "நெய்தல் கரை", "en": "NEITHAL KARAI", "km": 10, "arrow": "up", "meaning": "Neithal shore, 10 km"},
	{"id": "road_gullcoast_2", "kind": "gantry", "look": "road", "venue": "gullcoast", "size": [5.2, 1.7], "ta": "மீன் மார்க்கெட்", "en": "FISH MARKET", "km": 7, "arrow": "right", "meaning": "Fish market, 7 km"},
	{"id": "road_gullcoast_3", "kind": "gantry", "look": "road", "venue": "gullcoast", "size": [5.2, 1.7], "ta": "கலங்கரை விளக்கம்", "en": "LIGHTHOUSE", "km": 15, "arrow": "up", "meaning": "Lighthouse, 15 km"},
	{"id": "road_gullcoast_4", "kind": "gantry", "look": "road", "venue": "gullcoast", "size": [5.2, 1.7], "ta": "தென்னந்தோப்பு", "en": "COCONUT GROVE", "km": 2, "arrow": "left", "meaning": "Coconut grove, 2 km"},
	{"id": "road_ironside_1", "kind": "gantry", "look": "road", "venue": "ironside", "size": [5.2, 1.7], "ta": "அல்லங்காடி", "en": "ALLANGADI", "km": 1, "arrow": "up", "meaning": "Night market, 1 km"},
	{"id": "road_ironside_2", "kind": "gantry", "look": "road", "venue": "ironside", "size": [5.2, 1.7], "ta": "பூக்கடைத் தெரு", "en": "FLOWER SHOP STREET", "km": 0, "arrow": "left", "meaning": "Flower shop street"},
	{"id": "road_ironside_3", "kind": "gantry", "look": "road", "venue": "ironside", "size": [5.2, 1.7], "ta": "பேருந்து நிலையம்", "en": "BUS STAND", "km": 2, "arrow": "right", "meaning": "Bus stand, 2 km"},
	{"id": "road_ironside_4", "kind": "gantry", "look": "road", "venue": "ironside", "size": [5.2, 1.7], "ta": "மேம்பாலம்", "en": "FLYOVER", "km": 0, "arrow": "up", "meaning": "Flyover"},

	# ---- cloth boards of the start and finish arch, 9.6 x 1.9 m
	{"id": "line_start", "kind": "line", "look": "flex", "size": [9.6, 1.9], "ta": "தொடக்கம்", "en": "START", "meaning": "Beginning", "ground": "#0f7f86", "ink": "#ffffff", "trim": "#ffb52e"},
	{"id": "line_finish", "kind": "line", "look": "flex", "size": [9.6, 1.9], "ta": "முடிவு", "en": "FINISH", "meaning": "End", "ground": "#b3245f", "ink": "#ffffff", "trim": "#ffffff"},

	# ---- roadside boards
	{"id": "caution_slow", "kind": "caution", "look": "road", "shape": "plate", "size": [1.5, 0.75], "ta": "மெதுவாகச் செல்லவும்", "en": "GO SLOW", "meaning": "Please go slowly", "ground": "#f2b90f", "ink": "#141414"},
	{"id": "caution_speed", "kind": "caution", "look": "road", "shape": "plate", "size": [1.5, 0.75], "ta": "வேகம் விவேகம் அல்ல", "en": "SPEED IS NOT WISDOM", "meaning": "Speed is not wisdom (well-known road saying)", "ground": "#f4f2ea", "ink": "#a81e1a"},
	{"id": "caution_accident", "kind": "caution", "look": "road", "shape": "plate", "size": [1.5, 0.75], "ta": "விபத்துப் பகுதி", "en": "ACCIDENT ZONE", "meaning": "Accident zone", "ground": "#b2231d", "ink": "#ffffff"},
	{"id": "caution_rocks", "kind": "caution", "look": "road", "shape": "sign", "icon": "rocks", "venue": "cutter", "size": [0.9, 1.3], "ta": "பாறைகள் விழும் பகுதி", "en": "FALLING ROCKS", "meaning": "Zone where rocks fall", "ground": "#f4f2ea", "ink": "#141414"},
	{"id": "caution_camel", "kind": "caution", "look": "road", "shape": "sign", "icon": "camel", "venue": "saltpan", "size": [0.9, 1.3], "ta": "ஒட்டகங்கள் கடக்கும் இடம்", "en": "CAMELS CROSSING", "meaning": "Place where camels cross", "ground": "#f4f2ea", "ink": "#141414"},
	{"id": "caution_mist", "kind": "caution", "look": "road", "shape": "sign", "icon": "mist", "venue": "pinehollow", "size": [0.9, 1.3], "ta": "பனிமூட்டப் பகுதி", "en": "MIST ZONE", "meaning": "Mist zone", "ground": "#f4f2ea", "ink": "#141414"},
	{"id": "caution_wind", "kind": "caution", "look": "road", "shape": "sign", "icon": "wind", "venue": "gullcoast", "size": [0.9, 1.3], "ta": "பலத்த காற்று", "en": "STRONG WIND", "meaning": "Strong wind", "ground": "#f4f2ea", "ink": "#141414"},
	{"id": "caution_narrow", "kind": "caution", "look": "road", "shape": "sign", "icon": "narrow", "size": [0.9, 1.3], "ta": "குறுகிய பாலம்", "en": "NARROW BRIDGE", "meaning": "Narrow bridge", "ground": "#f4f2ea", "ink": "#141414"},
	{"id": "bend_arrow_right", "kind": "arrow", "look": "road", "size": [0.75, 0.75], "ta": "", "en": "", "meaning": "Bend to the right (no words)", "ground": "#f2b90f", "ink": "#141414"},
	{"id": "bend_arrow_left", "kind": "arrow", "look": "road", "size": [0.75, 0.75], "ta": "", "en": "", "meaning": "Bend to the left (no words)", "ground": "#f2b90f", "ink": "#141414"},

	# ---- hand-painted boards of people who sell beside the road, 1.2 x 0.6 m
	{"id": "way_coconut", "kind": "wayside", "look": "tin", "size": [1.2, 0.6], "ta": "இளநீர்", "en": "TENDER COCONUT", "meaning": "Tender coconut water", "ground": "#e9ecd2", "ink": "#1d6b34", "trim": "#1d6b34", "icon": "coconut"},
	{"id": "way_fish", "kind": "wayside", "look": "tin", "size": [1.2, 0.6], "ta": "மீன் மார்க்கெட்", "en": "FISH MARKET", "meaning": "Fish market", "ground": "#1f6f9a", "ink": "#ffffff", "trim": "#ffd55a", "icon": "fish"},
	{"id": "way_saltpan", "kind": "wayside", "look": "tin", "size": [1.2, 0.6], "ta": "உப்பளம்", "en": "SALT PANS", "meaning": "Salt pans", "ground": "#f1ece0", "ink": "#23486f", "trim": "#c2522a", "icon": "salt"},
	{"id": "way_teaestate", "kind": "wayside", "look": "wood", "size": [1.2, 0.6], "ta": "தேயிலைத் தோட்டம்", "en": "TEA ESTATE", "meaning": "Tea estate", "ground": "#2f5a34", "ink": "#fff3cc", "trim": "#fff3cc", "icon": "tealeaf"},
	{"id": "way_tea", "kind": "wayside", "look": "tin", "size": [1.2, 0.6], "ta": "டீ", "en": "TEA", "meaning": "Tea", "ground": "#a92a1c", "ink": "#ffffff", "trim": "#ffffff", "icon": "tea"},
	{"id": "way_salt", "kind": "wayside", "look": "wood", "size": [1.2, 0.6], "ta": "உப்பு", "en": "SALT", "meaning": "Salt", "ground": "#2b5f8c", "ink": "#ffffff", "trim": "#ffffff", "icon": "salt"},
	{"id": "way_water", "kind": "wayside", "look": "tin", "size": [1.2, 0.6], "ta": "குளிர்ந்த நீர்", "en": "COLD WATER", "meaning": "Cold water", "ground": "#d6ecf2", "ink": "#155b8e", "trim": "#155b8e", "icon": "water"},
	{"id": "way_nungu", "kind": "wayside", "look": "wood", "size": [1.2, 0.6], "ta": "நுங்கு", "en": "ICE APPLE", "meaning": "Palmyra fruit (ice apple)", "ground": "#e7dcc2", "ink": "#5a2c55", "trim": "#5a2c55", "icon": "nungu"},
	{"id": "way_vadai", "kind": "wayside", "look": "tin", "size": [1.2, 0.6], "ta": "சூடான வடை", "en": "HOT VADAI", "meaning": "Hot vadai", "ground": "#f0b73a", "ink": "#7a1d14", "trim": "#7a1d14", "icon": "vadai"},

	# ---- tea stall set
	{"id": "tea_board", "kind": "tea", "look": "tin", "size": [2.4, 0.7], "ta": "டீ ஸ்டால்", "en": "TEA STALL", "tag_ta": "சூடான டீ · காபி · வடை", "tag_en": "", "meaning": "Tea stall. Hot tea, coffee, vadai.", "ground": "#175c8f", "ink": "#ffffff", "trim": "#ffd23a", "icon": "tea"},
	{"id": "tea_prices", "kind": "prices", "look": "chalk", "size": [0.8, 1.1], "ta": "விலைப்பட்டியல்", "en": "PRICES", "rows": [["டீ", 12], ["காபி", 18], ["பால்", 15], ["வடை", 10], ["பஜ்ஜி", 10], ["சுண்டல்", 20]], "meaning": "Price list: tea, coffee, milk, vadai, bajji, sundal", "ground": "#23302c", "ink": "#f0efe6", "trim": "#f3d37a"},
	{"id": "tea_credit", "kind": "note", "look": "wood", "size": [0.9, 0.45], "ta": "இன்று ரொக்கம், நாளை கடன்", "en": "CASH TODAY, CREDIT TOMORROW", "meaning": "Cash today, credit tomorrow (common tea shop joke)", "ground": "#efe5cb", "ink": "#9c1f1a", "trim": "#1c4a7d"},

	# ---- bus
	{"id": "bus_ironside", "kind": "bus", "look": "led", "size": [1.9, 0.34], "ta": "அல்லங்காடி", "en": "ALLANGADI", "route": "12", "meaning": "Route 12 to Allangadi"},
	{"id": "bus_pinehollow", "kind": "bus", "look": "led", "size": [1.9, 0.34], "ta": "முகில்மலை", "en": "MUGILMALAI", "route": "7", "meaning": "Route 7 to Mugilmalai"},
	{"id": "bus_gullcoast", "kind": "bus", "look": "led", "size": [1.9, 0.34], "ta": "நெய்தல் கரை", "en": "NEITHAL KARAI", "route": "27", "meaning": "Route 27 to Neithal Karai"},
	{"id": "bus_cutter", "kind": "bus", "look": "led", "size": [1.9, 0.34], "ta": "செம்பாறை", "en": "SEMPARAI", "route": "5", "meaning": "Route 5 to Semparai"},
	{"id": "bus_saltpan", "kind": "bus", "look": "led", "size": [1.9, 0.34], "ta": "வெண்பாலை", "en": "VENPAALAI", "route": "40", "meaning": "Route 40 to Venpaalai"},
	{"id": "bus_side", "kind": "busside", "look": "tin", "size": [1.5, 0.28], "ta": "அல்லங்காடி", "en": "ALLANGADI VIA FLOWER SHOP STREET, FISH MARKET", "route": "12", "tag_ta": "பூக்கடைத் தெரு, மீன் மார்க்கெட்", "meaning": "Allangadi by Flower Shop Street and Fish Market", "ground": "#f3efe2", "ink": "#12304f", "trim": "#b5281e"},
	{"id": "bus_in", "kind": "label", "look": "tin", "size": [0.6, 0.15], "ta": "ஏறும் வழி", "en": "IN", "meaning": "Way to get in", "ground": "#1f6b38", "ink": "#ffffff", "trim": "#ffffff"},
	{"id": "bus_out", "kind": "label", "look": "tin", "size": [0.6, 0.15], "ta": "இறங்கும் வழி", "en": "OUT", "meaning": "Way to get out", "ground": "#a3241c", "ink": "#ffffff", "trim": "#ffffff"},

	# ---- lorry tail boards, 2.2 x 0.5 m
	{"id": "tail_horn", "kind": "tail", "look": "tin", "size": [2.2, 0.5], "ta": "ஒலி எழுப்பவும்", "en": "SOUND HORN", "meaning": "Please sound the horn", "ground": "#e2a31c", "ink": "#7a1622", "trim": "#1c5f8a"},
	{"id": "tail_distance", "kind": "tail", "look": "tin", "size": [2.2, 0.5], "ta": "இடைவெளி விடவும்", "en": "KEEP DISTANCE", "meaning": "Please leave a gap", "ground": "#175a86", "ink": "#ffe48c", "trim": "#e85f8d"},
	{"id": "tail_home", "kind": "tail", "look": "tin", "size": [2.2, 0.5], "ta": "மெதுவாகப் போ, வீடு காத்திருக்கிறது", "en": "GO SLOW, HOME IS WAITING", "meaning": "Go slowly, home is waiting", "ground": "#1f7048", "ink": "#ffffff", "trim": "#f3b52c"},
	{"id": "tail_work", "kind": "tail", "look": "tin", "size": [2.2, 0.5], "ta": "உழைப்பே உயர்வு", "en": "HARD WORK LIFTS YOU", "meaning": "Hard work is what raises you (common saying)", "ground": "#8b1f52", "ink": "#ffe9a2", "trim": "#57c1c9"},
	{"id": "tail_again", "kind": "tail", "look": "tin", "size": [2.2, 0.5], "ta": "மீண்டும் சந்திப்போம்", "en": "SEE YOU AGAIN", "meaning": "We shall meet again", "ground": "#f0e6cc", "ink": "#1b4a80", "trim": "#d0572a"},

	# ---- three-wheeler, back of the hood
	{"id": "auto_smile", "kind": "label", "look": "tin", "size": [0.95, 0.17], "ta": "சிரித்துக்கொண்டே போ", "en": "", "meaning": "Go along smiling", "ground": "#f2c21f", "ink": "#1c5530", "trim": "#1c5530"},

	# ---- fuel stations of the invented brand Minmini (firefly), with its own mark; which board hangs where is in roadside_stops.gd
	{"id": "fuel_name", "kind": "fuel", "look": "lit", "size": [6.0, 0.66], "ta": "மின்மினி", "en": "MINMINI", "tag_ta": "பெட்ரோல் நிலையம்", "tag_en": "FUEL STATION", "meaning": "Firefly. Petrol station.", "ground": "#f3ecd6", "ink": "#0b5558", "trim": "#c9dc3a"},
	{"id": "fuel_brand", "kind": "fuel", "look": "lit", "size": [2.0, 1.4], "ta": "மின்மினி", "en": "MINMINI", "meaning": "Firefly", "ground": "#0b5f63", "ink": "#fff8e2", "trim": "#d6e84a"},
	{"id": "fuel_prices", "kind": "fuel", "look": "lit", "size": [2.0, 2.1], "ta": "இன்றைய விலை", "en": "PRICE PER LITRE", "rows": [["பெட்ரோல்", "102.00"], ["டீசல்", "94.00"], ["காற்று", "இலவசம்"]], "meaning": "Today's price. Petrol, diesel, air: free.", "ground": "#f3ecd6", "ink": "#0b5558", "trim": "#0b5558"},
	{"id": "fuel_pump", "kind": "fuel", "look": "lit", "size": [0.86, 0.54], "ta": "பெட்ரோல்", "en": "LITRE", "meaning": "Petrol", "ground": "#f3ecd6", "ink": "#0b5558", "trim": "#c9dc3a"},
	{"id": "fuel_air", "kind": "fuel", "look": "tin", "size": [0.9, 0.6], "ta": "காற்று இலவசம்", "en": "FREE AIR", "meaning": "Air is free", "ground": "#0b5f63", "ink": "#ffffff", "trim": "#d6e84a"},
	{"id": "fuel_office", "kind": "fuel", "look": "tin", "size": [5.0, 0.55], "ta": "ஆயில் · காற்று · குடிநீர்", "en": "OIL  ·  AIR  ·  DRINKING WATER", "meaning": "Oil, air, drinking water", "ground": "#0b5f63", "ink": "#fff8e2", "trim": "#d6e84a"},
	{"id": "fuel_nosmoke", "kind": "fuel", "look": "tin", "size": [0.6, 0.72], "ta": "புகை பிடிக்காதீர்", "en": "NO SMOKING", "meaning": "Do not smoke", "ground": "#f4f2ea", "ink": "#1a1a1c", "trim": "#c0261c"},
	{"id": "fuel_500", "kind": "fuel", "look": "road", "size": [1.6, 1.0], "ta": "பெட்ரோல்", "en": "FUEL", "tag_ta": "500 மீ", "tag_en": "500 m", "meaning": "Petrol in 500 m", "ground": "#14508c", "ink": "#f4f6f4", "trim": "#f4f6f4"},
	{"id": "fuel_100", "kind": "fuel", "look": "road", "size": [1.6, 1.0], "ta": "பெட்ரோல்", "en": "FUEL", "tag_ta": "100 மீ", "tag_en": "100 m", "meaning": "Petrol in 100 m", "ground": "#14508c", "ink": "#f4f6f4", "trim": "#f4f6f4"},
]

## Built from PLACES by all_words(), so a place name is typed once.
const WELCOME := "உங்களை அன்புடன் வரவேற்கிறது" ## "<place> welcomes you with love"
const BEND := "வளைவு" ## bend; one board without a number, RoadSigns.Batch.bend(3, 14, ...) lays "3/14" over it
const KM := "கி.மீ"

## What each old text of scenery.gd and venues.gd becomes.
const REPLACES: Dictionary[String, String] = {
	"MOXLEY'S AXLE BUTTER": "ad_oil", "DENTED MOON MOTEL": "ad_space", "LUNG DUST TYRES": "ad_tyre", "BRISKET & SON BAIL": "ad_cement",
	"STATIC HILL RADIO": "ad_radio", "OLD GRUDGE COFFEE": "ad_coffee", "NINE TOE BOOTS": "ad_paint", "CALDER MUTUAL": "ad_space",
	"PUDDLE JUMP COLA": "ad_soda", "HARLAN'S USED TEETH": "ad_paint",
	"THE MILE": "line_start", "FINISH": "line_finish", "chevron": "bend_arrow_right", "chevron_left": "bend_arrow_left",
	"BAR": "blade_meals", "PAWN": "blade_flower", "DINER": "blade_meals", "LAUNDRY": "blade_laundry", "KEYS CUT": "blade_tyre", "OPEN LATE": "blade_tea",
	"NOODLES": "blade_meals", "TYRES": "blade_tyre", "BARBER": "blade_barber", "PIES": "blade_tea",
	"BREAD": "blade_tea", "FOOD": "blade_fruit", "BOOKS": "blade_books", "CLOTHES": "blade_cloth", "TO LET": "blade_pharmacy",
	"HOTEL": "tall_meals", "ROOMS": "tall_lodge", "POOL": "tall_sweets", "DANCE": "tall_cloth", "TOOLS": "tall_pharmacy",
	"SALTPAN 12": "road_saltpan_1", "LAST WATER 40": "road_saltpan_2", "DRY SPOKE 8": "road_saltpan_3", "BONEYARD RD": "road_saltpan_4",
	"CUTTER'S GORGE": "road_cutter_1", "OLD QUARRY 6": "road_cutter_2", "REDWALL PASS": "road_cutter_3", "RIM ROAD": "road_cutter_4",
	"PINE HOLLOW": "road_pinehollow_1", "SAWMILL RD 3": "road_pinehollow_2", "CAMP TINDER 9": "road_pinehollow_3", "LOOKOUT 5": "road_pinehollow_4",
	"GULL COAST": "road_gullcoast_1", "LANTERN BAY 7": "road_gullcoast_2", "NORTH STRAND 15": "road_gullcoast_3", "CHANDLER POINT": "road_gullcoast_4",
	"FOUNDRY ST": "road_ironside_2", "DOCK 9": "road_ironside_3", "IRONSIDE CTR": "road_ironside_1", "MILL BRIDGE": "road_ironside_4",
}


## The full list, with the boards that only differ by place or number written out.
static func all_words() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for w: Dictionary in WORDS:
		out.append(w.duplicate(true))
	for v: String in PLACES:
		out.append({"id": "welcome_" + v, "kind": "welcome", "look": "stone", "venue": v, "size": [2.4, 1.2], "ta": PLACES[v][0], "en": "WELCOME TO " + String(PLACES[v][1]),
				"tag_ta": WELCOME, "tag_en": "", "meaning": "%s welcomes you with love" % String(PLACES[v][1]).capitalize(), "ground": "#f3cf4b", "ink": "#15324f", "trim": "#1c5a8a"})
	for v: String in PLACES:
		out.append({"id": "km_" + v, "kind": "stone", "look": "stone", "venue": v, "size": [0.46, 0.92], "ta": PLACES[v][0], "en": PLACES[v][1],
				"tag_ta": KM, "tag_en": "", "meaning": "Kilometre stone; the number is laid over it", "ground": "#efeada", "ink": "#16181a",
				"trim": "#1d7a45" if v in ["saltpan", "gullcoast"] else ("#22242a" if v == "ironside" else "#e9b21c")})
	out.append({"id": "bend", "kind": "bend", "look": "road", "venue": "pinehollow", "size": [0.9, 0.6], "ta": BEND,
			"en": "BEND", "meaning": "Bend; the number is laid over it", "ground": "#f2b90f", "ink": "#141414"})
	for set_name: String in ["light", "dark"]:
		for ch: String in "0123456789/":
			out.append({"id": "num_%s_%s" % [set_name, "of" if ch == "/" else ch], "kind": "digit", "look": "ink", "size": [0.12, 0.18], "ta": ch, "en": "",
					"meaning": "Loose number for stones and boards", "ground": "", "ink": "#f4f2ea" if set_name == "light" else "#16181a"})
	for w: Dictionary in out:
		w["owner_checked"] = false
	return out


static func find(id: String) -> Dictionary:
	for w: Dictionary in all_words():
		if w["id"] == id:
			return w
	return {}


static func of_kind(kind: String) -> Array[String]:
	var out: Array[String] = []
	for w: Dictionary in all_words():
		if w["kind"] == kind:
			out.append(w["id"])
	return out
