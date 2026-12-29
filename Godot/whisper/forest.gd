extends Node2D
const Duel = preload("res://whisper/duel.gd")
const Fighter = preload("res://whisper/fighter.gd")
const Sound = preload("res://whisper/sound.gd")
const KEYS := {
	KEY_A:"left",KEY_LEFT:"left",KEY_D:"right",KEY_RIGHT:"right",
	KEY_W:"jump",KEY_UP:"jump",KEY_SPACE:"jump",KEY_S:"down",KEY_DOWN:"down",
	KEY_J:"attack",KEY_L:"guard",KEY_K:"dodge",KEY_SHIFT:"dodge",
	KEY_ESCAPE:"pause",KEY_P:"pause",KEY_F1:"guide",KEY_M:"mute",KEY_V:"reduce",
	KEY_F11:"fullscreen",KEY_ENTER:"confirm",KEY_KP_ENTER:"confirm",KEY_R:"again",KEY_TAB:"watch"
}
var world:=SubViewport.new()
var stage:=Node2D.new()
var terrain:=preload("res://whisper/grove.gd").new()
var hero:=Fighter.new()
var rival:=Fighter.new()
var steel:=preload("res://whisper/blade_light.gd").new()
var glaive:=preload("res://whisper/blade_light.gd").new()
var cinders:=preload("res://whisper/cinders.gd").new()
var effects:=preload("res://whisper/effects.gd").new()
var ui:=preload("res://whisper/interface.gd").new()
var sound:=Sound.new()
var screen:=TextureRect.new()
var lens:=ShaderMaterial.new()
var d:Duel
var held := {}
var taps := []
var base_mode := "title"
var last_menu := "title"
var last_index := 0
var test := false
var capturing := false
var leaving := false
var shadows:=Node2D.new()

func _ready() -> void:
	var window:=get_window()
	window.title="森之语"
	get_tree().auto_accept_quit=false
	capturing=not Engine.get_write_movie_path().is_empty()
	test=capturing or DisplayServer.get_name()=="headless" or OS.get_cmdline_args().has("--script") or "--test" in OS.get_cmdline_user_args()
	window.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_size=Vector2i(1280,720)
	if not test and not window.is_embedded() and window.mode==Window.MODE_WINDOWED:
		var bounds:=DisplayServer.screen_get_usable_rect(window.current_screen)
		var scale_factor:=minf((bounds.size.x-60)/1280.0,(bounds.size.y-104)/720.0)
		var factor:=minf(2 if DisplayServer.screen_get_scale(window.current_screen)>=2 else 1,scale_factor)
		if factor>0.55:
			window.size=Vector2i(1280*factor,720*factor)
			window.position=bounds.position+(bounds.size-window.size)/2
	if not test:window.min_size=Vector2i(800,450)
	Engine.max_fps=60
	world.size=Vector2i(688,408)
	world.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	world.canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(world)
	world.add_child(stage)
	stage.add_child(terrain)
	stage.add_child(shadows)
	shadows.draw.connect(_shadow)
	rival.enemy=true
	stage.add_child(rival)
	stage.add_child(cinders)
	stage.add_child(glaive)
	stage.add_child(steel)
	stage.add_child(hero)
	stage.add_child(effects)
	screen.size=Vector2(1280,720)
	screen.texture=world.get_texture()
	screen.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lens.shader=preload("res://whisper/refraction.gdshader")
	screen.material=lens
	add_child(screen)
	add_child(ui)
	add_child(sound)
	reset("watch" if "--watch" in OS.get_cmdline_user_args() else "title")

func _return_from_panel(index:int) -> void:
	ui.change(last_menu,index)
	sound.hold(last_menu=="pause")
	_clear_keys()

