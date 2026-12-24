class_name PauseScreen
extends UIScreen


func build() -> void:
	var roam := ui.roaming()
	frame("Paused", Color(UIKit.NIGHT, 0.82))
	body.add_child(UIKit.spacer(0, 10))
	var menu := UIKit.vbox(8)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu.custom_minimum_size.x = 520
	first_focus = RoadButton.make("Back to the road" if roam else "Back to the race", back, "", 40)
	menu.add_child(first_focus)
	menu.add_child(RoadButton.make("Start again" if roam else "Start the race again", func() -> void: ui.restart.emit(), "", 40))
	menu.add_child(RoadButton.make("Options", ui.show_options, "", 40))
	menu.add_child(RoadButton.make("Leave" if roam else "Leave the race", _leave, "", 40))
	body.add_child(menu)
	UIKit.chain(menu.get_children())
	body.add_child(UIKit.spacer(0, 0, true))
	footer(true)


func _leave() -> void:
	if ui.roaming():
		ui.quit_to_menu.emit()
		return
	ui.ask("Leave the race?", "You keep your cash, but this race will not count.", [
		["Keep racing", Callable()], ["Leave", func() -> void: ui.quit_to_menu.emit()]])


func back() -> void:
	ui.resume.emit()
