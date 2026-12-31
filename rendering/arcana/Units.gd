extends RefCounted
## Orthographic, pre-lit Blender renders. All state is visual and disposable.
## The simulation owns position, heading target, cooldown, health and reach.
const TURNS := ["archer", "sniper", "cannon"]
const SIZES := {"archer": 103., "mage": 108., "sniper": 117., "cannon": 117., "frost": 110., "lightning": 113.}
const FOCUS := Color("ffd574")
const EDGE := Color("65eeff")
var textures := {}
var masks := {}
var headings := {}
var halo: GradientTexture2D

func _init() -> void:
	halo = GradientTexture2D.new()
	halo.width = 96
	halo.height = 96
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(.5,.5)
	halo.fill_to = Vector2(1.,.5)
	halo.gradient = Gradient.new()
	halo.gradient.offsets = PackedFloat32Array([0.,.2,.53,1.])
	halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,.74), Color(1,1,1,.25), Color(1,1,1,0)])

func provision(names: Array) -> bool:
	for key in names:
		var path := "res://assets/arcana/%s.png" % key
		if not ResourceLoader.exists(path):
			textures.clear()
			return false
		var atlas: Texture2D = load(path)
		if not atlas:
			textures.clear()
			return false
		textures[key] = atlas
	return true

# Only the shipped resource directory participates. Candidate bakes stay
# outside the export. Remember misses so combat performs no filesystem polling.
var aliases := {}

func resolve_actor(id: String) -> String:
	if textures.has(id):
		return id
	if aliases.has(id):
		return aliases[id]
	var fallback: String = GameState.Director.ROSTER.get(id, ["","",0,"Enemy"])[3]
	var path := "res://assets/arcana/%s.png" % id
	if ResourceLoader.exists(path):
		var sheet := load(path) as Texture2D
		var side := 384 if id.begins_with("Boss") else 256
		if sheet and sheet.get_width() == 4 * side and sheet.get_height() == 3 * side:
			textures[id] = sheet
			return id
	aliases[id] = fallback
	return fallback

func glow(c: CanvasItem, p: Vector2, size: Vector2, color: Color) -> void:
	c.draw_texture_rect(halo,Rect2(p-size*.5,size),false,color)

func _cell(c: Node2D, key: String, n: int, foot: Vector2, size: float, pivot: float, tint: Color, flip := false) -> void:
	var tex: Texture2D = textures[key]
	var px := 384 if key.begins_with("Boss") else 256
	var region := Rect2((n%4)*px,floori(n/4.)*px,px,px)
	var dst := Rect2(foot-Vector2(.5,pivot)*size,Vector2(size,size))
	if flip:
		dst.size.x = -size
	c.draw_texture_rect_region(tex,dst,region,tint,false,true)

func highlight(c: Node2D, pos: Vector2, radius: float, valid := true) -> void:
	var accent := EDGE if valid else Color("ff5264")
	c.draw_circle(pos,radius,Color(accent,.066))
	c.draw_arc(pos,radius,0.,TAU,96,Color(accent,.14),4.,true)
	var count := maxi(24,roundi(radius*.36))
	for i in count:
		var theta := TAU * i/count
		c.draw_arc(pos,radius,theta,theta+TAU*.66/count,4,accent,1.15,true)
	for x: int in [-1,1]:
		for y: int in [-1,1]:
			var p := pos+Vector2(35*x,16*y)
			glow(c,p,Vector2(34,34),Color(FOCUS,.6))
			var pts := PackedVector2Array([p-Vector2(9*x,0),p-Vector2(2*x,0),p-Vector2(0,2*y),p-Vector2(0,8*y)])
			c.draw_polyline(pts,FOCUS if valid else accent,2.,true)

func ghost(c: Node2D, key: String, pos: Vector2, radius: float, valid: bool) -> void:
	highlight(c,pos,radius,valid)
	if not textures.has(key):
		return
	_cell(c,key,15 if key in TURNS else 0,pos,extent_at(key,pos.y),.77,Color(.68,1,1,.81) if valid else Color(1,.35,.4,.62))
	if not valid:
		for sign_y: float in [-1.,1.]:
			var delta := Vector2(8.,8.*sign_y)
			c.draw_line(pos-delta,pos+delta,Color("ff566a"),3.,true)

# World positions refer to ground contacts. Project the muzzle and body at
# their optical heights without changing a projectile's timing or collision.
func extent_at(key: String, y: float) -> float:
	# Keep turrets visible near the upper instrument strip.
	return float(SIZES.get(key, 108.))*clampf((y-30.)/80.,.62,1.)

func angle_to_body(delta: Vector2, extent: float) -> float:
	return atan2((delta.y + extent*.403 - 11.)/.42262,delta.x)