func _shadow() -> void:
	for point:Vector2 in [d.p,d.e]:
		var y:float=284
		if point.x<166 and point.y<=180:y=180
		if point.x>711 and point.y<=209:y=209
		var weight:=clampf(1-(y-point.y)/162.0,0.22,1.0)
		if point==d.e:weight*=1-smoothstep(1.4,1.86,d.death_age)
		if weight<0.01:continue
		shadows.draw_set_transform(Vector2(point.x,y-1),0,Vector2(1,0.17))
		shadows.draw_circle(Vector2.ZERO,24*weight,Color(0.02,0.04,0.06,0.58*weight))

func _clear_keys() -> void:
	held.clear()
	taps.clear()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func reset(mode:String) -> void:
	_clear_keys()
	sound.clear()
	d=Duel.new()
	steel.reset()
	glaive.reset()
	cinders.reset()
	effects.bind(d)
	ui.d=d
	d.cue.connect(sound.play)
	if mode=="title":
		d.p.x=380
		d.e.x=607
		d.camera.x=175
	elif mode=="watch":d.watch()
	ui.change(mode)
	base_mode=mode
	sync()

func _notification(what:int) -> void:
	if not is_node_ready():return
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()
		return
	if test:return
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_keys()
		if ui.mode in ["live","watch"]:_command("pause")

func _quit() -> void:
	if leaving:return
	leaving=true
	sound.shutdown()
	await get_tree().create_timer(0.13).timeout
	get_tree().quit()

func _input(ev:InputEvent) -> void:
	if not d or leaving:return
	if ev is InputEventMouseMotion:
		var item:=ui.at(ev.position)
		if item>=0:ui.selection=item
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if item>=0 else Input.CURSOR_ARROW)
		return
	var action:=""
	if ev is InputEventMouseButton:
		if ev.button_index==MOUSE_BUTTON_LEFT:
			var item:=ui.at(ev.position)
			if item>=0 and ev.pressed:
				_command(ui.commands()[item])
				return
			action="attack"
		elif ev.button_index==MOUSE_BUTTON_RIGHT:action="guard"
		else:return
	elif ev is InputEventKey and not ev.echo:
		var key:Key=ev.physical_keycode if KEYS.has(ev.physical_keycode) else ev.keycode
		if ev.pressed and ui.mode in ["pause","title","end","watched"]:
			if key in [KEY_LEFT,KEY_UP,KEY_A,KEY_W,KEY_DOWN,KEY_RIGHT,KEY_D,KEY_S]:
				var offset:=-1 if key in [KEY_LEFT,KEY_UP,KEY_A,KEY_W] else 1
				ui.selection=posmod(ui.selection+offset,ui.commands().size())
				sound.play("select")
				return
		if not KEYS.has(key):return
		action=KEYS[key]
		if key==KEY_SPACE and ui.mode!="live":action="confirm"
	else:return
	if not ev.pressed:
		held.erase(action)
		return
	if action in ["left","right","jump","down","attack","guard","dodge"]:
		if ui.mode=="live":
			held[action]=true
			if not action in ["left","right","down"]:taps.append(action)
		return
	_command(action)

func _command(action:String) -> void:
	var mode:String=ui.mode
	if action=="confirm":
		if mode=="watch":action="play"
		elif mode=="live":return
		else:action=ui.commands()[ui.selection]
	if mode=="guide" and action in ["pause","guide"]:action="back"
	if action=="pause" and mode=="pause":action="resume"
	if action=="pause" and mode in ["end","watched"]:action="home"
	match action:
		"play":reset("live")
		"watch","watch_again":reset("watch")
		"again":reset("watch" if mode=="pause" and base_mode=="watch" else "live")
		"home":reset("title")
		"guide":
			last_menu=mode
			last_index=ui.selection
			ui.change("guide")
			_clear_keys()
			sound.hold(true)
		"back":_return_from_panel(last_index)
		"pause":
			if mode=="title":_quit()
			else:
				ui.change("pause")
				sound.hold(true)
				_clear_keys()
		"resume":
			_clear_keys()
			ui.change(base_mode)
			sound.hold(false)
		"mute":
			ui.muted=not ui.muted
			sound.muted=ui.muted
			ui.notice("已静音" if ui.muted else "声音开启")
		"reduce":
			ui.reduced=not ui.reduced
			effects.reduced=ui.reduced
			ui.notice("震动与闪光已减弱" if ui.reduced else "标准动效")
		"fullscreen":
			var win:=get_window()
			win.mode=Window.MODE_FULLSCREEN if win.mode!=Window.MODE_FULLSCREEN else Window.MODE_WINDOWED
	if not action in ["watch","watch_again","mute","reduce","fullscreen"]:sound.play("select")
	ui.queue_redraw()

