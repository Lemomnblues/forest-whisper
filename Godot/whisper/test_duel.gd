extends SceneTree
## 引擎/Godot.app/Contents/MacOS/Godot --headless --path Godot --script res://whisper/test_duel.gd
## 近身用例只调初始站位。胜负用例从默认出生点起步，不改状态和伤害。
const Duel = preload("res://whisper/duel.gd")
const DT := 1.0 / 60.0
var passed := 0
var failed := 0
var d: Duel
var cues: Array[String] = []
var swings: Array[int] = []
var strikes: Array[int] = []
var effects: Array[String] = []
var beats: Dictionary = {}

func _initialize() -> void:
	_run_tests.call_deferred()

func _run_tests() -> void:
	for test in ["test_stamina", "test_footwork", "test_blessing", "test_dodge", "test_guard",
			"test_riposte", "test_return_wave", "test_pursuit", "test_pressure",
			"test_loss", "test_win", "test_rehearsal","test_contact","test_wounds","test_stances",
			"test_blade_path", "test_flash_contact", "test_thrust_approach", "test_blade_fire", "test_hair_motion",
			"test_gold_hero", "test_health_trail", "test_health_hud", "test_portrait"]:
		if call(test) != true:
			failed += 1
			push_error("FAIL %s did not complete" % test)
	print("Whisper: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error("FAIL " + label)

func start(x := 250.0) -> void:
	d = Duel.new()
	d.p.x = x
	cues.clear()
	swings.clear()
	strikes.clear()
	effects.clear()
	beats.clear()
	d.cue.connect(func(id:String, variant:int):
		cues.append(id)
		if not beats.has(id): beats[id] = []
		beats[id].append(d.elapsed)
		if id == "swing": swings.append(variant)
		if id == "hit": strikes.append(variant))
	d.effect.connect(func(id:String, _at:Vector2, _dir:int, _strength:float): effects.append(id))

func advance(frames:int, axis:=0.0, held:Dictionary={}) -> void:
	for i in frames:
		d.tick(DT,axis,held,[])

func test_stamina() -> bool:
	start(42.0)
	var clean := true
	for i in 70:
		advance(1,0,{"attack":true} if i<38 else {})
		clean = clean and d.stop==0 and d.impulse==0
		if i==37: check(d.pstate=="slash3" and d.stamina==54, "third swing costs 46 in total")
	check(clean, "no freeze or impulse on any frame of a missed three-hit chain")
	check(swings==[1,2,3] and d.pstate=="idle", "holding attack links all three, releasing stops")
	check(d.hits==0 and d.stop==0 and not cues.has("hit"), "misses do not cause hit-stop or damage")
	advance(100)
	check(d.stamina==100, "stamina recovers to the cap")
	d.tick(DT,0,{},["attack"])
	advance(105,0,{"attack":true})
	check(d.stamina<13 and d.stamina>=0 and swings.size()==9, "low stamina prevents a seventh swing")
	return true

func test_footwork() -> bool:
	start()
	d.tick(DT,-1,{},["jump"])
	advance(24,-1)
	check(d.pstate=="jump" and d.p.y<180, "jump clears the bridge")
	advance(35,-1)
	var before_drop := cues.count("land")
	check(d.p.y==180 and d.pstate=="run", "land on one-way platform")
	d.tick(DT,0,{"down":true},["jump"])
	advance(34)
	check(d.p.y==Duel.GROUND and cues.count("jump")==1 and cues.count("land")==before_drop+1, "drop through and land")
	start(593)
	for i in 60:
		if d.estate=="thrust" and d.ep>0.30: break
		advance(1)
	d.tick(DT,1,{},["dodge"])
	check(d.pstate=="dodge" and d.invulnerable>0 and d.stamina==78, "dodge start and cost")
	advance(24)
	check(d.hp==100 and d.p.x>d.e.x and d.invulnerable==0 and cues.count("dodge")==1, "roll through a thrust and end invulnerability")
	return true

func test_blessing() -> bool:
	start()
	d.tick(DT,0,{},["enchant"])
	check(d.pstate=="idle" and d.stamina==100 and d.imbue==0, "retired enchant tap does nothing")
	advance(75,0,{"enchant":true})
	check(d.imbue==0 and not cues.has("enchant") and not effects.has("bless"), "holding the old key never lights the blade")
	start(593)
	for i in 60:
		if d.estate=="thrust" and d.ep>=0.33: break
		advance(1)
	d.tick(DT,0,{"guard":true},["guard"])
	for i in 15:
		if d.parries>0: break
		advance(1,0,{"guard":true})
	check(is_equal_approx(d.imbue,7.0) and cues.count("enchant")==1 and effects.count("bless")==1, "perfect guard ignites the blade for seven seconds")
	var lit := d.time
	for i in 180:
		if d.estate in Duel.MOVES and d.ep>=0.32: break
		advance(1)
	d.tick(DT,1,{},["dodge"])
	for i in 10:
		if d.perfect_dodges>0: break
		advance(1)
	check(d.perfect_dodges==1 and is_equal_approx(d.imbue,7.0-(d.time-lit)), "precision dodge preserves an existing blessing without refreshing it")
	for i in 600:
		if d.time-lit>=6.92: break
		advance(1,0,{"guard":true})
	check(d.imbue>0 and d.imbue<0.10, "fire duration follows simulation time through hit-stop")
	advance(18,0,{"guard":true})
	check(d.imbue==0 and cues.count("enchant")==1, "ordinary blocks do not refresh the flame")
	return true

func test_dodge() -> bool:
	start()
	d.tick(DT,-1,{},["dodge"])
	check(is_equal_approx(d.invulnerable,0.285), "ordinary roll has 285 ms of invulnerability")
	advance(17)
	check(d.invulnerable>0 and d.perfect==0, "roll without an incoming hit gives no counter")
	advance(1)
	check(d.invulnerable==0, "ordinary invulnerability ends by the eighteenth step")
	# The projectile intersects this roll after the 150 ms precision window.
	start()
	for i in 180:
		if d.bolt_speed!=0 and d.bolt.x-d.p.x<210: break
		d.tick(DT,0 if d.engaged else 1,{},[])
	d.tick(DT,1,{},["dodge"])
	var began := d.time
	for i in 20:
		if d.bolt_speed==0: break
		advance(1)
	check(d.bolt_speed==0 and d.time-began>0.15 and d.invulnerable>0, "late bolt contact is inside ordinary dodge frames")
	check(d.hp==100 and d.perfect_dodges==0 and d.perfect==0, "late contact avoids damage without granting a counter")
	for ranged in [false,true]:
		start(250 if ranged else 593)
		var label := "projectile" if ranged else "melee"
		for i in 180:
			if ranged and d.bolt_speed!=0 and d.bolt.x-d.p.x<67: break
			if not ranged and d.estate=="thrust" and d.ep>=0.33: break
			d.tick(DT,0 if d.engaged or not ranged else 1,{},[])
		d.tick(DT,1,{},["dodge"])
		began=d.time
		for i in 10:
			if d.perfect_dodges>0: break
			advance(1)
		check(d.perfect_dodges==1 and d.perfect>0 and d.time-began<=0.1501, "%s precision dodge opens the riposte window" % label)
		check(d.pstate=="dodge" and d.imbue==0 and d.hp==100 and d.parries==0, "%s dodge gives no guard blessing" % label)
		d.tick(DT,0,{},["attack"])
		for i in 24:
			if d.pstate!="dodge": break
			advance(1)
		var age := d.time-began
		check(d.pstate=="counter" and d.perfect==0 and age>=0.37*0.37 and age<0.18, "buffered %s counter cancels the roll at 37 percent" % label)
		for i in 75:
			if d.hits>0: break
			advance(1)
		check(d.hits==1 and d.burn==0 and cues.count("counter")==1 and not cues.has("enchant"), "%s dodge riposte lands without fire" % label)
	return true

func test_guard() -> bool:
	start(593)
	d.tick(DT,0,{"guard":true},["guard"])
	for i in 90:
		if d.blocks>0: break
		advance(1,0,{"guard":true})
	check(d.blocks==1 and d.parries==0 and d.hp==100 and d.stamina==84, "early guard blocks at a stamina cost")
	check(d.stop>0 and d.perfect==0 and d.imbue==0 and cues.count("block")==1, "ordinary block gives no riposte")
	for i in 1200:
		if d.pstate=="stun": break
		advance(1,0,{"guard":true})
	check(d.pstate=="stun" and d.stamina==0 and cues.count("break")==1, "holding guard exhausts stamina and breaks guard")
	check(d.hp==92, "breaking guard inflicts 8 HP damage")
	var waited := false
	for i in 200:
		advance(1,0,{"guard":true})
		if d.pstate=="guard": break
		if d.pstate=="idle" and d.stamina<12 and not d.guarding:
			waited=true
	check(waited and d.pstate=="guard" and d.stamina>=12, "held guard only resumes with sufficient stamina")
	return true

func test_riposte() -> bool:
	start(593)
	for i in 60:
		if d.estate=="thrust" and d.ep>=0.33: break
		advance(1)
	d.tick(DT,0,{},["guard"])
	for i in 15:
		if d.parries>0: break
		advance(1)
	check(d.parries==1 and d.hp==100 and d.imbue>0 and d.perfect>0, "timed guard grants blessing and riposte")
	check(d.stop>0.14 and d.ripple>0.40 and d.impulse>0 and cues.count("wave")==1, "perfect parry launches wave, shake and freeze")
	var clock := d.time
	var hero := d.p
	var rival := d.e
	var wave := d.ripple
	var ticks := 0
	while d.stop>0.00001 and ticks<20:
		d.tick(DT,0,{},["attack"] if ticks==0 else [])
		ticks+=1
	check(ticks==9 and d.time==clock and d.p==hero and d.e==rival, "parry freezes both fighters for nine ticks")
	check(d.ripple<wave and d.buffer.has("attack"), "shock travels and input survives hit-stop")
	for i in 45:
		if d.hits>0: break
		advance(1)
	check(d.pstate=="counter" and d.hits==1 and d.perfect==0 and cues.count("counter")==1, "buffered press becomes a single riposte")
	check(cues.count("wave")==2 and effects.count("counter")==1 and d.stop>0.1, "riposte creates second impact and shockwave")
	check(is_equal_approx(d.burn,2.2) and Duel.EMAX-d.enemy_hp>Duel.POWER[3], "flaming riposte adds damage and ignites")
	var hp_after_cut := d.enemy_hp
	advance(20)
	check(d.hits==1 and d.enemy_hp<hp_after_cut, "burn ticks independently of weapon contacts")
	return true

func test_return_wave() -> bool:
	start()
	for i in 180:
		if d.bolt_speed!=0 and absf(d.bolt.x-d.p.x)<67: break
		d.tick(DT,0 if d.engaged else 1,{},[])
	d.tick(DT,0,{},["guard"])
	for i in 15:
		if d.parries>0: break
		advance(1)
	check(d.parries==1 and d.bolt_speed==0 and d.hp==100, "timed guard deflects the opening bolt")
	d.tick(DT,0,{},["attack"])
	for i in 60:
		if d.wave_speed!=0: break
		advance(1)
	check(d.wave_speed>0 and d.hits==0 and d.e.x-d.p.x>Duel.REACH[3], "distant counter launches a travelling wave")
	var launch := d.return_wave.x
	advance(2)
	check(d.return_wave.x>launch and d.enemy_hp==Duel.EMAX, "counter wave must travel before impact")
	advance(50)
	check(d.wave_speed==0 and d.hits==1 and d.enemy_hp<Duel.EMAX and effects.count("counter")==1, "ranged riposte hits once and dissipates")
	return true

func test_pursuit() -> bool:
	start()
	var closed := false
	var withdrew := false
	var facing := true
	var contacts: Array[float] = []
	var moves: Array[String] = []
	for i in 420:
		d.tick(DT,0 if d.engaged else 1,{"guard":true} if d.engaged else {},[])
		if absf(d.dash_speed)>300:
			closed = closed or d.ef*d.dash_speed>0
			withdrew = withdrew or d.ef*d.dash_speed<0
			facing = facing and (d.p.x-d.e.x)*d.ef>0
		if d.blocks>contacts.size():
			contacts.append(d.elapsed)
			moves.append(d.estate)
		if d.blocks>=6: break
	check(closed and withdrew and facing, "foe dashes forward and back while facing the player")
	check(contacts.size()==6 and contacts[1]-contacts[0]<0.68, "foe follows the bolt quickly")
	check(moves.slice(-3)==["sweep","sweep","thrust"], "a double sweep leads into a thrust")
	check(contacts.size()==6 and contacts[4]-contacts[3]>=0.36 and contacts[4]-contacts[3]<=0.46, "quick follow-up at combat speed")
	check(contacts.size()==6 and contacts[3]-contacts[2]>=0.70, "recovery window between strings")
	return true

func test_pressure() -> bool:
	start()
	var guarded := false
	var answered := false
	for i in 320:
		var held := {"attack":true} if absf(d.e.x-d.p.x)<104 else {}
		d.tick(DT,1 if d.e.x>d.p.x else -1,held,[])
		guarded = guarded or (d.estate=="guard" and effects.has("block"))
		if guarded and d.estate in Duel.MOVES:
			answered=true
			break
	check(guarded and d.blocks==0, "foe guards against repeated close attacks")
	check(answered and d.hp>0, "foe attacks after a successful block")
	return true

func test_loss() -> bool:
	start()
	for i in 900:
		if not d.outcome.is_empty(): break
		d.tick(DT,0 if d.engaged else 1,{},[])
	check(d.outcome=="loss" and d.hp==0 and d.pstate=="dead", "unguarded approach leads to defeat")
	advance(100,1,{"attack":true})
	check(d.phase==1 and d.hits==0 and cues.count("death")==1, "death settles, attack input is ignored")
	return true

func test_win() -> bool:
	start()
	var guard_sent := false
	var burns: Array[float] = []
	var light := Vector2.ZERO
	var heavy := Vector2.ZERO
	for i in 1200:
		if not d.outcome.is_empty(): break
		var taps := []
		var held := {}
		var incoming := (d.bolt_speed!=0 and absf(d.bolt.x-d.p.x)<67) or (d.estate in Duel.MOVES and d.ep>=0.33)
		if incoming and not guard_sent:
			taps.append("guard")
		elif d.perfect>0 and d.stop>0.14 and absf(d.e.x-d.p.x)<115:
			taps.append("attack")
		elif d.estate=="stun" or (d.estate=="hurt" and absf(d.e.x-d.p.x)<110):
			held["attack"]=true
		guard_sent=incoming
		d.tick(DT,0 if d.engaged else 1,held,taps)
		if d.hits>burns.size():
			burns.append(d.burn)
			if d.hits==strikes.size() and d.enemy_hp>0:
				if d.pstate=="slash3": heavy=Vector2(d.stop,d.impulse)
				if d.pstate in ["slash1","slash2"]: light=Vector2(d.stop,d.impulse)
	check(light.is_equal_approx(Vector2(4*DT,3.1)), "second swing has a distinct short freeze and impulse")
	check(heavy.is_equal_approx(Vector2(9*DT,6.65)), "third swing has longer hit-stop and stronger impulse before the killing blow")
	check(d.parries>=2 and cues.has("counter") and effects.has("break"), "parry bolt and melee, counter and break posture")
	check(strikes.slice(-3)==[1,2,3], "three consecutive hits land in order before the kill")
	check(d.hits>=4 and d.enemy_hp==0 and d.outcome=="win" and d.hp>0, "win from spawn with combat inputs")
	check(burns.slice(-3)==[0.65,0.65,2.2], "short fire on early swings and strong fire on the finisher")
	check(d.death_age==0 and d.estate=="dead", "fatal contact starts the death clock")
	advance(6)
	check(d.stop>0 and is_equal_approx(d.death_age,0.10), "death clock includes frozen frames")
	advance(36)
	check(absf(d.ep-0.68)<0.02, "foe reaches the ground after 0.70 seconds")
	advance(96)
	check(d.ep==1 and d.estate=="dead" and d.death_age>2.25, "body remains on the ground after the bounce")
	check(cues.count("death")==1 and cues.count("win")==1 and effects.count("finish")==1, "victory sequence emits once")
	return true

func test_rehearsal() -> bool:
	start()
	d.watch()
	var contact_frames := 0
	var flares: Array[float] = []
	for i in 700:
		var prev := d.burn
		d.tick(DT,0,{},[])
		if prev<2.1 and d.burn>=2.1: flares.append(d.elapsed)
		if d.elapsed>=8.23 and d.elapsed<8.44 and d.pstate=="parry" and is_equal_approx(d.phase,0.45):
			contact_frames+=1
	check(contact_frames>=12, "second perfect parry holds its contact pose")
	check(d.parries==2 and d.blocks==7 and d.hits==7, "replay counts both fighters' exchanges")
	check(d.outcome=="win" and d.estate=="dead" and d.ep==1, "replay ends with the enemy down")
	check(flares.size()==2 and absf(flares[0]-5.63)<=DT and absf(flares[1]-9.58)<=DT, "strong flame peaks match the clip")
	check(absf(d.elapsed-d.death_age-9.58)<=DT, "rehearsal death clock starts on the final cut")
	var expected := {"parry":[1.12,8.21], "block":[3.19,4.0,5.17,5.63,6.23,7.10,7.45],
			"hit":[2.56,2.86,4.67,9.01,9.58], "counter":[1.69,8.86], "break":[9.01], "death":[10.28]}
	for id in expected:
		var actual:Array = beats.get(id,[])
		var synced:bool = actual.size()==expected[id].size()
		for j in mini(actual.size(),expected[id].size()):
			synced = synced and absf(actual[j]-expected[id][j])<=DT+0.0001
		check(synced, "replay %s cues within one tick of the clip" % id)
	return true

func test_contact() -> bool:
	for i in 4:
		start(593)
		d.cut(i,false)
		var kick:Vector2=d.camera_kick()
		check(d.cut_index==i and is_equal_approx(kick.length(),Duel.HIT_FORCE[i]),"kick follows strike %d" % i)
		check(d.enemy_wound==["flinch","fold","crumple","stagger"][i],"distinct enemy response %d" % i)
		check(cues.count("weight")==int(i>=2),"only heavy hits get low thump %d" % i)
		var peak:=0.0
		var reversed:=false
		var ticks:=0
		while d.stop>0.00001 and ticks<15:
			advance(1)
			ticks+=1
			peak=maxf(peak,d.cut_pressure())
			reversed=reversed or kick.dot(d.camera_kick())<0
		check(ticks==[3,4,9,10][i] and d.time==0 and reversed,"hit-stop and recoil %d" % i)
		check(peak>0.92 if i>=2 else peak<0.55,"local compression %d" % i)
		d._delay=1
		advance(20)
		check(d.camera_kick().is_zero_approx() and d.cut_pressure()==0,"settle after strike %d" % i)
	start(593)
	d.cut(2,true)
	check(d.cut_index==-1 and d.cut_pressure()==0 and not cues.has("weight") and not effects.has("cut"),"weapon clash stays separate")
	start(593)
	d.cut(2,false)
	d.tick(DT,0,{},["dodge"])
	advance(9)
	check(d.pstate=="dodge" and d.invulnerable>0,"roll buffered through heavy stop")
	return true

func test_wounds() -> bool:
	for kind in ["pierced","crush","graze"]:
		start(593)
		d._incoming(kind=="crush",kind=="graze")
		check(d.hero_wound==kind and d.pstate=="hurt" and d.wound_age==0,"player reaction "+kind)
		advance(5)
		check(d.wound_age>0 and d.time==0,"contact can animate during freeze "+kind)
		advance(21)
		check(d.pstate!="hurt","player recovers from "+kind)
	return true

func test_stances() -> bool:
	var stances=preload("res://whisper/stances.gd")
	for key in stances.TRACKS:
		var track:Array=stances.TRACKS[key]
		var ok:=true
		for point in track:
			var pose:Array=stances.sample(key,point[0],0,false,0)
			for j in 12:
				ok=ok and is_equal_approx(point[j],pose[j])
		check(ok,"continuous key positions "+key)
	return true

# The pose and the trail must agree on both sides even when the attacker lunges.
func test_blade_path() -> bool:
	var path=preload("res://whisper/blade_path.gd")
	var hero:=preload("res://whisper/fighter.gd").new()
	var fx:=preload("res://whisper/blade_light.gd").new()
	root.add_child(hero)
	root.add_child(fx)
	for action:String in path.PATHS:
		var right:=PackedVector2Array()
		for dir in [1,-1]:
			start()
			fx.reset()
			d.pstate=action
			d.sim_delta=DT
			d.face=dir
			d.imbue=7 if dir==1 else 0
			var begin:float=path.BEGIN[action]
			var end:float=path.end_phase(action)
			var aligned:=true
			var smooth:=true
			var hot_seen:=false
			var label:="%s / %d" % [action,dir]
			for i in range(-1,13):
				d.elapsed+=DT
				d.time+=DT
				d.phase=lerpf(begin,end,i/12.0)
				hero.position=d.p+Vector2((i+1)*dir*2,0)
				hero.pose(action,d.phase,dir,d.time,d.imbue,0)
				fx.follow(d,hero,dir==-1)
				var trace:=fx._smear.edge
				if i<0:
					check(trace.is_empty(),"no light before the draw "+label)
					continue
				aligned=aligned and not trace.is_empty() and trace[-1].distance_to(hero.position+hero.tip)<.01
			check(aligned,"current leading edge tracks the actual moving tip "+label)
			var arc:=fx._smear.edge.duplicate()
			for i in range(1,arc.size()):smooth=smooth and arc[i-1].distance_to(arc[i])<10
			check(smooth and arc.size()==fx._smear.STEPS+1,"sub-frame sweep is complete "+label)
			if dir==1:right=arc
			else:
				var mirrored:=arc.size()==right.size()
				for i in mini(arc.size(),right.size()):
					mirrored=mirrored and absf(arc[i].x+right[i].x-d.p.x*2)<.01 and absf(arc[i].y-right[i].y)<.01
				check(mirrored,"mirrored sweep "+action)
			for item in fx._particles:hot_seen=hot_seen or item.hot
			check(hot_seen==(dir==1) and fx._smear.hot==hot_seen,"only lit steel sheds hot particles "+label)
			d.imbue=0
			d.pstate="idle"
			d.face=-dir
			d.phase=0
			hero.position.x+=dir*32
			for i in 52:
				d.elapsed+=DT
				d.time+=DT
				hero.pose("idle",0,-dir,d.time,0,0)
				fx.follow(d,hero,false)
				if i==0:check(arc==fx._smear.edge,"detached edge cannot snap to a turned actor "+label)
			check(fx._smear.edge.is_empty() and fx._particles.is_empty() and fx._wake.is_empty(),"all sparks clear "+label)
	hero.free()
	fx.free()
	return true

func test_flash_contact() -> bool:
	var hero:=preload("res://whisper/fighter.gd").new()
	var enemy:=preload("res://whisper/fighter.gd").new()
	var fx:=preload("res://whisper/effects.gd").new()
	enemy.enemy=true
	root.add_child(hero)
	root.add_child(enemy)
	root.add_child(fx)
	for dir in [1,-1]:
		for style in ["thrust","sweep","chop","perfect","bolt","slash2","slash3"]:
			start()
			fx.bind(d)
			d.face=dir
			d.ef=-dir
			d.e.x=d.p.x+dir*(205 if style=="bolt" else 73)
			var outgoing:bool=style.begins_with("slash")
			var parry:bool=style in ["perfect","bolt"]
			d.pstate=style if outgoing else "guard"
			d.estate="guard" if outgoing else ("thrust" if parry else style)
			if outgoing:d.cut(Duel.ATTACKS.find(style),true)
			else:d.defend(parry)
			hero.position=d.p
			enemy.position=d.e
			hero.pose(d.pstate,.45,dir,d.time,d.imbue,0)
			enemy.pose(d.estate,.45,-dir,d.time,d.burn,0)
			fx.update_fx(enemy,hero)
			var found:=false
			var contact:=Vector2.ZERO
			for item in fx.events:
				if item[0] not in ["perfect","block"]:continue
				contact=item[1]
				var metal:=enemy if outgoing else hero
				var hit:Vector2=item[1]-metal.position-metal.grip
				var delta:=hit.cross((metal.tip-metal.grip).normalized())
				found=absf(delta)<.01 and item[6]==style
			check(found,"guard glint sits on defending weapon %s / %d" % [style,dir])
			if parry:check(fx.wave_origin.is_equal_approx(contact),"shock starts at the glint "+style)
			# Four frames into a held contact, weapons recoil independently of
			# the simulation clock. Neither fighter should change position.
			d.elapsed+=4*DT
			d.ripple=maxf(0,d.ripple-4*DT)
			hero.pose(d.pstate,.45,dir,d.time,d.imbue,0)
			enemy.pose(d.estate,.45,-dir,d.time,d.burn,0)
			fx.update_fx(enemy,hero)
			if style in ["thrust","perfect"]:
				var gap:=enemy.position+enemy.tip-(hero.position+hero.grip.lerp(hero.tip,.43))
				check(enemy.rebound>.95 and gap.length()<6.0,"caught spear stops near the guard "+style)
			if style=="bolt":
				check(enemy.rebound==0,"a distant shot cannot move the spear")
			if style=="slash3":
				check(hero.rebound>.95 and (hero.position+hero.tip).distance_to(contact)<4,"heavy slash rebounds off the shaft")
			if parry:check(fx.wave_origin.is_equal_approx(contact),"shock remains centred in world space "+style)
			check(hero.position==d.p and enemy.position==d.e and d.time==0,"recoil leaves both feet and timers fixed "+style)
			d.elapsed+=1.3
			fx.update_fx(enemy,hero)
			check(fx.events.is_empty(),"flash and shavings expire %s / %d" % [style,dir])
	hero.free()
	enemy.free()
	fx.free()
	return true

func test_thrust_approach() -> bool:
	var enemy:=preload("res://whisper/fighter.gd").new()
	enemy.enemy=true
	root.add_child(enemy)
	for dir in [-1,1]:
		for gap in [37,49,55,72,105,144]:
			var target:=Vector2(315,284)
			enemy.position=target-Vector2(dir*gap,0)
			var clean:=true
			for i in 45:
				enemy.pose("thrust",i*.01,dir,i*DT,0,0)
				var original:=enemy.tip
				enemy.chamber_thrust(target)
				var ahead:float=(target.x-enemy.position.x-enemy.tip.x)*dir
				clean=clean and ahead>=17.99 and enemy.tip.distance_to(enemy.grip)>=28.99
				if gap==144:clean=clean and original==enemy.tip
			check(clean,"spear stays ahead of the body until contact, direction %d distance %d" % [dir,gap])
		enemy.pose("thrust",.45,dir,.8,0,0)
		var full:=enemy.tip
		enemy.chamber_thrust(enemy.position+Vector2(dir*37,0))
		check(enemy.tip==full,"an unblocked thrust completes its travel on contact")
		enemy.pose("thrust",.32,dir,.9,0,0)
		var missed:=enemy.tip
		enemy.chamber_thrust(enemy.position+Vector2(dir*37,-100))
		enemy.chamber_thrust(enemy.position-Vector2(dir*37,0))
		check(enemy.tip==missed,"a thrust cannot track a jump or turn around")
	enemy.free()
	return true

func test_blade_fire() -> bool:
	var hero:=preload("res://whisper/fighter.gd").new()
	var fx:=preload("res://whisper/blade_light.gd").new()
	root.add_child(hero)
	root.add_child(fx)
	start()
	hero.position=d.p
	hero.pose("idle",0,1,0,0,0)
	fx.follow(d,hero,false)
	var flame:=fx._fire
	check(not flame._active and flame._blades.is_empty(),"plain steel has no fire")
	d.defend(true)
	var first:=0.0
	for i in 12:
		d.elapsed+=DT
		d.sim_delta=0
		hero.pose("parry",.45,1,0,1,0)
		fx.follow(d,hero,false)
		if i==2:first=flame._front
	check(first>0 and first<.5 and flame._front==1,"ignition runs down the blade during the freeze")
	check(flame._surge>.9 and not flame._blades.is_empty(),"first parry flares")
	d.pstate="idle"
	d.sim_delta=DT
	var samples:={}
	var plumes:=0
	var escaped:=false
	for i in 80:
		d.time+=DT
		d.elapsed+=DT
		hero.pose("idle",0,1,d.time,1,0)
		fx.follow(d,hero,false)
		if i%4==0:samples[hash(flame._image.get_data())]=true
		for tongue in flame._blades:
			if tongue.crest.y<tongue.base.y-6:plumes+=1
			if tongue.free:escaped=true
	check(samples.size()>=18 and plumes>20,"resting blade has moving flames above the cutting edge")
	check(escaped and flame._surge==0,"detached flames keep drifting after the initial flare")
	check(flame._start==hero.position+hero.grip and flame._end==hero.position+hero.tip,"flame follows the visible steel")
	d.defend(true)
	d.elapsed+=DT
	hero.pose("parry",0,1,d.time,1,0)
	fx.follow(d,hero,true)
	check(flame._front<.1 and flame._active and flame._strength<=.71,"second parry rekindles the blade, reduced intensity applies")
	d.imbue=0
	d.elapsed+=DT
	fx.follow(d,hero,false)
	check(not flame._active and flame._blades.is_empty() and flame._strength==0,"expired blessing clears the coating")
	hero.free()
	fx.free()
	return true

func test_hair_motion() -> bool:
	var art:=preload("res://whisper/hero_art.gd").new()
	var hair:=art.hair
	for dir in [1,-1]:
		var t:=0.0
		var feet:=Vector2(300,284)
		hair.step(feet,dir,t)
		for i in 27:
			feet.x+=dir*211*DT
			t+=DT
			hair.step(feet,dir,t)
			if i==0:check(hair.stage==0,"tips follow the first step with a delay")
		check(hair.stage>0 and hair.stage<=2,"only nape pixels move while running")
		var held:=hair.stage
		hair.step(feet,dir,t)
		check(held==hair.stage,"no movement on repeated render or hit-stop")
		for i in 20:
			feet.x-=dir*211*DT
			t+=DT
			hair.step(feet,-dir,t)
			if i==1:check(hair.stage==0,"turn through the resting contour")
		check(hair.stage>0,"short hair follows the new direction")
		for i in 30:
			t+=DT
			hair.step(feet,-dir,t)
		check(hair.stage==0,"resting silhouette after braking")
		hair.step(feet,dir,0)
		check(hair.stage==0 and hair._draft==0,"restart clears hair motion")
	for lower in [art.STRANDS,art.SIDE,art.BACK]:
		for blink in [false,true]:
			var base:=art._face_image(lower,blink,0)
			for stage in [1,2]:
				var running:=art._face_image(lower,blink,stage)
				var changed:=0
				var limited:=true
				for y in base.get_height():
					for x in base.get_width():
						if running.get_pixel(x,y)==base.get_pixel(x,y):continue
						changed+=1
						if y<18 or x>6 or running.get_pixel(x,y)!=base.get_pixel(x+1,y):
							limited=false
				check(limited and changed>0,"nape only, one pixel maximum, original colours and face")
	return true

func test_gold_hero() -> bool:
	var game:=preload("res://whisper/forest.gd").new()
	root.add_child(game)
	var gold:=preload("res://whisper/golden_art.gd")
	check(game.hero._art.get_script()==gold,"title uses golden hero")
	check(game.hero._art._faces.is_empty(),"unused short hair textures stay unloaded")
	check(game.rival._art.get_script()==preload("res://whisper/hunter_art.gd"),"hunter unchanged")
	check(game.ui.commands()==["play","watch","guide"],"title menu")
	game._command("play")
	check(game.ui.commands()==["guide","pause"],"live controls")
	var key:=InputEventKey.new()
	key.keycode=KEY_C
	key.pressed=true
	game._input(key)
	check(game.ui.mode=="live","unused key leaves play uninterrupted")
	game._command("pause")
	check(game.ui.commands()==["resume","again","guide","mute","reduce","fullscreen","home"],"pause menu")
	game.ui.selection=2
	game._command("confirm")
	game._command("back")
	check(game.ui.mode=="pause" and game.ui.selection==2,"guide returns to pause with focus")
	for action in ["resume","again","home","watch"]:
		game._command(action)
		check(game.hero._art.get_script()==gold,"golden hero after "+action)
	game.free()
	return true

func test_health_trail() -> bool:
	var bar:=preload("res://whisper/interface.gd").HealthTrail.new()
	bar.reset(100)
	bar.advance(80,DT)
	check(bar.value==80 and bar.edge()==100 and bar.loss==20,"red health drops on contact")
	bar.advance(80,.28)
	check(bar.edge()==100,"white edge holds for 280 ms")
	bar.advance(80,.075)
	check(is_equal_approx(bar.edge(),96.875),"white edge eases in at one quarter")
	bar.advance(80,.15)
	check(is_equal_approx(bar.edge(),83.125),"white edge eases out at three quarters")
	bar.advance(80,.075)
	check(is_equal_approx(bar.edge(),80),"white edge settles after 300 ms of travel")
	bar.advance(60,DT)
	bar.advance(60,.43)
	bar.advance(52,DT)
	check(bar.value==52 and bar.loss==8 and is_equal_approx(bar.edge(),70),"combo preserves the moving edge and reports only the latest hit")
	bar.advance(52,.28)
	check(is_equal_approx(bar.edge(),70),"combo restarts the hold")
	return true

func test_health_hud() -> bool:
	var game:=preload("res://whisper/forest.gd").new()
	root.add_child(game)
	game._command("play")
	var player:=game.ui.player_bar
	var enemy:=game.ui.enemy_bar
	game.d.bolt=game.d.p+Vector2(7,-33)
	game.d.bolt_speed=-425
	game._physics_process(DT)
	check(player.value==85 and player.edge()==100 and enemy.value==Duel.EMAX,"projectile updates only the player bar on the same tick")
	game._physics_process(DT)
	check(game.d.stop>0 and player.age==DT,"hit-stop lets the trail advance")
	game.d.cut(0,false)
	game._physics_process(DT)
	check(enemy.value==game.d.enemy_hp and enemy.age==0 and player.age==2*DT,"enemy hit has an independent timer")
	game._command("pause")
	for i in 40:game._physics_process(DT)
	check(player.age==2*DT and enemy.age==0,"pause freezes both trails")
	game._command("again")
	check(player.value==100 and player.edge()==100 and enemy.value==Duel.EMAX and enemy.edge()==Duel.EMAX
			and player.loss==0 and enemy.loss==0,"restart clears both trails and damage labels")
	game.d.defend(true)
	game.d.cut(2,false)
	game._physics_process(DT)
	var hp:=enemy.value
	var damage:=enemy.loss
	for i in 36:game._physics_process(DT)
	check(game.d.burn>0 and enemy.value<hp and enemy.value==game.d.enemy_hp,"burn keeps red health current")
	check(enemy.loss==damage and enemy.edge()==enemy.value,"burn ticks let the original trail expire")
	game.free()
	return true

func test_portrait() -> bool:
	var game:=preload("res://whisper/forest.gd").new()
	root.add_child(game)
	var portrait:=game.ui.portrait
	check(not portrait.visible,"no portrait over the title")
	game._command("play")
	check(portrait.visible and portrait.growth==0,"fresh portrait on entry")
	for i in 46:game._physics_process(DT)
	var partial:=portrait.growth
	check(partial>0 and partial<1,"vine grows on the frame after entry")
	game._command("pause")
	for i in 60:game._physics_process(DT)
	check(not portrait.visible and portrait.growth==partial,"pause hides and freezes the portrait")
	game._command("resume")
	check(portrait.visible and portrait.growth==partial,"resume preserves the vine")
	for i in 78:game._physics_process(DT)
	var final_growth:=portrait.growth
	check(final_growth>=1,"vine reaches the end of the arc")
	game._command("again")
	check(portrait.growth==0,"restart grows a new vine")
	game._command("reduce")
	game._physics_process(DT)
	check(portrait.growth==final_growth,"reduced motion shows the finished vine immediately")
	game._command("watch")
	check(not portrait.visible,"cinematic replay keeps its clean layout")
	game.free()
	return true
