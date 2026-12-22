class_name ModuleMiniatureDrawer
extends RefCounted
## Draws articulated Blender 5.3 miniature module renders inside RuneGridBoard cells.
## Drives real-time part motion (furnace rings, core breathing, prism deflection, ballista poise)
## and contact AO grounding without bloating RuneGridBoard.gd.

static func draw_module(
		canvas: Control, rec: Dictionary, rect: Rect2, cs: float,
		bottom_reserve: float, active: bool, t: float, reduced_motion: bool) -> void:
	var csz: Vector2 = rec.get("canvas_size", Vector2(512, 512))
	var pad := maxf(2.0, cs * 0.04)
	var box_sz := minf(cs - pad * 2.0, cs - bottom_reserve + 2.0)
	var scale_f := box_sz / maxf(1.0, maxf(csz.x, csz.y))
	var center := Vector2(rect.position.x + cs * 0.5, rect.position.y + (cs - bottom_reserve + 2.0) * 0.5)
	var tint := Color.WHITE if active else Color(0.72, 0.74, 0.78, 0.68)

	# 1. Grounded contact AO shadow from Blender bake.
	var shadow_tex: Texture2D = rec.get("shadow", null)
	if shadow_tex != null:
		canvas.draw_set_transform(center, 0.0, Vector2.ONE * scale_f)
		canvas.draw_texture_rect(shadow_tex, Rect2(-csz * 0.5, csz), false, Color(1, 1, 1, 0.78 if active else 0.45))

	# 2. Subtle Klein-blue resonance halo beneath powered miniature.
	if active:
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var pulse := 0.16 if reduced_motion else (0.14 + 0.06 * sin(t * 3.1))
		canvas.draw_circle(center + Vector2(0, box_sz * 0.12), box_sz * 0.30, Color(ThemeFactory.COL_KLEIN, pulse))

	# 3. Draw articulated parts sorted by z_index.
	var parts: Array = rec.get("parts", [])
	if parts.is_empty():
		var albedo: Texture2D = rec.get("albedo", null)
		if albedo != null:
			canvas.draw_set_transform(center, 0.0, Vector2.ONE * scale_f)
			canvas.draw_texture_rect(albedo, Rect2(-csz * 0.5, csz), false, tint)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	var base_origin := center - csz * 0.5 * scale_f
	var ring_idx := 0
	for p in parts:
		var part: Dictionary = p
		var tex: Texture2D = part.get("albedo", null)
		if tex == null:
			continue
		var motion := str(part.get("motion", "static"))
		var ppiv: Vector2 = part.get("pivot", csz * 0.5)
		var world_piv := base_origin + ppiv * scale_f
		var rot := 0.0
		var off := Vector2.ZERO
		var sc := Vector2.ONE * scale_f
		if active and not reduced_motion:
			match motion:
				"rotate_cw":
					ring_idx += 1
					rot = t * (0.48 + 0.24 * float(ring_idx))
				"rotate_ccw":
					ring_idx += 1
					rot = -t * (0.62 + 0.22 * float(ring_idx))
				"breathe":
					var b := 1.0 + 0.055 * sin(t * 3.2)
					sc *= Vector2(b, b)
					off.y = sin(t * 2.4) * 2.6
				"deflect":
					rot = sin(t * 1.9) * 0.09
					off.y = sin(t * 2.6) * 2.2
				"aim_recoil":
					rot = sin(t * 1.5) * 0.035
		canvas.draw_set_transform(world_piv + off, rot, sc)
		canvas.draw_texture_rect(tex, Rect2(-ppiv, csz), false, tint)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