func muzzle(key: String, delta: Vector2, y: float) -> Vector2:
	var extent := extent_at(key,y)
	if key not in TURNS:
		return Vector2(0,-extent*(.405 if key=="mage" else .538))
	var angle := angle_to_body(delta,extent)
	return Vector2(cos(angle),sin(angle)*.42262)*extent*.387-Vector2(0,extent*.403)

func shot_position(proj: Projectile, at: Vector2) -> Vector2:
	if proj.tower==null or proj.target==null:
		return at
	var source := proj.tower.pos
	var dest := proj.target.pos
	var from_gun := muzzle(proj.tower.ttype,dest-source,source.y)
	var to_body := Vector2(0.,-20. if proj.target.flying else -11.)
	var distance := at.distance_to(source)
	var fraction := distance/maxf(.001,distance+at.distance_to(dest))
	var offset := from_gun.lerp(to_body,fraction)
	if proj.tower.ttype=="cannon":
		offset.y -= sin(PI*fraction)*14.
	return at+offset

func _idle_angle(t: Tower) -> float:
	return -PI*.125 if t.pos.x < 540. else -PI*.875

# The original ground hit radius is still authoritative for placement.
# For inspection, also accept the pixels of the visible weapon above its base.
func hit(t: Tower, point: Vector2) -> bool:
	if not textures.has(t.ttype):
		return false
	var uv := (point-t.pos)/extent_at(t.ttype,t.pos.y)+Vector2(.5,.77)
	if not Rect2(0,0,1,1).has_point(uv):
		return false
	var frame := 0
	if t.ttype in TURNS:
		var angle: float = headings.get(t.get_instance_id(),_idle_angle(t))
		frame = posmod(roundi(angle*8./PI),16)
	# Decode at most once per inspected type. Store only a one-bit mask.
	if not masks.has(t.ttype):
		var atlas: Texture2D = textures[t.ttype]
		var image := atlas.get_image()
		if image == null:
			return false
		if image.is_compressed() and image.decompress() != OK:
			return false
		var mask := BitMap.new()
		mask.create_from_image_alpha(image,.33)
		masks[t.ttype] = mask
	var silhouette: BitMap = masks[t.ttype]
	return silhouette.get_bit((frame%4)*256+floori(uv.x*256.),floori(frame/4.)*256+floori(uv.y*256.))

func _sentry(c: Node2D, t: Tower, p: Vector2, ms: int, motion: bool) -> void:
	var key := t.ttype
	if not textures.has(key):
		return
	var size := extent_at(key,t.pos.y)
	var frame := 0
	var aim := Vector2.RIGHT
	var recoil := 0.
	if key in TURNS:
		var id := t.get_instance_id()
		# Correct screen-space angles for the 25-degree orthographic camera.
		var angle: float = headings.get(id,_idle_angle(t))
		if is_instance_valid(t.last_target_ref):
			var bearing: Vector2 = t.last_target_ref.pos-t.pos
			angle = angle_to_body(bearing,size)
			headings[id] = angle
		frame = posmod(roundi(angle*8./PI),16)
		aim = Vector2(cos(angle),sin(angle)*.42262)
		if motion:
			recoil = clampf(1.-float(ms-t.last_shot_ms)/140.,0.,1.)
	glow(c,p+Vector2(4,1),Vector2(size*1.14,size*.52),Color(.002,.009,.04,.89))
	glow(c,p,Vector2(size*.88,size*.34),Color(0,0,.02,.76))
	_cell(c,key,frame,p-aim*recoil*2.4,size,.77,Color("98667c") if t.suppressed_until > ms else Color.WHITE)
	if key in TURNS:
		if ms < t.muzzle_flash_until:
			var tip := p+aim*size*.387-Vector2(0,size*.403)
			var color := EDGE if key=="archer" else FOCUS
			glow(c,tip,Vector2(33,33),Color(color,.86))
			c.draw_line(tip-aim*4.,tip+aim*5.,Color.WHITE,1.7,true)
	else:
		var phase := .5+.5*sin(ms*.0038+p.x) if motion else .45
		var tint := FOCUS if key=="mage" else (EDGE if key=="frost" else Color("498eff"))
		var lens := p-Vector2(0,size*(.405 if key=="mage" else .523))
		glow(c,lens,Vector2(46,57),Color(tint,.13+.12*phase))
		if key=="frost" and ms-t.last_shot_ms < 650:
			var vapour := (1.-clampf(float(ms-t.last_shot_ms)/650.,0.,1.))
			glow(c,p,Vector2(112.,32.),Color(.34,.79,1.,vapour*.4))
			if motion:
				for k in 4:
					var drift := Vector2((k-1.5)*17., -7.-(1.-vapour)*(k%2+1)*8.)
					glow(c,p+drift,Vector2(38.,27.),Color(.68,.91,1.,vapour*.23))
		if ms<t.muzzle_flash_until:
			glow(c,lens,Vector2(61,60),Color(tint,.53))

