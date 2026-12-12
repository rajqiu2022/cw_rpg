extends Node

const WALK_PLAYER := preload("res://scripts/field/click_walk_player.gd")
const CLICK_MOTION := preload("res://scripts/field/click_walk_motion.gd")
const PATH := preload("res://scripts/field/local_click_path.gd")
const NATIVE_TERRAIN := preload("res://scripts/field/native_click_terrain.gd")
const WALK_EFFECT := preload("res://scripts/field/click_walk_effect.gd")
const QUEST_MARKER := preload("res://scripts/ui/field_quest_marker.gd")
const CITY := preload("res://scripts/city/luoyang_layered_v3_contract.gd")
const RESOURCE_OUTLINE := preload("res://shaders/interaction_outline.gdshader")
const OPENING_QUEST := &"q_ch1_main_find_master"
const TALK_DISTANCE := 99.0
const APPROACH_DISTANCE := 82.0

var objective_npc: NPCNode
var _field: Node
var _click := Vector2.INF
var _destination_effect: Node2D
var _overhead: Label
var _marker_time := 0.0
var _objective_timer := 0.0
var _hovered_npc: NPCNode
var _hovered_exit: ExitZone
var _hovered_resource: Sprite2D
var _resource_material: ShaderMaterial
var _previous_material: Material
var _hover_poll := 0.0
var _target_npc: NPCNode
var _target_exit: ExitZone
var _target_resource: Dictionary = {}
var _moving_to_resource := false
var _moving_to_exit := false
var _target_anchor := Vector2.INF
var _target_attempts := 0


func _ready() -> void:
	_field = get_parent()
	EventBus.scene_entered.connect(_on_scene_entered)
	QuestManager.active_quests_changed.connect(_refresh_objective)


func _on_scene_entered(id: StringName) -> void:
	if (id == &"linxi_tutorial" and GameState.current_chapter == 1
			and not GameState.get_flag(&"master_farewell_done") and not GameState.get_flag(&"got_sword")
			and not GameState.get_flag(&"chapter1_complete") and QuestManager.get_current_main_quest() == null):
		# Pre-existing opening saves can resume without replaying the monologue.
		_restore_opening_quest.call_deferred()
	_refresh_objective()


func _restore_opening_quest() -> void:
	if _field == get_tree().current_scene and QuestManager.get_current_main_quest() == null:
		QuestManager.accept(OPENING_QUEST)


func _process(delta: float) -> void:
	_objective_timer += delta
	if _objective_timer >= 0.12:
		_objective_timer = 0.0
		_refresh_objective()
	if is_instance_valid(_overhead) and is_instance_valid(objective_npc):
		_marker_time += delta
		var nameplate: Label = objective_npc.get("_name_label")
		var head_top := nameplate.position.y if is_instance_valid(nameplate) else -150.0
		_overhead.position = Vector2(-_overhead.size.x * 0.5, head_top - 43.0 + sin(_marker_time * TAU / 1.3) * 6.0)
	var can_walk := _can_walk()
	if not can_walk:
		_target_npc = null
		_target_exit = null
		_target_resource.clear()
		var player := _field.get("_player") as Player
		if is_instance_valid(player) and player.has_meta(CLICK_MOTION.ACTOR_META):
			CLICK_MOTION.cancel(player)
	if not can_walk and not _can_point():
		_set_hovered_exit(null)
		_set_hovered_npc(null)
		_set_hovered_resource(null)
		return
	if PlatformBridge.is_mobile_runtime():
		return
	_hover_poll += delta
	if _hover_poll >= 0.05:
		_hover_poll = 0.0
		_refresh_hover(get_viewport().get_mouse_position())


func _refresh_hover(point: Vector2) -> void:
	var viewport := get_viewport()
	var mini: Control = _field.get("_world_travel_minimap")
	var hovered_control := viewport.gui_get_hovered_control()
	if (not viewport.get_visible_rect().has_point(point) or hovered_control is BaseButton
			or _pointer_over_minimap(mini, point)):
		_set_hovered_exit(null)
		_set_hovered_npc(null)
		_set_hovered_resource(null)
		return
	var exit := _exit_at_pointer(point, false)
	_set_hovered_exit(exit)
	var npc := _npc_at_pointer(point, true) if exit == null else null
	_set_hovered_npc(npc)
	var resource := _resource_at_pointer(point) if npc == null and exit == null else {}
	_set_hovered_resource(resource.get("sprite") as Sprite2D)


