extends RefCounted
## The assembled room catalogue pins the pre-mobile player and pre-calibration
## NPC. Only these two exact revisions may reconstruct those original bytes.
## Reverse hunks: first line (1-based), count, original lines, high to low.
const REVISIONS := {
	"res://scripts/field/player.gd": {
		"previous": "9f283beaa3f8c3c3b5eb36547627e5414d91722078dfc00d08bf2f07f2910419",
		"updated": "9720c0a2517fa71a2f07b9ff237852645240b2a1a08e430e18574658c68eded7",
		"inverse": [
			[83, 4, []],
			[71, 1, ["\tvelocity = _constrain_velocity(input_dir * SPEED, delta)"]],
			[15, 1, []],
		],
	},
	"res://scripts/field/npc_node.gd": {
		"previous": "67c0f3deafef65445918b5815f4acdcb4cc577206248f20cd67a998930d00bea",
		"updated": "f81b0fc7761150abe032db3edfa8c45cd7a9f392c5861ae7685f63c18e979435",
		"inverse": [
			[679, 1, ["\t\tvar body_scale := sprite_scale if _calibrate_adult_body else sprite.scale.y"]],
			[659, 1, ["\tif _calibrate_adult_body and sprite.texture != null:"]],
			[641, 8, []],
			[634, 3, []],
			[626, 1, ["\t_name_label.text = npc_name"]],
			[554, 4, []],
			[537, 2, []],
			[518, 2, []],
			[502, 13, []],
			[496, 1, ["\tif active:"]],
			[457, 1, ["\tif _calibrate_adult_body:"]],
			[451, 2, ["\t\t_visible_bounds_cache[key] = image.get_region(Rect2i(0, 0, cell_width, image.get_height())).get_used_rect()"]],
			[440, 4, []],
			[438, 1, ["\t\tvar origin_size: float = max(sprite.texture.get_width(), sprite.texture.get_height())"]],
			[431, 5, ["\t\t\t\tsprite.scale *= CALIBRATED_ADULT_HEIGHT / float(visible.size.y)"]],
			[418, 11, ["\t\tsprite.scale = Vector2.ONE * sprite_scale","\t\tif _calibrate_adult_body and sprite.texture != null:"]],
			[398, 1, ["\tif _calibrate_adult_body:"]],
			[365, 5, []],
			[273, 2, []],
			[239, 5, []],
			[162, 40, []],
			[143, 3, []],
			[85, 15, []],
			[74, 1, []],
			[60, 4, []],
			[56, 1, []],
		],
	},
}

static func matches(path: String, expected: String) -> bool:
	var row: Dictionary = REVISIONS.get(path, {})
	if row.get("previous") != expected: return false
	var source := FileAccess.get_file_as_string(path)
	if source.sha256_text() != row.updated: return false
	var lines := source.split("\n")
	for hunk: Array in row.inverse:
		var offset := int(hunk[0]) - 1
		for i in int(hunk[1]):
			lines.remove_at(offset)
		for i in hunk[2].size():
			lines.insert(offset + i, hunk[2][i])
	return "\n".join(lines).sha256_text() == expected
