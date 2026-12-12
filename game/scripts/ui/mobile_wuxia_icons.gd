extends RefCounted

## 移动端武侠黑漆古铜金矢量图标绘制器（交互 / 菜单 / 角色 / 武学 / 任务 / 生活技能 / 系统 / 摇杆 / 返回）
## 零外部贴图依赖，零 class_name 缓存依赖，在高分屏上保持锐利抗锯齿边缘。

const GOLD_MAIN := Color("#f2d593")
const GOLD_DIM := Color("#b89558")
const JADE_ACCENT := Color("#74d6c0")


static func make_icon_control(kind: StringName, icon_size: Vector2, gold: Color = GOLD_MAIN, accent: Color = JADE_ACCENT) -> Control:
	var ctrl := _IconDrawNode.new()
	ctrl.icon_kind = kind
	ctrl.gold_color = gold
	ctrl.accent_color = accent
	ctrl.draw_fn = draw_icon
	ctrl.custom_minimum_size = icon_size
	ctrl.size = icon_size
	ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ctrl


static func set_icon_kind(ctrl: Control, kind: StringName) -> void:
	if ctrl is _IconDrawNode:
		var node := ctrl as _IconDrawNode
		if node.icon_kind != kind:
			node.icon_kind = kind
			node.queue_redraw()


static func draw_icon(ci: CanvasItem, kind: StringName, rect: Rect2, gold: Color = GOLD_MAIN, accent: Color = JADE_ACCENT) -> void:
	var c := rect.get_center()
	var s := minf(rect.size.x, rect.size.y)
	var lw := maxf(2.0, s * 0.075)
	match kind:
		&"interact_talk":
			_draw_interact_talk(ci, c, s, lw, gold, accent)
		&"interact_chest":
			_draw_interact_chest(ci, c, s, lw, gold, accent)
		&"interact_pickup":
			_draw_interact_pickup(ci, c, s, lw, gold, accent)
		&"interact_herb":
			_draw_interact_herb(ci, c, s, lw, gold, accent)
		&"interact_mine":
			_draw_interact_mine(ci, c, s, lw, gold, accent)
		&"interact_door":
			_draw_interact_door(ci, c, s, lw, gold, accent)
		&"interact_gather":
			_draw_interact_gather(ci, c, s, lw, gold, accent)
		&"high_diff_pennant":
			_draw_high_diff_pennant(ci, c, s, lw, gold, accent)
		&"menu":
			_draw_menu_bars(ci, c, s, lw, gold, accent)
		&"menu_close":
			_draw_menu_close(ci, c, s, lw, gold)
		&"role":
			_draw_role(ci, c, s, lw, gold, accent)
		&"skill":
			_draw_skill_sword(ci, c, s, lw, gold, accent)
		&"quest":
			_draw_quest_scroll(ci, c, s, lw, gold, accent)
		&"life":
			_draw_life_herb(ci, c, s, lw, gold, accent)
		&"system":
			_draw_system_gear(ci, c, s, lw, gold, accent)
		&"joystick":
			_draw_mini_joystick(ci, c, s, lw, gold, accent)
		&"back":
			_draw_back_arrow(ci, c, s, lw, gold)