func _resource_at_pointer(point: Vector2) -> Dictionary:
	var front: Dictionary = {}
	var front_depth := -INF
	var hit_pad := 18.0 if PlatformBridge.is_mobile_runtime() else 9.0
	for provider: Node in [LifeSkills, AdventureRuntime, _field]:
		for target: Dictionary in provider.call("pointer_resources", _field):
			var sprite := target.get("sprite") as Sprite2D
			if not is_instance_valid(sprite) or not _field.call("_pointer_hits_sprite", sprite, point, hit_pad):
				continue
			var node: Node2D = target.node
			if node.global_position.y >= front_depth:
				front_depth = node.global_position.y
				front = target
	return front


func _set_hovered_resource(sprite: Sprite2D) -> void:
	if sprite == _hovered_resource:
		return
	if is_instance_valid(_hovered_resource) and _hovered_resource.material == _resource_material:
		_hovered_resource.material = _previous_material
	_hovered_resource = sprite
	_previous_material = null
	if not is_instance_valid(sprite):
		return
	if _resource_material == null:
		_resource_material = ShaderMaterial.new()
		_resource_material.shader = RESOURCE_OUTLINE
		_resource_material.set_shader_parameter("base_strength", 0.0)
	var projection := sprite.get_global_transform_with_canvas()
	var texel_scale := maxf(0.03, minf(projection.x.length(), projection.y.length()))
	_resource_material.set_shader_parameter("outline_width", clampf(1.8 / texel_scale, 3.0, 44.0))
	_resource_material.set_shader_parameter("pulse", 1.0)
	_previous_material = sprite.material
	sprite.material = _resource_material


func _set_hovered_exit(exit: ExitZone) -> void:
	if exit == _hovered_exit:
		return
	if is_instance_valid(_hovered_exit):
		_hovered_exit.set_pointer_hovered(false)
	_hovered_exit = exit
	if is_instance_valid(_hovered_exit):
		_hovered_exit.set_pointer_hovered(true)


func _npc_at_pointer(point: Vector2, retain_hover := false) -> NPCNode:
	# Callers give drawn exits priority before picking the frontmost NPC.
	var target: NPCNode
	var loose_target: NPCNode
	var front := -INF
	var loose_distance := INF
	for npc: NPCNode in _field.get("_npc_nodes"):
		if not is_instance_valid(npc) or not npc.can_pointer_interact() or npc.sprite.texture == null:
			continue
		var sprite: Sprite2D = npc.sprite
		var transform := sprite.get_global_transform_with_canvas()
		var rect := sprite.get_rect()
		var anchor := transform * rect.get_center()
		var half_size := Vector2(minf(rect.size.x, rect.size.y * 0.72) * transform.x.length(), rect.size.y * transform.y.length()) * 0.5
		var body := Rect2(anchor - half_size, half_size * 2.0)
		if _field.call("_pointer_hits_sprite", sprite, point) and npc.get_depth_sort_y() > front:
			front = npc.get_depth_sort_y()
			target = npc
		var margin := 26.0 if PlatformBridge.is_mobile_runtime() else (20.0 if retain_hover and npc == _hovered_npc else 10.0)
		if body.grow(margin).has_point(point) and anchor.distance_squared_to(point) < loose_distance:
			loose_distance = anchor.distance_squared_to(point)
			loose_target = npc
	return target if target != null else loose_target


func _set_hovered_npc(npc: NPCNode) -> void:
	if npc == _hovered_npc:
		return
	if is_instance_valid(_hovered_npc):
		_hovered_npc.set_pointer_hovered(false)
	_hovered_npc = npc
	if is_instance_valid(npc):
		npc.set_pointer_hovered(true)


