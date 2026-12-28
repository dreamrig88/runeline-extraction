extends Control
## Read-only dossier for the currently inspected node, including locked previews.
const B := preload("res://ui/StageClearBanner.gd")
const H := preload("res://ui/StageHubWidget.gd")
const PLATES := {
	"corridor": preload("res://assets/art/bg_corridor.png"),
	"furnace": preload("res://assets/art/bg_furnace.png"),
	"vault": preload("res://assets/art/bg_vault.png"),
}
const WHITE := B.PAPER
const SUB := B.SUB
const ICE := B.ICE
const GOLD := B.GOLD
var _stage := {}
var _campaign := {}
var _weapon := {}
var _enemies := {}
var _tier := 1
var _rating := 0
var _unlocked := false
var _t := 0.0
var _foil: ColorRect
var _fade := GradientTexture2D.new()
var _reward_rect := Rect2()
var _reduced := false

func _ready() -> void:
	clip_contents = true
	_fade.gradient = Gradient.new()
	_fade.gradient.offsets = PackedFloat32Array([0,.39,.92])
	_fade.gradient.colors = PackedColorArray([Color("071128"),Color("081328",.91),Color("122650",.06)])
	_foil = B.foil(self)
	_foil.hide()
	resized.connect(queue_redraw)
	set_process(false)

func inspect(stage: Dictionary, campaign: Dictionary, modules: Dictionary, doc: Dictionary, enemies: Dictionary, ready_now: bool, reduced: bool) -> void:
	_stage = stage
	_campaign = campaign
	_enemies = enemies
	_unlocked = ready_now
	var id := int(stage.get("unlock_module_id",0))
	_weapon = modules.get(id,{})
	_tier = H.tier_of(id,doc) if id else 1
	_rating = H.power_rating(id,_weapon,doc) if id else 0
	_reduced = reduced
	_t = 0.0
	_foil.hide()
	set_process(not reduced and id != 0)
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_t += delta
	var time := fposmod(_t,5.8)
	_foil.visible = time > .08 and time < 1.22
	if _foil.visible: B.shine(_foil,_reward_rect,_tier,time-.08)

func _draw() -> void:
	if _stage.is_empty(): return
	var end := int(_stage.stage_id) == 99
	var wide := size.x >= 430 and size.y >= 437
	var short := size.y < 330
	var h := size.y
	var w := size.x
	var pad := 21 if wide else 12
	var top := roundf(h*(.283 if wide else .25))
	var accent := GOLD if end else ICE
	var plate: Texture2D = PLATES[_stage.bg_theme]
	var tex_sz := plate.get_size()
	var frame := Rect2(0,0,w,top)
	draw_texture_rect_region(plate,frame,Rect2(0,tex_sz.y*.026,tex_sz.x,minf(tex_sz.x*top/w,tex_sz.y*.72)),Color(.9,.94,1))
	draw_texture_rect(_fade,frame,false)
	var code := "∞" if end else str(_stage.code)
	var tag := "ENDLESS" if end else str(_stage.bg_theme).to_upper()
	var boss := bool(_stage.get("boss_stage",false))
	B.ink(self,code+"    /    "+tag,Vector2(pad,top*.32),13 if wide else 11,accent)
	B.ink(self,str(_stage.name),Vector2(pad,top*.76),32 if wide else (21 if short else 24),WHITE)
	if boss:
		var boss_tag := Rect2(w-76,9,65,22)
		draw_style_box(TechChrome.make_chamfer("dark",4,Vector2.ZERO,Color("ff5f60")),boss_tag)
		B.ink(self,"BOSS",Vector2(w-59,25),12,Color("ff9494"))
	draw_line(Vector2(0,top),Vector2(w,top),accent,1.5)
	var meter := roundf(h*(.109 if wide else .13))
	var texts := ["无限波次","最高  W%02d" % int(_campaign.endless_best_wave),"武器  %d/16" % int(_campaign.unlocked_module_count)] if end else [
		"%d 波" % int(_stage.wave_count), "血量 ×%.2f" % (float(_stage.hp_mult_milli)*.001),
		"护甲 +%d" % int(_stage.def_bonus),"移速 ×%.2f" % (float(_stage.speed_mult_milli)*.001)]
	var band := (w-2*pad)/texts.size()
	for i in texts.size():
		var at := Vector2(pad+band*i,top+meter*.5)
		if i: draw_line(at-Vector2(0,7),at+Vector2(0,7),Color(SUB,.42))
		B.ink(self,texts[i],at+Vector2(0,5 if wide else 4),15 if wide else 12,accent if i==0 else WHITE,HORIZONTAL_ALIGNMENT_CENTER,band)
	var enemies: Array = _stage.get("enemy_preview",[])
	var side := clampf(h*.117,29,62)
	var y := top + meter
	B.ink(self,"敌军侦察",Vector2(pad,y+side*.5+4),14 if wide else 12,SUB)
	for i in enemies.size():
		var eid := int(enemies[i])
		var elite := bool(_enemies.get(eid,{}).get("is_elite",false)) or eid >= 400008
		var r := Rect2(pad+(88 if wide else 68)+i*(side+8),y,side,side)
		var rim := Color("f46c77") if elite else Color("5c7598")
		var sb := TechChrome.make_chamfer("dark",4,Vector2.ZERO,rim)
		sb.fill_color = Color("080f20")
		sb.border_color = Color(rim,.7)
		draw_style_box(sb,r)
		B.model(self,H.enemy_tex(eid),r.get_center(),side-1,rim)
	if not end and w > 345:
		var best := int(_campaign.stage_stars.get(str(_stage.stage_id),0))
		B.ink(self,B.stars_text(best),Vector2(0,y+side*.5+6),18 if wide else 15,GOLD if best else SUB,HORIZONTAL_ALIGNMENT_RIGHT,w-pad)
	var start := y + side
	if end:
		_infinite(start,accent)
		return
	var floor_y := h - (148 if wide else (81 if short else 108))
	if wide or not short:
		B.ink(self,str(_stage.subtitle),Vector2(pad,start+(floor_y-start)*.34),15 if wide else 13,WHITE)
	# A two-star total does not specify which optional goal was earned.
	var goals := ["通关","城门 ≥%d%%" % int(_stage.get("star_hp_threshold",70)),"无损或携奇物撤离"]
	var x := [0.0,.205,.535]
	for i in 3:
		var pt := Vector2(pad+(w-2*pad)*x[i],start+(floor_y-start)*(.52 if short else .72)+4)
		B.ink(self,"☆",pt,16 if wide else 13,SUB)
		B.ink(self,goals[i],pt+Vector2(21 if wide else 16,0),14 if wide else 11,B.PAPER)
	_reward_rect = Rect2(pad,floor_y,w-2*pad,h-floor_y-5)
	_requisition(_reward_rect,wide,short)