func _walker(c: Node2D, e: Enemy, p: Vector2, ms: int, motion: bool, tint: Color) -> void:
	var key := resolve_actor(e.type_name)
	var size := float(e.radius)*(4.25 if key.begins_with("Boss") else 3.45)
	var index := mini(e.path_index+1,e.path.size()-1)
	var heading: Vector2 = e.path[index]-e.path[maxi(0,index-1)]
	var row := 0
	if absf(heading.y)>absf(heading.x):
		row = 1 if heading.y>0 else 2
	var step := 0
	var hover := 0.
	if motion and ms>=e.frozen_until and ms>=e.rooted_until:
		var clock := ms * (.007 if ms<e.chilled_until else .014) + float(e.get_instance_id()%31)
		step = floori(clock)%4
		if e.flying:
			hover = 2.2*sin(clock*.31)
	glow(c,p+Vector2(1,1),Vector2(size,size*.42),Color(.008,.012,.041,.78))
	if e.flying:
		p.y -= 10.+hover
	if ms<e.flash_until:
		tint *= Color(1.9,1.75,1.65)
	if ms<e.frozen_until:
		tint *= Color(.57,1.,1.55)
	_cell(c,key,step+4*row,p,size,.675,tint,row==0 and heading.x<0)
	var center := p - Vector2(0, size * .26)
	for i in e.modifiers.size():
		var tag: String = e.modifiers[i]
		var sides := GameState.Director.MODIFIERS.find(tag) + 3
		var point := center + Vector2(-12 + i*20, -13)
		c.draw_circle(point, 8., Color("101529"))
		c.draw_arc(point, 6., -PI/2, 1.5*PI, sides, [FOCUS, Color.SILVER, EDGE, Color.GOLD, Color.CYAN, Color.ORANGE_RED][sides-3], 2., true)
	if e.type_name in ["BossNull","Nullcaster","BossTime","Chronophage"] and e.cue_start <= ms and ms < e.pulse_due and e.disrupt_until <= ms:
		var reach: float = {"BossNull":145., "Nullcaster":108., "BossTime":195., "Chronophage":125.}[e.type_name]
		c.draw_arc(p, reach, 0, TAU, 36, Color(1,.35,.19,.76), 2., true)
	if e.type_name == "BossSingularity":
		c.draw_arc(center, 29., 0, TAU, 3 + e.stage, [EDGE, FOCUS, Color.GOLD][e.stage-1], 4., true)
	elif e.type_name == "PrismGuardian":
		c.draw_arc(center, 14., 0, TAU, 3, EDGE, 2., true)
	elif e.haste_until > ms:
		c.draw_line(center, center + Vector2(-10,5), Color.GOLD, 3.)
	if e.type_name == "Restorer":
		c.draw_line(center - Vector2(5,0), center + Vector2(5,0), EDGE, 3.)
		c.draw_line(center - Vector2(0,5), center + Vector2(0,5), EDGE, 3.)
	elif e.type_name == "WardWeaver":
		c.draw_arc(center, 8., 0, TAU, 6, FOCUS, 2., true)
	elif e.type_name == "ManaLeech" and e.cue_start <= ms and ms < e.pulse_due:
		c.draw_arc(center, 125., 0, TAU, 30, Color(FOCUS, .55), 1.5, true)
	if e.ward_hp > 0:
		c.draw_arc(center, size * .4, 0, TAU, 6, EDGE, 2., true)
	if ms >= e.disrupt_until:
		if e.type_name == "Splitter":
			for i in [-1, 0, 1]:
				c.draw_circle(center + Vector2(5 * i, -15), 2., FOCUS)
		if e.pulse_due > ms and ms >= e.cue_start:
			c.draw_arc(center, 17., -PI/2., TAU - PI/2., 16, FOCUS, 2., true)
		if e.link_target != null and ms < e.link_until:
			c.draw_line(center, center + e.link_target.pos - e.pos, EDGE, 2., true)
	glow(c,p-Vector2(0,size*.247),Vector2(size*.61,size*.29),Color(1,.07,.23,.2*tint.a))

static func _depth(a: Object,b: Object) -> bool:
	return a.pos.y < b.pos.y

func draw(c: Node2D, state: GameState, shift: Vector2, motion: bool, colors: Callable) -> void:
	var ms := state.sim_now()
	var all: Array = []
	all.append_array(state.towers)
	all.append_array(state.enemies)
	all.sort_custom(_depth)
	if headings.size()>state.towers.size()+8:
		headings.clear()
	for item in all:
		var p: Vector2 = item.pos + shift
		if item is Tower:
			_sentry(c,item,p,ms,motion)
			if ms < item.drained_until:
				c.draw_line(p - Vector2(8, 0), p + Vector2(8, 0), FOCUS, 3.)
		else:
			_walker(c,item,p,ms,motion,colors.call(item,ms,ms))