func _refresh_objective() -> void:
	var scene: SceneScript = _field.get("_current_scene")
	var quest := QuestManager.get_current_main_quest()
	var target: Dictionary = quest.get_meta(&"field_objective", {}) if quest != null else {}
	var found: NPCNode
	if scene != null and scene.scene_id == StringName(target.get("scene", "")):
		for npc: NPCNode in _field.get("_npc_nodes"):
			if is_instance_valid(npc) and npc.npc_id == target.get("npc_id"):
				found = npc
				break
	if is_instance_valid(_overhead) and objective_npc == found:
		return
	if is_instance_valid(_overhead):
		_overhead.hide()
		_overhead.queue_free()
	_overhead = null
	objective_npc = found
	if found == null:
		return
	_overhead = QUEST_MARKER.new()
	_overhead.name = "MainQuestMarker"
	_overhead.z_index = 201
	found.add_child(_overhead)


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	var te := event as InputEventScreenTouch
	var is_mouse_press: bool = mb != null and mb.device >= 0 and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	var is_touch_press: bool = te != null and te.device >= 0 and te.pressed
	if not is_mouse_press and not is_touch_press:
		return
	if not _can_walk():
		return
	var pointer_pos: Vector2 = mb.position if is_mouse_press else te.position
	var viewport := get_viewport()
	var mini: Control = _field.get("_world_travel_minimap")
	if _pointer_over_minimap(mini, pointer_pos):
		viewport.set_input_as_handled()
		return
	var player := _field.get("_player") as Player
	CLICK_MOTION.cancel(player)
	_click = Vector2.INF
	_target_npc = null
	_target_exit = null
	_target_resource = {}
	var exit := _exit_at_pointer(pointer_pos, false)
	var npc := _npc_at_pointer(pointer_pos) if exit == null else null
	var resource := _resource_at_pointer(pointer_pos) if exit == null and npc == null else {}
	if exit == null and npc == null and resource.is_empty():
		exit = _exit_at_pointer(pointer_pos, true)
	if exit != null:
		_field.call("_remember_interaction_spawn")
		if not exit.try_interact():
			_target_exit = exit
			_moving_to_exit = false
	elif npc != null:
		_queue_npc_approach(npc)
	elif not resource.is_empty():
		_target_resource = resource
		_moving_to_resource = false
	elif not _field.call("_dispatch_pointer_interaction", pointer_pos):
		var world: Node2D = _field.get("world_container")
		_click = world.get_global_transform() * (world.get_global_transform_with_canvas().affine_inverse() * pointer_pos)
	viewport.set_input_as_handled()


func _exit_at_pointer(point: Vector2, include_ground: bool) -> ExitZone:
	var zones: Array = _field.get("_exit_nodes").duplicate()
	if "town_exit" in _field and is_instance_valid(_field.get("town_exit")):
		zones.append(_field.get("town_exit"))
	var nearest := INF
	var picked: ExitZone
	for zone: ExitZone in zones:
		if not is_instance_valid(zone) or not zone.is_visible_in_tree():
			continue
		var marker: Sprite2D = zone.marker_visual
		var prompt: Label = zone.prompt
		var hit: bool = _field.call("_pointer_hits_sprite", marker, point, 9.0)
		if not hit and is_instance_valid(prompt) and prompt.is_visible_in_tree():
			var local := prompt.get_global_transform_with_canvas().affine_inverse() * point
			var width := prompt.get_theme_font("font").get_string_size(
				prompt.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, prompt.get_theme_font_size("font_size")
			).x
			var left := 0.0
			match prompt.horizontal_alignment:
				HORIZONTAL_ALIGNMENT_CENTER: left = (prompt.size.x - width) * 0.5
				HORIZONTAL_ALIGNMENT_RIGHT: left = prompt.size.x - width
			hit = Rect2(left, 0.0, width, prompt.size.y).grow(3.0).has_point(local)
		if not hit and include_ground:
			hit = _field.call("_pointer_hits_area", zone, point)
		if hit:
			var anchor := marker.get_global_transform_with_canvas().origin if marker != null else zone.get_global_transform_with_canvas().origin
			var distance := anchor.distance_squared_to(point)
			if distance < nearest:
				nearest = distance
				picked = zone
	return picked


func _queue_npc_approach(npc: NPCNode) -> void:
	_target_npc = npc
	_target_anchor = Vector2.INF
	_target_attempts = 0


func _pointer_over_minimap(minimap: Control, position: Vector2) -> bool:
	if not is_instance_valid(minimap) or not minimap.is_visible_in_tree():
		return false
	var overlay := minimap.get_node_or_null("PureMapIcons02c") as Control
	if not is_instance_valid(overlay):
		overlay = minimap
	if not "_map_rect" in overlay:
		return false
	return overlay.is_visible_in_tree() and Rect2(overlay.get("_map_rect")).has_point(overlay.get_global_transform_with_canvas().affine_inverse() * position)


