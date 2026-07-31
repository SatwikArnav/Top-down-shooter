package main

import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

// =============================================
// DIRECTION & FACING HELPERS
// =============================================

get_facing_from_velocity :: proc(vx, vy: f32) -> Facing {
	if math.abs(vx) > math.abs(vy) {
		return vx > 0 ? .Right : .Left
	}
	return vy > 0 ? .Down : .Up
}

get_car_dir_from_velocity :: proc(vx, vy: f32) -> Car_Dir {
	angle := math.atan2(vy, vx)
	sector := i32(math.round(angle / (math.PI / 4.0)))
	switch sector {
	case 0:
		return .E
	case 1:
		return .SE
	case 2:
		return .S
	case 3:
		return .SW
	case 4, -4:
		return .W
	case -3:
		return .NW
	case -2:
		return .N
	case -1:
		return .NE
	}
	return .E
}

car_dir_forward :: proc(dir: Car_Dir) -> rl.Vector2 {
	s := f32(0.70710678)
	switch dir {
	case .N:
		return {0, -1}
	case .NE:
		return {s, -s}
	case .E:
		return {1, 0}
	case .SE:
		return {s, s}
	case .S:
		return {0, 1}
	case .SW:
		return {-s, s}
	case .W:
		return {-1, 0}
	case .NW:
		return {-s, -s}
	}
	return {0, -1}
}

// =============================================
// MAP COLLISION HELPERS
// =============================================

// Check if a circle (entity) overlaps any map collider AABB.
is_in_map_collider :: proc(m: ^TiledMap, pos: rl.Vector2, radius: f32) -> bool {
	for c in m.colliders {
		closest_x := math.clamp(pos.x, c.x, c.x + c.width)
		closest_y := math.clamp(pos.y, c.y, c.y + c.height)
		dx := pos.x - closest_x
		dy := pos.y - closest_y
		if (dx * dx + dy * dy) < (radius * radius) {
			return true
		}
	}
	return false
}

// Randomly find a position within bounds that doesn't collide.
get_valid_spawn_pos :: proc(
	m: ^TiledMap,
	radius: f32,
	min_x, max_x, min_y, max_y: f32,
) -> rl.Vector2 {
	for _ in 0 ..< 500 {
		p := rl.Vector2{rand.float32_range(min_x, max_x), rand.float32_range(min_y, max_y)}
		if !is_in_map_collider(m, p, radius) {
			return p
		}
	}
	return rl.Vector2{640, 360}
}
