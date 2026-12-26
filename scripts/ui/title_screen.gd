class_name TitleScreen
extends UIScreen


func build() -> void:
	frame("", Color.TRANSPARENT)
	var stage := StudioStage.new()
	stage.look_offset = Vector2(-0.85, 0.05)
	stage.distance = 6.4
	add_child(UIKit.full(stage))
	move_child(stage, 0)
	stage.show_bike(Save.current_bike)
	body.add_child(MileLogo.make(118))
	body.add_child(UIKit.label("The Five Lands Run. Eight riders, three tiers, one bad road after another.", 28, UIKit.MUTED))
	body.add_child(UIKit.spacer(0, 0, true))
	var menu := UIKit.vbox(8)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu.custom_minimum_size.x = 460
	first_focus = RoadButton.make("Keep racing" if Save.has_progress() else "Start racing", ui.show_venues, "", 40)
	menu.add_child(first_focus)
	menu.add_child(RoadButton.make("Free roam", ui.show_roads, "", 40))
	menu.add_child(RoadButton.make("Garage", ui.show_garage, "", 40))
	menu.add_child(RoadButton.make("Options", ui.show_options, "", 40))
	menu.add_child(RoadButton.make("Credits", ui.show_credits, "", 40))
	menu.add_child(RoadButton.make("Quit", func() -> void: ui.quit_game.emit(), "", 40))
	body.add_child(menu)
	UIKit.chain(menu.get_children())
	if Save.load_note != "":
		body.add_child(UIKit.label(Save.load_note, 24, UIKit.CORAL))
	footer(false)