func _can_point() -> bool:
	if (_field != get_tree().current_scene or _field.get("_scene_rebuilding") or _field.get("_resident_parked")
			or _field.get("_system_panel_open") or _field.get("_encounter_locked") or DialogPlayer.is_playing()
			or LoadingManager.get("_transition_active") or LoadingManager.get("_external_active")):
		return false
	var player := _field.get("_player") as Player
	return is_instance_valid(player) and player.can_move


func _can_walk() -> bool:
	if not _can_point():
		return false
	if _field.get("_player") is WALK_PLAYER:
		return true
	var native: Node = _field.get("native_town")
	return is_instance_valid(native) and native.has_meta(CLICK_MOTION.ACTOR_META) and native.get("controls_enabled") and not native.get("show_details")


func _physics_process(_delta: float) -> void:
	if not _click.is_finite() and not is_instance_valid(_target_npc) and not is_instance_valid(_target_exit) and _target_resource.is_empty():
		return
	var point := _click
	_click = Vector2.INF
	if not _can_walk():
		return
	var player := _field.get("_player") as Player
	if not _target_resource.is_empty():
		var node: Variant = _target_resource.node
		if (not is_instance_valid(node) or not node.is_visible_in_tree()
				or Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO):
			_target_resource = {}
			CLICK_MOTION.cancel(player)
			return
		if _target_resource.reach.call(player.global_position):
			var target := _target_resource
			_target_resource = {}
			CLICK_MOTION.cancel(player)
			_activate_resource.call_deferred(target)
			return
		if _moving_to_resource:
			if not player.has_meta(CLICK_MOTION.ACTOR_META):
				_cancel_resource_approach()
			return
	if _target_npc != null and (not is_instance_valid(_target_npc) or not _target_npc.can_pointer_interact()
			or Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO):
		_target_npc = null
		CLICK_MOTION.cancel(player)
		return
	if is_instance_valid(_target_exit):
		if Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO:
			_target_exit = null
			CLICK_MOTION.cancel(player)
			return
		if _moving_to_exit:
			if not player.has_meta(CLICK_MOTION.ACTOR_META):
				var exit := _target_exit
				_target_exit = null
				_enter_on_arrival.call_deferred(exit)
			return
	var body := player.get_node("CollisionShape2D") as CollisionShape2D
	if body == null or body.disabled or body.shape == null:
		return
	var terrain := _click_terrain(player)
	var visual_offset := player.get_depth_sort_y() - player.global_position.y
	var space := player.get_world_2d().direct_space_state
	if is_instance_valid(_target_npc):
		var target := _target_npc
		if player.global_position.distance_to(target.global_position) <= TALK_DISTANCE and _clear_to_npc(player, target, player.global_position, terrain, space):
			_target_npc = null
			CLICK_MOTION.cancel(player)
			_interact_on_arrival.call_deferred(target)
			return
		var shifted := target.global_position.distance_to(_target_anchor) > 54.0
		if player.has_meta(CLICK_MOTION.ACTOR_META) and not shifted:
			return
		if not shifted and _target_attempts >= 2:
			_cancel_npc_approach(player, target)
			return
		_target_anchor = target.global_position
		_target_attempts += 1
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = body.shape
	query.exclude = [player.get_rid()]
	query.collision_mask = player.collision_mask
	var shape_transform := body.global_transform
	var start := player.global_position
	var shape_offset := shape_transform.origin - start
	var sweep_clear := func(from: Vector2, to: Vector2, mask: int) -> bool:
		if from.is_equal_approx(to):
			return true
		query.transform = Transform2D(shape_transform.x, shape_transform.y, from + shape_offset)
		query.collision_mask = mask
		query.motion = to - from
		var motion := space.cast_motion(query)
		return motion.size() == 2 and motion[0] >= 0.999
	var standable := func(pos: Vector2) -> bool:
		query.transform = Transform2D(shape_transform.x, shape_transform.y, pos + shape_offset)
		query.collision_mask = terrain.collision_mask(pos) if terrain != null else player.collision_mask
		query.motion = Vector2.ZERO
		return _is_walkable(player, pos) and space.intersect_shape(query, 1).is_empty()
	var segment_clear := func(from: Vector2, to: Vector2) -> bool:
		var samples := maxi(1, ceili(from.distance_to(to) / 12.0))
		var anchor := from
		var previous := from
		var mask: int = terrain.collision_mask(from) if terrain != null else player.collision_mask
		for i in range(1, samples + 1):
			var position := from.lerp(to, float(i) / samples)
			if not _is_walkable(player, position):
				return false
			if terrain != null:
				if not terrain.connects(previous, position):
					return false
				var new_mask: int = terrain.collision_mask(position)
				if new_mask != mask:
					if not sweep_clear.call(anchor, previous, mask) or not sweep_clear.call(previous, position, mask | new_mask):
						return false
					anchor = position
					mask = new_mask
			previous = position
		return sweep_clear.call(anchor, to, mask)
	var view := get_viewport()
	var view_diagonal := view.get_canvas_transform().affine_inverse().basis_xform(view.get_visible_rect().size).length()
	var route: PackedVector2Array
	if is_instance_valid(_target_npc):
		var goals := _npc_approach_points(player, _target_npc, terrain, space)
		route = PATH.find_route_to_any(start, goals, view_diagonal, standable, segment_clear)
		if route.is_empty():
			_cancel_npc_approach(player, _target_npc)
			return
		if _target_attempts == 1:
			var finish: Vector2 = route[-1]
			var elevation: float = terrain.visual_height(finish) if terrain != null else -visual_offset
			_show_destination(finish - Vector2(0, elevation), true)
	elif is_instance_valid(_target_exit):
		var goals := _exit_approach_points(_target_exit)
		route = PATH.find_route_to_any(start, goals, view_diagonal, standable, segment_clear)
		if route.is_empty():
			var marker := _target_exit.marker_visual
			_show_destination(marker.global_position if is_instance_valid(marker) else _target_exit.global_position, false)
			_target_exit = null
			EventBus.toast_requested.emit("这里走不到入口，试着从另一侧靠近。")
			return
		_moving_to_exit = true
		var finish: Vector2 = route[-1]
		var elevation: float = terrain.visual_height(finish) if terrain != null else -visual_offset
		_show_destination(finish - Vector2(0, elevation), true)
	elif not _target_resource.is_empty():
		var foot: Vector2 = _target_resource.node.global_position
		var toward := foot.direction_to(start)
		var goals := PackedVector2Array()
		for radius: float in [62.0, 88.0, 40.0]:
			for step in 8:
				var goal := foot + toward.rotated(step * TAU / 8.0) * radius
				if standable.call(goal) and _target_resource.reach.call(goal):
					goals.append(goal)
		route = PATH.find_route_to_any(start, goals, view_diagonal, standable, segment_clear)
		if route.is_empty():
			_cancel_resource_approach()
			return
		_moving_to_resource = true
		_show_destination(route[-1], true)
	else:
		var goal: Vector2 = terrain.ground_from_projection(point) if terrain != null else point - Vector2(0, visual_offset)
		route = PATH.find_route(start, goal, view_diagonal, standable, segment_clear)
		_show_destination(point, not route.is_empty())
	if not route.is_empty():
		CLICK_MOTION.follow(player, route)


