extends RefCounted


static func empty_boat() -> Dictionary:
	return {"owned": [], "layout": {}, "finishes": {}, "upgrades": {}}


static func footprint(decoration: Dictionary, rotation: int) -> Vector2i:
	var size: Array = decoration["size"]
	var dimensions := Vector2i(int(size[0]), int(size[1]))
	return Vector2i(dimensions.y, dimensions.x) if rotation % 2 != 0 else dimensions


static func anchor(placement: Dictionary) -> Vector2i:
	return Vector2i(int(placement["x"]), int(placement["y"]))


static func bounds(decoration: Dictionary, placement: Dictionary) -> Rect2i:
	return Rect2i(anchor(placement), footprint(decoration, int(placement["rotation"])))


static func fits(deck: Vector2i, furniture: Dictionary, layout: Dictionary, id: String, cell: Vector2i, rotation: int) -> bool:
	var candidate := Rect2i(cell, footprint(furniture[id], rotation))
	if not Rect2i(Vector2i.ZERO, deck).encloses(candidate):
		return false
	for placed_id: String in layout:
		if placed_id != id and candidate.intersects(bounds(furniture[placed_id], layout[placed_id])):
			return false
	return true
