extends CanvasLayer

signal changed(minutes: float, stars: float, clouds: float, light: float)
var world := PanelContainer.new()
var help := PanelContainer.new()
var cover := ColorRect.new()
var bar := ProgressBar.new()
var phase := Label.new()
var progress_text := ""
var controls: Array[HSlider] = []
var labels: Array[Label] = []
var titles := ["Time", "Stars", "Clouds", "Ground light"]
var defaults := [0, 30, 10, 100]

func card(panel: PanelContainer) -> VBoxContainer:
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -304
	panel.offset_right = -20
	panel.offset_top = 66
	panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101a2bf5")
	style.set_corner_radius_all(12)
	style.set_content_margin_all(18)
	style.border_color = Color("334460")
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel",style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",9)
	panel.add_child(box)
	return box

func button(title: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.custom_minimum_size = Vector2(40,40)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(action)
	return btn

func toggle(target: PanelContainer) -> void:
	var opening := not target.visible
	close()
	target.visible = opening

func close() -> void:
	world.hide()
	help.hide()

func _ready() -> void:
	var menu := HBoxContainer.new()
	add_child(menu)
	menu.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu.offset_left = -170
	menu.offset_right = -20
	menu.offset_top = 16
	menu.alignment = BoxContainer.ALIGNMENT_END
	menu.add_child(button("   World   ",toggle.bind(world)))
	menu.add_child(button("?",toggle.bind(help)))
	var guide := Label.new()
	guide.text = "CONTROLS\n\nClick   Look around\nEsc     Release mouse / close\nWASD   Move\nShift   Jog / descend\nSpace ×2   Toggle flight\nSpace   Ascend in flight\nF   Face the show\nG   Edit with separate camera\nTab   Free look / move show\nWASD + Q/E   Fly in edit mode\nX Y Z   Axis / Shift + axis   Plane\nShift   Precision / Ctrl   Snap\nEnter   Apply / Esc   Cancel\nAlt G   Reset show position\nCtrl Z / Ctrl Shift Z   Undo / redo\nP   Pause / resume\nR   Replay\nI   Import .blend"
	card(help).add_child(guide)
	var box := card(world)
	for i in titles.size():
		var label := Label.new()
		box.add_child(label)
		labels.append(label)
		var slider := HSlider.new()
		slider.focus_mode = Control.FOCUS_NONE
		slider.max_value = [1439,100,100,200][i]
		slider.step = 1
		slider.value = defaults[i]
		slider.custom_minimum_size = Vector2(240,22)
		box.add_child(slider)
		controls.append(slider)
		slider.value_changed.connect(refresh)
	box.add_child(button("Reset to midnight",reset))
	refresh()
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.color = Color("070e1d")
	var center := CenterContainer.new()
	cover.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack := VBoxContainer.new()
	center.add_child(stack)
	stack.add_theme_constant_override("separation",14)
	var heading := Label.new()
	heading.text = "GroundView"
	heading.add_theme_font_size_override("font_size",32)
	stack.add_child(heading)
	bar.custom_minimum_size = Vector2(360,8)
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("74dbef")
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill",fill)
	stack.add_child(bar)
	phase.add_theme_color_override("font_color",Color("adcae4"))
	stack.add_child(phase)

func refresh(_value := 0.0) -> void:
	var minutes := int(controls[0].value)
	labels[0].text = "Time     %02d:%02d" % [floori(minutes / 60.0), minutes % 60]
	for i in range(1,4):
		labels[i].text = "%s     %d%%" % [titles[i],controls[i].value]
	changed.emit(minutes,controls[1].value/100,controls[2].value/100,controls[3].value/100)

func reset() -> void:
	for i in controls.size():
		controls[i].set_value_no_signal(defaults[i])
	refresh()

func progress(percent: float, title: String) -> void:
	cover.show()
	bar.value = percent
	progress_text = "%3d%%    %s" % [percent,title]
	phase.text = progress_text

func _process(_delta: float) -> void:
	if cover.visible and bar.value<100:
		phase.text = progress_text + ".".repeat(int(Time.get_ticks_msec()/250.0)%4)

func finish() -> void:
	var tween := create_tween()
	tween.tween_property(cover,"modulate:a",0.0,0.25)
	await tween.finished
	cover.hide()
	cover.modulate.a = 1.0