func _cancel_resource_approach() -> void:
	_show_destination(_target_resource.node.global_position, false)
	_target_resource = {}
	EventBus.toast_requested.emit("这里过不去，试着从另一侧靠近。")


func _activate_resource(target: Dictionary) -> void:
	if _can_walk() and is_instance_valid(target.node) and target.node.is_visible_in_tree():
		_field.call("_remember_interaction_spawn")
		target.activate.call()


func _exit_approach_points(exit: ExitZone) -> PackedVector2Array:
	var doorway := exit.get_node_or_null("DoorwayPolygon") as CollisionPolygon2D
	var points := PackedVector2Array([exit.global_position])
	if doorway != null:
		var center := Vector2.ZERO
		for corner in doorway.polygon:
			center += corner
		center /= doorway.polygon.size()
		if Geometry2D.is_point_in_polygon(center, doorway.polygon):
			points.insert(0, doorway.to_global(center))
		for corner in doorway.polygon:
			var inside := center.lerp(corner, 0.62)
			if Geometry2D.is_point_in_polygon(inside, doorway.polygon):
				points.append(doorway.to_global(inside))
		return points
	var collider := exit.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collider != null and collider.shape is RectangleShape2D:
		var quarter := (collider.shape as RectangleShape2D).size * 0.26
		for direction: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			points.append(collider.to_global(quarter * direction))
	return points


