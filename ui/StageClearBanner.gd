class_name StageClearBanner
extends RefCounted
## The unlock stamp is local to one receipt. Neither animation nor sound awards loot.
const H := preload("res://ui/StageHubWidget.gd")
const M8 := preload("res://ui/ArsenalRequisitionChrome.gd")
const DIALS := preload("res://assets/art/waypoints.png")
const FOIL := preload("res://assets/shaders/card_foil_rarity.gdshader")
const FONT := ThemeFactory.TYPEFACE
const GOLD := Color("ffd37e")
const ICE := Color("80e2ff")
const INK := Color("0a1221")
const PAPER := Color("f6f7ff")
const SUB := Color("b0bfd9")
const ROLE_CN := {"TIER_0_SOURCE": "产源", "TIER_1_CATALYST": "催化", "TIER_1_REFINER": "精炼", "TIER_2_TURRET": "炮台"}

static func medal(c: Control, index: int, at: Vector2, side: float, tint := Color.WHITE) -> void:
	var cell := DIALS.get_size().x / 3
	var src := Rect2(Vector2(index%3, floori(index/3.0))*cell,Vector2.ONE*cell)
	var box := Rect2(at - Vector2.ONE*side*.5,Vector2.ONE*side)
	c.draw_texture_rect_region(DIALS, Rect2(box.position+Vector2(0,3),box.size),src,Color(INK,.74))
	c.draw_texture_rect_region(DIALS,box,src,tint)

static func stars_text(count: int) -> String:
	return "★".repeat(clampi(count,0,3)) + "☆".repeat(3-clampi(count,0,3))