func _requisition(r: Rect2, wide: bool, short: bool) -> void:
	var id := int(_stage.unlock_module_id)
	var tint := H.tier_meta(_tier)
	var fg: Color = tint.col
	var sb := TechChrome.make_chamfer("dark",8,Vector2.ZERO,fg)
	sb.fill_color = tint.bg
	sb.border_color = Color(fg,.55)
	draw_style_box(sb,r)
	draw_texture_rect(TechChrome.TEX_TITANIUM,r.grow(-4),false,Color(fg,.095))
	var side := minf(r.size.y*.95,r.size.x*.255)
	var x := r.position.x + side + 12
	var right := r.end.x - 12
	var y := r.position.y
	var hh := r.size.y
	B.model(self,H.module_tex(id),Vector2(r.position.x+side*.5+6,r.get_center().y),side,fg)
	var status := "已解锁" if id in _campaign.unlocked_modules else "首通解锁"
	B.ink(self,"%s    /    %s" % [status,tint.label],Vector2(x,y+hh*.22),14 if wide else 11,fg)
	B.ink(self,"首通已领" if id in _campaign.unlocked_modules else "+%d 灵髓" % int(_stage.first_clear_essence),Vector2(0,y+hh*.22),13 if wide else 11,GOLD,HORIZONTAL_ALIGNMENT_RIGHT,right)
	B.ink(self,str(_weapon.get("name","")),Vector2(x,y+hh*.51),23 if wide else 16,WHITE)
	B.ink(self,B.M8.format_weapon_stats(_weapon,short),Vector2(x,y+hh*.72),14 if wide else 11,SUB)
	B.ink(self,"战力  %d" % _rating,Vector2(x,y+hh*.91),13 if wide else 11,fg)
	B.gauge(self,Vector2(x+63,y+hh*.9),right-x-63,_rating,fg)

func _infinite(start: float, accent: Color) -> void:
	var y := start+(size.y-start)*.47
	var side := minf(137,(size.y-start)*.66)
	var anchor := Vector2(size.x*.5,y)
	HomeLandmark.draw_mist(self,Rect2(anchor-Vector2(side,side*.5),Vector2(2*side,side)),.2,GOLD)
	B.medal(self,4,anchor,side,Color.WHITE if _unlocked else Color("a0adc3"))
	var msg := "全武器已解锁    /    挑战无限波次" if _unlocked else "通关 S10，集齐全部 16 件武器后开启"
	B.ink(self,msg,Vector2(0,size.y-12),16 if size.y>420 else 12,accent if _unlocked else SUB,HORIZONTAL_ALIGNMENT_CENTER,size.x)