func _enter_on_arrival(exit: ExitZone) -> void:
	if not _can_walk() or not is_instance_valid(exit):
		return
	_field.call("_remember_interaction_spawn")
	if not exit.try_interact():
		EventBus.toast_requested.emit("请再靠近入口一步。")


func _npc_approach_points(player: Player, npc: NPCNode, terrain: RefCounted, space: PhysicsDirectSpaceState2D) -> PackedVector2Array:
	var foot := npc.global_position
	var toward_player := foot.direction_to(player.global_position)
	var points := PackedVector2Array()
	for angle: float in [0.0, PI / 4, -PI / 4, PI / 2, -PI / 2, PI * 0.75, -PI * 0.75, PI]:
		var end := foot + toward_player.rotated(angle) * APPROACH_DISTANCE
		if _clear_to_npc(player, npc, end, terrain, space):
			points.append(end)
	return points


func _clear_to_npc(player: Player, npc: NPCNode, point: Vector2, terrain: RefCounted, space: PhysicsDirectSpaceState2D) -> bool:
	var foot := npc.global_position
	if terrain != null and not terrain.connects(point, foot):
		return false
	var mask: int = terrain.collision_mask(point) | terrain.collision_mask(foot) if terrain != null else player.collision_mask
	var excluded: Array[RID] = [player.get_rid()]
	var body := npc.interaction_body_rid()
	if body.is_valid():
		excluded.append(body)
	var ray := PhysicsRayQueryParameters2D.create(point, foot, mask, excluded)
	return space.intersect_ray(ray).is_empty()


func _interact_on_arrival(npc: NPCNode) -> void:
	if _can_walk() and is_instance_valid(npc) and npc.can_pointer_interact():
		_field.call("_remember_interaction_spawn")
		npc.try_interact()


func _cancel_npc_approach(player: Player, npc: NPCNode) -> void:
	_target_npc = null
	CLICK_MOTION.cancel(player)
	_show_destination(Vector2(npc.global_position.x, npc.get_depth_sort_y()), false)
	EventBus.toast_requested.emit("这里过不去，试着从另一侧靠近。")


func _click_terrain(player: Player) -> RefCounted:
	if player is WALK_PLAYER:
		return null
	var native: Node = _field.get("native_town")
	var terrain: Node = native.get("terrain") if "terrain" in native and not native.get("in_hall") else null
	return NATIVE_TERRAIN.new(terrain) if is_instance_valid(terrain) and terrain.has_method("level_at") else null


func _is_walkable(player: Player, point: Vector2) -> bool:
	# City and shop motions validate a whole step from the current actor. A*
	# needs their standability test at each candidate instead.
	var scene: SceneScript = _field.get("_current_scene")
	var world: Node2D = _field.get("world_container")
	var local := world.to_local(point)
	if _field.has_method("is_click_walk_point_safe"):
		return _field.call("is_click_walk_point_safe", local)
	if not player is WALK_PLAYER:
		var native: Node = _field.get("native_town")
		return bool(native.get("in_hall")) or Rect2(Vector2.ZERO, _field.get("_world_size")).has_point(local)
	var finish: Variant = _field.get("_finish25i")
	if finish != null:
		return finish.safe_foot(local, true)
	if not Dictionary(_field.get("_functional_room_geometry")).is_empty():
		return _field.call("_interior_safe_position", local, true)
	if scene.has_meta("city_enclosure_manifest_sha"):
		return CITY.safe_body(scene.scene_id, local) and _field.call("_district_position_safe", local)
	return player.movement_constraint.is_null() or player.movement_constraint.call(point)


func _show_destination(point: Vector2, reachable: bool) -> void:
	if is_instance_valid(_destination_effect):
		_destination_effect.hide()
		_destination_effect.queue_free()
	var world: Node2D = _field.get("world_container")
	var effect := WALK_EFFECT.new()
	effect.name = "ClickDestinationEffect"
	effect.position = world.to_local(point)
	world.add_child(effect)
	_destination_effect = effect
	effect.play(reachable)