static func _draw_interact_talk(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	# 古风圆润对话气泡 + 左下尖尾 + 内部三点玉金光珠
	var rx := s * 0.38
	var ry := s * 0.28
	var bc := c + Vector2(0.0, -s * 0.05)
	var pts := PackedVector2Array()
	var segs := 28
	for i in range(segs):
		var a := float(i) / float(segs) * TAU
		var p := bc + Vector2(cos(a) * rx, sin(a) * ry)
		pts.append(p)
	# 半透明填充与金边
	ci.draw_colored_polygon(pts, Color(gold.r, gold.g, gold.b, 0.14))
	pts.append(pts[0])
	ci.draw_polyline(pts, gold, lw * 1.05, true)
	# 左下气泡小尾
	var tail := PackedVector2Array([
		bc + Vector2(-rx * 0.45, ry * 0.78),
		bc + Vector2(-rx * 0.78, ry * 1.38),
		bc + Vector2(-rx * 0.05, ry * 0.96),
	])
	ci.draw_colored_polygon(tail, Color(gold.r, gold.g, gold.b, 0.22))
	ci.draw_polyline(tail, gold, lw * 0.95, true)
	# 内部三颗圆点
	var dot_r := maxf(2.4, s * 0.058)
	for dx in [-s * 0.16, 0.0, s * 0.16]:
		ci.draw_circle(bc + Vector2(dx, 0.0), dot_r, gold)
	# 右上星芒点缀
	var sp := c + Vector2(rx * 0.82, -ry * 0.92)
	var sr := s * 0.09
	ci.draw_line(sp + Vector2(-sr, 0), sp + Vector2(sr, 0), accent, lw * 0.7, true)
	ci.draw_line(sp + Vector2(0, -sr), sp + Vector2(0, sr), accent, lw * 0.7, true)


static func _draw_interact_door(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	# 古风中式门框与门槛 + 向内步入箭头
	var w := s * 0.56
	var h := s * 0.64
	var top := c.y - h * 0.48
	var bot := c.y + h * 0.52
	var left := c.x - w * 0.5
	var right := c.x + w * 0.5
	# 门楣（略宽出檐）
	ci.draw_line(Vector2(left - s * 0.08, top), Vector2(right + s * 0.08, top), gold, lw * 1.2, true)
	# 左右门柱
	ci.draw_line(Vector2(left, top), Vector2(left, bot), gold, lw, true)
	ci.draw_line(Vector2(right, top), Vector2(right, bot), gold, lw, true)
	# 门内微光底
	ci.draw_rect(Rect2(left + lw * 0.5, top + lw * 0.5, w - lw, h - lw), Color(accent.r, accent.g, accent.b, 0.14), true)
	# 门槛
	ci.draw_line(Vector2(left - s * 0.06, bot), Vector2(right + s * 0.06, bot), gold, lw * 0.9, true)
	# 中央向上进入箭头
	var ay0 := bot - s * 0.12
	var ay1 := top + s * 0.18
	ci.draw_line(Vector2(c.x, ay0), Vector2(c.x, ay1), accent, lw, true)
	ci.draw_polyline(
		PackedVector2Array([Vector2(c.x - s * 0.12, ay1 + s * 0.12), Vector2(c.x, ay1), Vector2(c.x + s * 0.12, ay1 + s * 0.12)]),
		accent,
		lw,
		true
	)


static func _draw_interact_gather(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	# 四角大星芒 + 伴星（采集/开箱/拾取）
	var r := s * 0.36
	var inner := s * 0.11
	var pts := PackedVector2Array()
	for i in range(8):
		var a := float(i) * PI * 0.25
		var rad := r if (i % 2 == 0) else inner
		pts.append(c + Vector2(cos(a) * rad, sin(a) * rad))
	ci.draw_colored_polygon(pts, Color(gold.r, gold.g, gold.b, 0.28))
	pts.append(pts[0])
	ci.draw_polyline(pts, gold, lw, true)
	ci.draw_circle(c, s * 0.06, accent)
	# 右上小星
	var p2 := c + Vector2(s * 0.26, -s * 0.24)
	var sr := s * 0.09
	ci.draw_line(p2 + Vector2(-sr, 0), p2 + Vector2(sr, 0), accent, lw * 0.75, true)
	ci.draw_line(p2 + Vector2(0, -sr), p2 + Vector2(0, sr), accent, lw * 0.75, true)


static func _draw_interact_chest(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	# 古风带锁木宝箱（拱形箱盖 + 箱身 + 铜锁扣 + 微光）
	var w := s * 0.66
	var h := s * 0.50
	var left := c.x - w * 0.5
	var right := c.x + w * 0.5
	var lid_top := c.y - h * 0.54
	var seam_y := c.y - h * 0.06
	var bot := c.y + h * 0.50
	# 拱形箱盖
	var lid := PackedVector2Array([
		Vector2(left, seam_y),
		Vector2(left + w * 0.08, lid_top + h * 0.08),
		Vector2(c.x, lid_top),
		Vector2(right - w * 0.08, lid_top + h * 0.08),
		Vector2(right, seam_y),
	])
	ci.draw_colored_polygon(lid, Color(gold.r, gold.g, gold.b, 0.24))
	ci.draw_polyline(lid, gold, lw * 1.0, true)
	# 箱身
	var body := Rect2(Vector2(left, seam_y), Vector2(w, bot - seam_y))
	ci.draw_rect(body, Color(gold.r, gold.g, gold.b, 0.14), true)
	ci.draw_rect(body, gold, false, lw * 1.0)
	# 竖向铜箍带
	for bx in [left + w * 0.22, right - w * 0.22]:
		ci.draw_line(Vector2(bx, lid_top + h * 0.06), Vector2(bx, bot), Color(gold.r, gold.g, gold.b, 0.65), lw * 0.7, true)
	# 中央锁扣（翠玉金框）
	var lock_w := s * 0.14
	var lock_h := s * 0.16
	var lock_rect := Rect2(Vector2(c.x - lock_w * 0.5, seam_y - lock_h * 0.35), Vector2(lock_w, lock_h))
	ci.draw_rect(lock_rect, Color(accent.r, accent.g, accent.b, 0.45), true)
	ci.draw_rect(lock_rect, gold, false, lw * 0.85)
	ci.draw_circle(Vector2(c.x, seam_y + lock_h * 0.18), maxf(1.8, s * 0.026), gold)
	# 箱盖上方微星
	var sp := Vector2(c.x + w * 0.32, lid_top - s * 0.08)
	var sr := s * 0.075
	ci.draw_line(sp + Vector2(-sr, 0), sp + Vector2(sr, 0), accent, lw * 0.65, true)
	ci.draw_line(sp + Vector2(0, -sr), sp + Vector2(0, sr), accent, lw * 0.65, true)


static func _draw_interact_pickup(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	# 拾取物件：古风束口行囊包裹 + 上方拾取光束箭头
	var bc := c + Vector2(0.0, s * 0.10)
	var rx := s * 0.28
	var ry := s * 0.23
	var bag := PackedVector2Array([
		bc + Vector2(-rx * 0.45, -ry * 0.85),
		bc + Vector2(rx * 0.45, -ry * 0.85),
		bc + Vector2(rx, -ry * 0.05),
		bc + Vector2(rx * 0.82, ry * 0.88),
		bc + Vector2(-rx * 0.82, ry * 0.88),
		bc + Vector2(-rx, -ry * 0.05),
	])
	ci.draw_colored_polygon(bag, Color(gold.r, gold.g, gold.b, 0.20))
	bag.append(bag[0])
	ci.draw_polyline(bag, gold, lw * 1.0, true)
	# 束口结耳
	var neck_y := bc.y - ry * 0.85
	ci.draw_line(Vector2(c.x - rx * 0.56, neck_y), Vector2(c.x + rx * 0.56, neck_y), accent, lw * 0.95, true)
	ci.draw_polyline(
		PackedVector2Array([
			Vector2(c.x - rx * 0.46, neck_y - s * 0.11),
			Vector2(c.x, neck_y),
			Vector2(c.x + rx * 0.46, neck_y - s * 0.11),
		]),
		gold,
		lw * 0.85,
		true
	)
	# 上方拾取星芒与小手/提拉指示
	var ay1 := c.y - s * 0.36
	var ay0 := neck_y - s * 0.04
	ci.draw_line(Vector2(c.x, ay0), Vector2(c.x, ay1), accent, lw * 0.95, true)
	ci.draw_polyline(
		PackedVector2Array([
			Vector2(c.x - s * 0.11, ay1 + s * 0.10),
			Vector2(c.x, ay1),
			Vector2(c.x + s * 0.11, ay1 + s * 0.10),
		]),
		accent,
		lw * 0.95,
		true
	)


static func _draw_interact_herb(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	# 采药：三叶灵草株 + 嫩茎与药露珠
	var base := c + Vector2(0.0, s * 0.32)
	var mid := c + Vector2(0.0, s * 0.02)
	# 主叶（中上）
	var top_leaf := PackedVector2Array([
		mid,
		c + Vector2(-s * 0.13, -s * 0.16),
		c + Vector2(0.0, -s * 0.36),
		c + Vector2(s * 0.13, -s * 0.16),
	])
	# 左叶
	var left_leaf := PackedVector2Array([
		mid + Vector2(-s * 0.02, s * 0.08),
		c + Vector2(-s * 0.24, s * 0.06),
		c + Vector2(-s * 0.36, -s * 0.10),
		c + Vector2(-s * 0.14, -s * 0.08),
	])
	# 右叶
	var right_leaf := PackedVector2Array([
		mid + Vector2(s * 0.02, s * 0.08),
		c + Vector2(s * 0.14, -s * 0.08),
		c + Vector2(s * 0.36, -s * 0.10),
		c + Vector2(s * 0.24, s * 0.06),
	])
	for leaf in [top_leaf, left_leaf, right_leaf]:
		ci.draw_colored_polygon(leaf, Color(accent.r, accent.g, accent.b, 0.30))
		var ring := PackedVector2Array(leaf)
		ring.append(leaf[0])
		ci.draw_polyline(ring, gold, lw * 0.9, true)
	# 茎与叶脉
	ci.draw_line(base, c + Vector2(0.0, -s * 0.22), accent, lw * 0.95, true)
	ci.draw_line(mid + Vector2(0.0, s * 0.05), c + Vector2(-s * 0.24, -s * 0.04), accent, lw * 0.7, true)
	ci.draw_line(mid + Vector2(0.0, s * 0.05), c + Vector2(s * 0.24, -s * 0.04), accent, lw * 0.7, true)
	# 根土小弧
	ci.draw_arc(base + Vector2(0.0, s * 0.06), s * 0.18, PI * 1.15, PI * 1.85, 16, gold, lw * 0.85, true)
	# 右上药露珠
	ci.draw_circle(c + Vector2(s * 0.24, -s * 0.26), maxf(2.4, s * 0.045), accent)


static func _draw_interact_mine(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	# 采矿：斜立双头矿镐（鹤嘴锄）+ 右下晶石块
	var dir := Vector2(1.0, -1.0).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var handle_bot := c - dir * (s * 0.36) + Vector2(-s * 0.04, s * 0.04)
	var head_center := c + dir * (s * 0.18) + Vector2(-s * 0.04, s * 0.04)
	# 木柄
	ci.draw_line(handle_bot, head_center + dir * (s * 0.07), gold, lw * 1.15, true)
	# 弧形镐头（两端尖锐）
	var tip_l := head_center - perp * (s * 0.34) - dir * (s * 0.09)
	var tip_r := head_center + perp * (s * 0.34) - dir * (s * 0.09)
	var head_poly := PackedVector2Array([
		tip_l,
		head_center + dir * (s * 0.08) - perp * (s * 0.10),
		head_center + dir * (s * 0.10),
		head_center + dir * (s * 0.08) + perp * (s * 0.10),
		tip_r,
		head_center - dir * (s * 0.05) + perp * (s * 0.10),
		head_center - dir * (s * 0.05) - perp * (s * 0.10),
	])
	ci.draw_colored_polygon(head_poly, Color(gold.r, gold.g, gold.b, 0.32))
	head_poly.append(tip_l)
	ci.draw_polyline(head_poly, gold, lw * 0.95, true)
	# 右下矿石棱块
	var ore_c := c + Vector2(s * 0.20, s * 0.22)
	var ore := PackedVector2Array([
		ore_c + Vector2(-s * 0.14, s * 0.10),
		ore_c + Vector2(-s * 0.12, -s * 0.07),
		ore_c + Vector2(s * 0.02, -s * 0.14),
		ore_c + Vector2(s * 0.15, -s * 0.03),
		ore_c + Vector2(s * 0.12, s * 0.11),
	])
	ci.draw_colored_polygon(ore, Color(accent.r, accent.g, accent.b, 0.30))
	ore.append(ore[0])
	ci.draw_polyline(ore, accent, lw * 0.85, true)
	ci.draw_line(ore_c + Vector2(-s * 0.02, -s * 0.12), ore_c + Vector2(s * 0.03, s * 0.09), gold, lw * 0.55, true)


static func _draw_high_diff_pennant(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, _accent: Color) -> void:
	# 高难度委托红色燕尾锦旗（金杆 + 朱红金边燕尾旗面 + 旗心金菱）
	var crimson := Color("#c92a2a")
	var crimson_bright := Color("#e84a42")
	var w := s * 0.62
	var h := s * 0.78
	var top := c.y - h * 0.46
	var bot := c.y + h * 0.50
	var left := c.x - w * 0.48
	var right := c.x + w * 0.48
	# 顶部横杆与双金珠
	ci.draw_line(Vector2(left - s * 0.08, top), Vector2(right + s * 0.08, top), gold, lw * 1.05, true)
	ci.draw_circle(Vector2(left - s * 0.08, top), maxf(1.8, lw * 0.65), gold)
	ci.draw_circle(Vector2(right + s * 0.08, top), maxf(1.8, lw * 0.65), gold)
	# 朱红燕尾旗面
	var notch_y := bot - h * 0.24
	var flag_pts := PackedVector2Array([
		Vector2(left, top + lw * 0.4),
		Vector2(right, top + lw * 0.4),
		Vector2(right, bot),
		Vector2(c.x, notch_y),
		Vector2(left, bot),
	])
	ci.draw_colored_polygon(flag_pts, crimson)
	# 内层高光
	var inner_pts := PackedVector2Array([
		Vector2(left + w * 0.12, top + h * 0.12),
		Vector2(right - w * 0.12, top + h * 0.12),
		Vector2(right - w * 0.12, bot - h * 0.16),
		Vector2(c.x, notch_y - h * 0.08),
		Vector2(left + w * 0.12, bot - h * 0.16),
	])
	ci.draw_colored_polygon(inner_pts, crimson_bright)
	flag_pts.append(flag_pts[0])
	ci.draw_polyline(flag_pts, gold, maxf(1.4, lw * 0.75), true)
	# 旗心金色剑菱徽记
	var mc := Vector2(c.x, top + h * 0.38)
	var dr := s * 0.11
	var diamond := PackedVector2Array([
		mc + Vector2(0.0, -dr * 1.25),
		mc + Vector2(dr * 0.85, 0.0),
		mc + Vector2(0.0, dr * 1.25),
		mc + Vector2(-dr * 0.85, 0.0),
	])
	ci.draw_colored_polygon(diamond, gold)


static func _draw_menu_bars(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	# 武侠三横菜单杠 + 中心菱形金点
	var half := s * 0.30
	var dy := s * 0.20
	for idx in [-1, 0, 1]:
		var y := c.y + float(idx) * dy
		var w := half * (1.08 if idx == 0 else 0.88)
		ci.draw_line(Vector2(c.x - w, y), Vector2(c.x + w, y), gold, lw * 1.15, true)
		ci.draw_circle(Vector2(c.x - w, y), lw * 0.55, gold)
		ci.draw_circle(Vector2(c.x + w, y), lw * 0.55, gold)
	# 中央点缀翠玉微点
	var d := s * 0.055
	ci.draw_colored_polygon(
		PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]),
		accent
	)


static func _draw_menu_close(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color) -> void:
	var r := s * 0.25
	ci.draw_line(c + Vector2(-r, -r), c + Vector2(r, r), gold, lw * 1.2, true)
	ci.draw_line(c + Vector2(r, -r), c + Vector2(-r, r), gold, lw * 1.2, true)


static func _draw_role(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	# 侠客头像与衣领双肩剪影
	var head_c := c + Vector2(0.0, -s * 0.18)
	var head_r := s * 0.16
	ci.draw_circle(head_c, head_r, Color(gold.r, gold.g, gold.b, 0.22))
	ci.draw_arc(head_c, head_r, 0.0, TAU, 24, gold, lw, true)
	# 发髻微点
	ci.draw_circle(head_c + Vector2(0.0, -head_r - s * 0.045), s * 0.05, gold)
	# 双肩交领弧
	var sh_c := c + Vector2(0.0, s * 0.36)
	var sh_r := s * 0.34
	ci.draw_arc(sh_c, sh_r, PI * 1.15, PI * 1.85, 20, gold, lw * 1.05, true)
	# 交领 V 纹
	ci.draw_polyline(
		PackedVector2Array([
			c + Vector2(-s * 0.12, s * 0.08),
			c + Vector2(0.0, s * 0.22),
			c + Vector2(s * 0.12, s * 0.08),
		]),
		accent,
		lw * 0.85,
		true
	)


static func _draw_skill_sword(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	# 45° 斜立古风长剑（剑尖右上，剑柄左下）
	var dir := Vector2(1.0, -1.0).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var tip := c + dir * (s * 0.40)
	var guard := c - dir * (s * 0.14)
	var pommel := c - dir * (s * 0.36)
	# 剑身菱形填充 + 中脊玉光
	var blade := PackedVector2Array([
		tip,
		guard + perp * (s * 0.075),
		guard - perp * (s * 0.075),
	])
	ci.draw_colored_polygon(blade, Color(gold.r, gold.g, gold.b, 0.24))
	blade.append(tip)
	ci.draw_polyline(blade, gold, lw * 0.9, true)
	ci.draw_line(guard, tip - dir * (s * 0.07), accent, lw * 0.65, true)
	# 护手
	ci.draw_line(guard - perp * (s * 0.17), guard + perp * (s * 0.17), gold, lw * 1.15, true)
	# 剑柄与剑首
	ci.draw_line(guard, pommel, gold, lw * 1.05, true)
	ci.draw_circle(pommel, s * 0.055, gold)


static func _draw_quest_scroll(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	# 古风展开卷轴（上下双轴 + 卷面三行字纹）
	var w := s * 0.48
	var h := s * 0.62
	var box := Rect2(c - Vector2(w * 0.5, h * 0.5), Vector2(w, h))
	ci.draw_rect(box, Color(gold.r, gold.g, gold.b, 0.14), true)
	ci.draw_rect(box, gold, false, lw * 0.95)
	# 上下卷轴木杆
	var rod_ext := s * 0.09
	ci.draw_line(Vector2(box.position.x - rod_ext, box.position.y), Vector2(box.end.x + rod_ext, box.position.y), gold, lw * 1.25, true)
	ci.draw_line(Vector2(box.position.x - rod_ext, box.end.y), Vector2(box.end.x + rod_ext, box.end.y), gold, lw * 1.25, true)
	# 卷内墨线
	for idx in range(3):
		var y := box.position.y + h * (0.28 + float(idx) * 0.22)
		var line_w := w * (0.62 if idx < 2 else 0.40)
		var col := accent if idx == 0 else gold
		ci.draw_line(Vector2(box.position.x + w * 0.18, y), Vector2(box.position.x + w * 0.18 + line_w, y), col, lw * 0.8, true)


static func _draw_life_herb(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	# 灵药草叶（主叶 + 侧嫩叶 + 翠玉叶脉）
	var stem_b := c + Vector2(-s * 0.18, s * 0.34)
	var leaf_t := c + Vector2(s * 0.28, -s * 0.32)
	var pts := PackedVector2Array([
		stem_b + Vector2(s * 0.08, -s * 0.08),
		c + Vector2(-s * 0.22, -s * 0.10),
		c + Vector2(s * 0.02, -s * 0.32),
		leaf_t,
		c + Vector2(s * 0.30, s * 0.02),
		c + Vector2(s * 0.08, s * 0.22),
	])
	ci.draw_colored_polygon(pts, Color(accent.r, accent.g, accent.b, 0.24))
	pts.append(pts[0])
	ci.draw_polyline(pts, gold, lw * 0.95, true)
	ci.draw_line(stem_b, leaf_t - Vector2(s * 0.06, -s * 0.06), accent, lw * 0.85, true)


static func _draw_system_gear(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	# 古风八角齿轮罗盘
	var outer := s * 0.35
	var inner := s * 0.24
	for i in range(8):
		var a := float(i) * PI * 0.25
		var p0 := c + Vector2(cos(a), sin(a)) * inner
		var p1 := c + Vector2(cos(a), sin(a)) * outer
		ci.draw_line(p0, p1, gold, lw * 1.25, true)
	ci.draw_circle(c, inner, Color(gold.r, gold.g, gold.b, 0.16))
	ci.draw_arc(c, inner, 0.0, TAU, 24, gold, lw, true)
	ci.draw_arc(c, s * 0.11, 0.0, TAU, 18, accent, lw * 0.9, true)


static func _draw_mini_joystick(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color, accent: Color) -> void:
	ci.draw_arc(c, s * 0.36, 0.0, TAU, 24, gold, lw * 0.9, true)
	ci.draw_circle(c, s * 0.15, Color(accent.r, accent.g, accent.b, 0.35))
	ci.draw_arc(c, s * 0.15, 0.0, TAU, 16, gold, lw * 0.85, true)


static func _draw_back_arrow(ci: CanvasItem, c: Vector2, s: float, lw: float, gold: Color) -> void:
	var r := s * 0.26
	ci.draw_line(c + Vector2(r, 0), c + Vector2(-r, 0), gold, lw * 1.1, true)
	ci.draw_polyline(
		PackedVector2Array([c + Vector2(-r * 0.15, -r * 0.78), c + Vector2(-r, 0), c + Vector2(-r * 0.15, r * 0.78)]),
		gold,
		lw * 1.1,
		true
	)


class _IconDrawNode extends Control:
	var icon_kind: StringName = &"interact_talk"
	var gold_color: Color = GOLD_MAIN
	var accent_color: Color = JADE_ACCENT
	var draw_fn: Callable

	func _draw() -> void:
		if draw_fn.is_valid():
			draw_fn.call(self, icon_kind, Rect2(Vector2.ZERO, size), gold_color, accent_color)