static func ink(c: Control, s: String, at: Vector2, px: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	c.draw_string(FONT,at.round(),s,align,width,px,col)

static func model(c: Control, tex: Texture2D, center: Vector2, side: float, tint: Color, opacity := 1.0) -> void:
	if not tex: return
	var sz := tex.get_size() * side / maxf(tex.get_width(),tex.get_height())
	var r := Rect2(center - sz*.5, sz)
	HomeLandmark.draw_mist(c,r.grow(side*.15),.27*opacity,tint)
	c.draw_texture_rect(tex, Rect2(r.position+Vector2(-2,5),sz),false,Color(Color.BLACK,.58*opacity))
	c.draw_texture_rect(tex,r,false,Color(Color.WHITE,opacity))

static func gauge(c: Control, at: Vector2, length: float, score: int, tone: Color) -> void:
	var w := length / 20.0
	for i in 20:
		var p := at+Vector2(i*w,0)
		var h := 6 if i%5==0 else 4
		var seg := Rect2(p.x,p.y-h,w-1,h)
		c.draw_rect(seg,Color("34415a"))
		var amount := clampf((score-i*5)*.2,0,1)
		if amount > 0:
			seg.size.x *= amount
			c.draw_rect(seg,tone.darkened(.34).lerp(tone.lightened(.1),i/19.0))

static func foil(c: Control) -> ColorRect:
	var sheet := ColorRect.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = FOIL
	mat.set_shader_parameter("u_mode",2.0)
	sheet.material = mat
	c.add_child(sheet)
	return sheet

static func shine(sheet: ColorRect, rect: Rect2, tier: int, travel: float) -> void:
	sheet.position = rect.position
	sheet.size = rect.size
	var mat := sheet.material as ShaderMaterial
	mat.set_shader_parameter("u_rarity",float(tier-1))
	mat.set_shader_parameter("u_sweep",travel)
	mat.set_shader_parameter("u_rect_size",sheet.size)
	sheet.modulate.a = .65 * smoothstep(0,.12,travel) * (1.0-smoothstep(.88,1.08,travel))

class Stamp extends Control:
	var result := {}
	var spec := {}
	var tier := 1
	var power := 0
	var tex: Texture2D
	var elapsed := 0.0
	var finale := false
	var reduced := false
	var sheet: ColorRect

	func _ready() -> void:
		sheet = StageClearBanner.foil(self)
		sheet.hide()
		set_process(false)

	func show_result(cr: Dictionary, modules: Dictionary, icons: Callable, quiet: bool) -> void:
		result = cr.duplicate(true)
		reduced = quiet
		finale = cr.get("endless_just_unlocked",false)
		var mid := int(cr.get("unlocked_module_id",0))
		spec = modules.get(mid,{})
		tex = H.module_tex(mid) if mid > 0 else null
		if mid > 0 and tex == null and icons.is_valid(): tex = icons.call(mid) as Texture2D
		tier = H.tier_of(mid,H.cached_stages()) if mid > 0 else 1
		power = H.power_rating(mid,spec,H.cached_stages())
		custom_minimum_size = Vector2(268, (164 if finale else 118) if mid > 0 else 40)
		elapsed = 0.0 if mid > 0 else 2.0
		if sheet: sheet.hide()
		set_process(mid > 0)
		queue_redraw()

	func _process(dt: float) -> void:
		if not is_visible_in_tree():
			set_process(false)
			return
		var prev := elapsed
		elapsed += dt
		# Leave the run-end sound its own attack.
		if prev < .32 and elapsed >= .32:
			AudioManager.play_sfx("sfx_upgrade",1.08 if not finale else .93,-2.5,"hero")
		if finale and prev < .84 and elapsed >= .84:
			AudioManager.play_sfx("sfx_wave_clear",.94,-2.0,"hero")
		if not reduced:
			sheet.visible = elapsed > .31 and elapsed < 1.23
			if sheet.visible:
				StageClearBanner.shine(sheet, Rect2(1,36,size.x-2,size.y-37),tier,(elapsed-.31)*1.2)
			queue_redraw()
		if elapsed >= 1.75: set_process(false)

	func _draw() -> void:
		if result.is_empty(): return
		var sid := int(result.get("stage_id",0))
		var won := bool(result.get("stage_cleared",false))
		var title := "S%02d    %s" % [sid,"通关" if won else "未通关"]
		if sid == 99: title = "∞   深渊无尽    /    最高波次 W%02d" % int(result.get("endless_best_wave",0))
		var bonus := int(result.get("first_clear_essence",0))
		var col := GOLD if finale or sid == 99 else (ICE if won else Color("ff8893"))
		var panel := TechChrome.make_chamfer("dark",7,Vector2.ZERO,col)
		draw_style_box(panel,Rect2(Vector2.ZERO,size))
		StageClearBanner.ink(self,title,Vector2(13,24),14,col)
		if sid == 99: return
		var n := int(result.get("stars_earned",0)) if won else 0
		StageClearBanner.ink(self,StageClearBanner.stars_text(n),Vector2(106,24),14,GOLD if n else SUB)
		if bonus > 0:
			StageClearBanner.ink(self,"首通 +%d 灵髓" % bonus,Vector2(0,24),12,GOLD,HORIZONTAL_ALIGNMENT_RIGHT,size.x-12)
		if int(result.get("unlocked_module_id",0)) <= 0: return
		var t := 2.0 if reduced else elapsed
		var style := H.tier_meta(tier)
		var accent: Color = style.col
		var idplate := Rect2(3,35,size.x-4,82)
		draw_rect(idplate,style.bg)
		draw_texture_rect(TechChrome.TEX_TITANIUM,idplate,false,Color(accent,.135))
		var hero := Vector2(47,75)
		var progress := clampf((t-.12)*2.02,0.0,1.0)
		var scale_up := 1.0+2.65*pow(progress-1.0,3.0)+1.65*pow(progress-1.0,2.0)
		var wave := smoothstep(.12,1.03,t)
		var rad := 23+84*wave
		var flare := GOLD if tier==3 else Color("1d49ff")
		HomeLandmark.draw_mist(self,Rect2(hero-Vector2(rad,43),Vector2(rad*2,86)),.24+.54*sin(PI*wave),flare)
		StageClearBanner.model(self,tex,hero,71*(.72+.28*scale_up),accent)
		if t > .22 and t < 1.02:
			var frame := clampi(int((t-.22)*30),0,23)
			var src := Rect2((frame%6)*132+2,floori(frame/6.0)*132+2,128,128)
			draw_texture_rect_region(TechChrome.AE_BEACON_TEX,Rect2(hero-Vector2(49,49),Vector2(98,98)),src,Color(accent,.74))
		StageClearBanner.ink(self,"新武器    /    "+str(style.label),Vector2(95,54),12,accent)
		StageClearBanner.ink(self,str(spec.get("name","新武装")),Vector2(94,78),18,PAPER)
		StageClearBanner.ink(self,"战力  %d" % power,Vector2(95,102),12,accent)
		StageClearBanner.gauge(self,Vector2(158,101),size.x-173,power,accent)
		if size.x >= 386:
			StageClearBanner.ink(self,M8.format_weapon_stats(spec,true),Vector2(0,76),12,SUB,HORIZONTAL_ALIGNMENT_RIGHT,size.x-15)
		if not finale: return
		var box := Rect2(2,117,size.x-4,46)
		draw_rect(box,Color("38230e"))
		var pop := smoothstep(.58,.9,t)
		HomeLandmark.draw_mist(self,box,.12+.28*sin(PI*pop),GOLD)
		var offset := maxf(0.0, (size.x-285)*.5)
		var enamel := Vector2(offset + 32,140)
		StageClearBanner.medal(self,4,enamel,53*(.75+.25*pop+.18*sin(PI*pop)))
		if offset > 30:
			draw_line(Vector2(15,140),Vector2(offset-2,140),Color(GOLD,.66))
			draw_line(Vector2(size.x-offset+2,140),Vector2(size.x-15,140),Color(GOLD,.66))
		StageClearBanner.ink(self,"16/16    →    ∞  深渊无尽已开启",Vector2(offset+65,145),15 if size.x>305 else 13,Color("ffe2a1"))

static func build() -> PanelContainer:
	var banner := PanelContainer.new()
	banner.name = "StageClearBanner"
	banner.hide()
	banner.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	banner.add_child(Stamp.new())
	return banner

static func render(banner: PanelContainer, cr: Dictionary, modules: Dictionary, icons := Callable(), reduced := false) -> void:
	if not banner: return
	banner.visible = int(cr.get("stage_id",0)) != 0
	if banner.visible:
		(banner.get_child(0) as Stamp).show_result(cr,modules,icons,reduced)