func _physics_process(dt:float) -> void:
	if leaving:return
	ui.tick+=dt
	ui.toast_t=maxf(0,ui.toast_t-dt)
	ui.queue_redraw()
	if ui.mode=="title":
		d.time+=dt
		d.elapsed+=dt
		d.sim_delta=dt
	elif ui.mode in ["live","watch"]:
		d.tick(dt,float(held.has("right"))-float(held.has("left")),held,taps)
		ui.update_health(dt)
		if capturing and ui.mode=="watch" and d.elapsed>=11.58:sound.shutdown()
		taps.clear()
		if ui.mode=="watch" and d.elapsed>=11.67:
			if not capturing:ui.change("watched")
		elif ui.mode=="live" and (d.death_age>2.25 or (d.outcome=="loss" and d.ending>1.36)):
			_clear_keys()
			ui.change("end")
	else:return
	sync()

func sync() -> void:
	var offset:=Vector2.ZERO if ui.reduced else d.camera_kick()
	var camera:=(d.camera+offset).round()
	ui.camera=camera
	stage.position=Vector2(24,24)-camera
	terrain.show_frame(d.camera,d.time)
	shadows.queue_redraw()
	var flash:=0.24 if ui.reduced else 1.0
	hero.position=d.p.round()
	rival.position=d.e.round()
	rival.stride_speed=d.dash_speed*d.ef
	var contact:=d.cut_pressure()
	hero.wound=d.hero_wound
	hero.force_dir=d.wound_dir
	hero.flinch=smoothstep(0,.047,d.wound_age)*(1.0-smoothstep(.082,.15,d.wound_age))
	rival.wound=d.enemy_wound
	rival.wound_phase=clampf((d.cut_age-d.cut_span)/(.29 if d.cut_index>=2 else .14),0,1) if d.cut_index>=0 else 1.0
	hero.stroke=d.cut_index
	hero.pressure=contact if d.cut_melee else 0.0
	rival.stroke=d.cut_index
	rival.force_dir=d.cut_direction
	rival.pressure=contact
	rival.fade_body(d.death_age,ui.reduced)
	hero.pose(d.pstate,d.phase,d.face,d.time,minf(1,d.imbue*4),d.pflash*9*flash)
	rival.pose(d.estate,d.ep,d.ef,d.time,minf(1,d.burn*2),d.eflash*9*flash)
	hero.modulate.a=0.61 if d.invulnerable>0 and d.pstate=="dodge" else 1.0
	effects.update_fx(rival,hero)
	glaive.follow(d,rival,ui.reduced)
	cinders.update_fire(d)
	steel.follow(d,hero,ui.reduced)
	lens.set_shader_parameter("origin",effects.wave_origin-camera)
	lens.set_shader_parameter("age",clampf(1.0-d.ripple/0.42,0,1))
	lens.set_shader_parameter("clear_radius",96.0 if d.cut_index>=2 else 46.0)
	lens.set_shader_parameter("strength",0.0 if ui.reduced else d.shock_scale)
	lens.set_shader_parameter("hurt",d.pflash*flash*9)
	lens.set_shader_parameter("pivot",d.cut_origin-camera)
	lens.set_shader_parameter("push",0.0 if ui.reduced or d.cut_index<2 else contact*0.019)
