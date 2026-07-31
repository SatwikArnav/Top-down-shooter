package main

import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:strings"
import rl "vendor:raylib"

TiledMap :: struct {
	width:      i32,
	height:     i32,
	tilewidth:  i32,
	tileheight: i32,
	layers:     [dynamic]Layer,
	tilesets:   [dynamic]Tileset,
	colliders:  [dynamic]rl.Rectangle,
}

TiledObject :: struct {
	x:      f32,
	y:      f32,
	width:  f32,
	height: f32,
}

Layer :: struct {
	name:    string,
	type:    string,
	data:    [dynamic]i32,
	width:   i32,
	height:  i32,
	visible: bool,
	objects: [dynamic]TiledObject,
}

Tileset :: struct {
	firstgid:  i32,
	texture:   rl.Texture2D,
	columns:   i32,
	tilecount: i32,
}

// Tiled packs horizontal/vertical/diagonal flip flags into the high bits of a
// tile GID. The real tile id is the low 29 bits. Kept as u32 because the flags
// exceed i31; GIDs are stored bit-preserved (see load_map).
TILE_FLIP_HORIZONTAL :: u32(0x80000000)
TILE_FLIP_VERTICAL :: u32(0x40000000)
TILE_FLIP_DIAGONAL :: u32(0x20000000)
TILE_ID_MASK :: u32(0x1FFFFFFF)

// A layer is treated as an "objects" layer (and contributes to colliders)
// if more than this fraction of its cells are empty. The floor/wall layer is
// 100% filled; the furniture layer is sparse. Tune if your map differs.
OBJECT_LAYER_EMPTY_THRESHOLD :: 0.5

// Secondary walkable-floor detection for dense layers: a same-GID solid blob
// whose bbox is at least this thick on both axes (and this many tiles total)
// is treated as room floor, not wall. Walls are typically 1 tile thick.
SECONDARY_FLOOR_MIN_DIM :: 2
SECONDARY_FLOOR_MIN_AREA :: 4

unload_map :: proc(m: ^TiledMap) {
	for l in m.layers {
		delete(l.data)
		delete(l.objects)
		delete(l.name)
		delete(l.type)
	}
	delete(m.layers)

	for ts in m.tilesets {
		rl.UnloadTexture(ts.texture)
	}
	delete(m.tilesets)

	delete(m.colliders)
}

// Builds world-space colliders from the objectgroup layer named `layer_name`.
// Object positions/sizes are in Tiled pixel units, so they are scaled by `scale`.
// `offset_x/y` must match the offset passed to `draw_map`.
generate_objectgroup_colliders :: proc(
	m: ^TiledMap,
	layer_name: string,
	offset_x, offset_y: f32,
	scale: f32 = 1.0,
) {
	clear(&m.colliders)

	for layer in m.layers {
		if layer.type != "objectgroup" do continue
		if !layer.visible do continue
		if layer.name != layer_name do continue

		for obj in layer.objects {
			if obj.width <= 0 || obj.height <= 0 do continue

			rect := rl.Rectangle {
				x      = offset_x + obj.x * scale,
				y      = offset_y + obj.y * scale,
				width  = obj.width * scale,
				height = obj.height * scale,
			}
			append(&m.colliders, rect)
		}
	}
}

// Builds world-space colliders from the map:
//  - Sparse (furniture/object) layers → one AABB per connected object group
//  - Dense (floor/wall) layers → wall tiles only, merged into horizontal runs
//    so room interiors stay walkable and walls form long segments
// `offset_x/y` must match the offset passed to `draw_map`.
generate_object_colliders :: proc(m: ^TiledMap, offset_x, offset_y: f32, scale: f32 = 1.0) {
	total_cells := int(m.width * m.height)
	if total_cells <= 0 do return

	// Clear any previous generation so this is safe to call more than once.
	clear(&m.colliders)

	solid_objects := make([dynamic]bool, total_cells)
	defer delete(solid_objects)
	solid_walls := make([dynamic]bool, total_cells)
	defer delete(solid_walls)

	for layer in m.layers {
		if layer.type != "tilelayer" do continue
		if !layer.visible do continue
		cell_count := layer.width * layer.height
		if cell_count == 0 do continue

		empty_count := 0
		for v in layer.data {
			if v == 0 {empty_count += 1}
		}
		empty_ratio := f32(empty_count) / f32(cell_count)

		if empty_ratio > OBJECT_LAYER_EMPTY_THRESHOLD {
			// Sparse object layer: every non-empty tile is solid furniture.
			for y in 0 ..< layer.height {
				for x in 0 ..< layer.width {
					idx := y * layer.width + x
					if idx >= i32(len(layer.data)) do continue
					if layer.data[idx] != 0 && x < m.width && y < m.height {
						solid_objects[y * m.width + x] = true
					}
				}
			}
		} else {
			// Dense floor/wall layer: mark non-floor tiles as walls.
			_mark_wall_tiles_from_dense_layer(m, layer, solid_walls)
		}
	}

	// Furniture/objects: flood-fill connected groups → one AABB each.
	_append_flood_fill_colliders(m, solid_objects[:], offset_x, offset_y, scale)

	// Walls: horizontal run-length segments so C-shaped walls don't swallow rooms.
	_append_run_length_colliders(m, solid_walls[:], offset_x, offset_y, scale)
}

// Marks non-walkable tiles from a fully-filled floor/wall layer into `solid`.
// Walkable = majority GID (open floor) + large same-GID blobs (room floors).
_mark_wall_tiles_from_dense_layer :: proc(m: ^TiledMap, layer: Layer, solid: [dynamic]bool) {
	// Count GID frequencies (skip 0).
	Freq :: struct {
		gid:   i32,
		count: i32,
	}
	freqs: [dynamic]Freq
	defer delete(freqs)

	bump :: proc(freqs: ^[dynamic]Freq, gid: i32) {
		for &f in freqs {
			if f.gid == gid {
				f.count += 1
				return
			}
		}
		append(freqs, Freq{gid, 1})
	}

	for y in 0 ..< layer.height {
		for x in 0 ..< layer.width {
			idx := y * layer.width + x
			if idx >= i32(len(layer.data)) do continue
			gid := layer.data[idx]
			if gid != 0 {
				bump(&freqs, gid)
			}
		}
	}

	if len(freqs) == 0 do return

	// Majority non-zero GID is the main open floor.
	majority_gid: i32 = 0
	majority_count: i32 = 0
	for f in freqs {
		if f.count > majority_count {
			majority_count = f.count
			majority_gid = f.gid
		}
	}

	// Initially mark everything that isn't majority floor as solid.
	for y in 0 ..< layer.height {
		for x in 0 ..< layer.width {
			if x >= m.width || y >= m.height do continue
			idx := y * layer.width + x
			if idx >= i32(len(layer.data)) do continue
			gid := layer.data[idx]
			if gid != 0 && gid != majority_gid {
				solid[y * m.width + x] = true
			}
		}
	}

	// Unmark secondary floors: large, filled same-GID blobs (room interiors).
	// Thin wall runs (1 tile thick) stay solid.
	total_cells := int(m.width * m.height)
	visited := make([dynamic]bool, total_cells)
	defer delete(visited)

	stack: [dynamic][2]i32
	defer delete(stack)
	component: [dynamic][2]i32
	defer delete(component)

	for ty in 0 ..< m.height {
		for tx in 0 ..< m.width {
			start := ty * m.width + tx
			if !solid[start] || visited[start] do continue

			// What GID is this blob? Look up from the layer.
			layer_idx := ty * layer.width + tx
			if layer_idx >= i32(len(layer.data)) do continue
			blob_gid := layer.data[layer_idx]

			clear(&stack)
			clear(&component)
			append(&stack, [2]i32{tx, ty})
			visited[start] = true

			min_tx, min_ty := tx, ty
			max_tx, max_ty := tx, ty

			for len(stack) > 0 {
				n := pop(&stack)
				cx, cy := n[0], n[1]
				append(&component, n)

				if cx < min_tx {min_tx = cx}
				if cy < min_ty {min_ty = cy}
				if cx > max_tx {max_tx = cx}
				if cy > max_ty {max_ty = cy}

				neighbors := [4][2]i32{{cx - 1, cy}, {cx + 1, cy}, {cx, cy - 1}, {cx, cy + 1}}
				for nb in neighbors {
					nx, ny := nb[0], nb[1]
					if nx < 0 || nx >= m.width || ny < 0 || ny >= m.height do continue
					nidx := ny * m.width + nx
					if !solid[nidx] || visited[nidx] do continue
					// Only same-GID tiles count as part of this floor blob.
					lidx := ny * layer.width + nx
					if lidx >= i32(len(layer.data)) do continue
					if layer.data[lidx] != blob_gid do continue
					visited[nidx] = true
					append(&stack, [2]i32{nx, ny})
				}
			}

			bbox_w := max_tx - min_tx + 1
			bbox_h := max_ty - min_ty + 1
			area := i32(len(component))
			min_dim := bbox_w if bbox_w < bbox_h else bbox_h

			// Thick filled region → room floor, not wall.
			if min_dim >= SECONDARY_FLOOR_MIN_DIM && area >= SECONDARY_FLOOR_MIN_AREA {
				for c in component {
					solid[c[1] * m.width + c[0]] = false
				}
			}
		}
	}
}

// One AABB per 4-connected solid group (used for furniture/objects).
_append_flood_fill_colliders :: proc(
	m: ^TiledMap,
	solid: []bool,
	offset_x, offset_y: f32,
	scale: f32,
) {
	total_cells := len(solid)
	visited := make([dynamic]bool, total_cells)
	defer delete(visited)

	stack: [dynamic][2]i32
	defer delete(stack)

	for ty in 0 ..< m.height {
		for tx in 0 ..< m.width {
			start_idx := int(ty * m.width + tx)
			if !solid[start_idx] || visited[start_idx] do continue

			min_tx, min_ty := tx, ty
			max_tx, max_ty := tx, ty

			clear(&stack)
			append(&stack, [2]i32{tx, ty})
			visited[start_idx] = true

			for len(stack) > 0 {
				n := pop(&stack)
				cx, cy := n[0], n[1]

				if cx < min_tx {min_tx = cx}
				if cy < min_ty {min_ty = cy}
				if cx > max_tx {max_tx = cx}
				if cy > max_ty {max_ty = cy}

				neighbors := [4][2]i32{{cx - 1, cy}, {cx + 1, cy}, {cx, cy - 1}, {cx, cy + 1}}
				for nb in neighbors {
					nx, ny := nb[0], nb[1]
					if nx < 0 || nx >= m.width || ny < 0 || ny >= m.height do continue
					nidx := int(ny * m.width + nx)
					if solid[nidx] && !visited[nidx] {
						visited[nidx] = true
						append(&stack, [2]i32{nx, ny})
					}
				}
			}

			rect := rl.Rectangle {
				x      = offset_x + f32(min_tx) * f32(m.tilewidth) * scale,
				y      = offset_y + f32(min_ty) * f32(m.tileheight) * scale,
				width  = f32(max_tx - min_tx + 1) * f32(m.tilewidth) * scale,
				height = f32(max_ty - min_ty + 1) * f32(m.tileheight) * scale,
			}
			append(&m.colliders, rect)
		}
	}
}

// Horizontal run-length segments for wall tiles (avoids swallowing room interiors).
_append_run_length_colliders :: proc(
	m: ^TiledMap,
	solid: []bool,
	offset_x, offset_y: f32,
	scale: f32,
) {
	for ty in 0 ..< m.height {
		tx: i32 = 0
		for tx < m.width {
			idx := int(ty * m.width + tx)
			if !solid[idx] {
				tx += 1
				continue
			}
			// Start of a solid run.
			run_start := tx
			for tx < m.width && solid[int(ty * m.width + tx)] {
				tx += 1
			}
			// [run_start, tx) is solid.
			rect := rl.Rectangle {
				x      = offset_x + f32(run_start) * f32(m.tilewidth) * scale,
				y      = offset_y + f32(ty) * f32(m.tileheight) * scale,
				width  = f32(tx - run_start) * f32(m.tilewidth) * scale,
				height = f32(m.tileheight) * scale,
			}
			append(&m.colliders, rect)
		}
	}
}

rects_overlap :: proc(a, b: rl.Rectangle) -> bool {
	return(
		a.x < b.x + b.width &&
		a.x + a.width > b.x &&
		a.y < b.y + b.height &&
		a.y + a.height > b.y \
	)
}

load_map :: proc(filepath: string) -> TiledMap {
	m: TiledMap

	data, err_read := os.read_entire_file(filepath, context.allocator)
	if err_read != nil {
		fmt.println("Failed to read map file:", filepath)
		return m
	}
	defer delete(data)

	val, err := json.parse(data)
	if err != .None {
		fmt.println("Failed to parse JSON map data")
		return m
	}
	defer json.destroy_value(val)

	root := val.(json.Object)

	m.width = i32(root["width"].(json.Float))
	m.height = i32(root["height"].(json.Float))
	m.tilewidth = i32(root["tilewidth"].(json.Float))
	m.tileheight = i32(root["tileheight"].(json.Float))

	// Load layers
	layers_arr := root["layers"].(json.Array)
	for l_val in layers_arr {
		l_obj := l_val.(json.Object)
		layer: Layer
		layer.name = strings.clone(l_obj["name"].(json.String))
		layer.type = strings.clone(l_obj["type"].(json.String))
		if "visible" in l_obj {
			layer.visible = l_obj["visible"].(json.Boolean)
		} else {
			layer.visible = true
		}

		if layer.type == "tilelayer" {
			layer.width = i32(l_obj["width"].(json.Float))
			layer.height = i32(l_obj["height"].(json.Float))
			data_arr := l_obj["data"].(json.Array)
			for d_val in data_arr {
				// Preserve Tiled's flip-flag bits: flipped GIDs exceed i31, so go
				// through u32 (bit-exact) before reinterpreting as i32 for storage.
				append(&layer.data, transmute(i32)(u32(d_val.(json.Float))))
			}
		} else if layer.type == "objectgroup" {
			if "objects" in l_obj {
				objects_arr := l_obj["objects"].(json.Array)
				for obj_val in objects_arr {
					obj_obj := obj_val.(json.Object)
					obj: TiledObject
					obj.x = f32(obj_obj["x"].(json.Float))
					obj.y = f32(obj_obj["y"].(json.Float))
					obj.width = f32(obj_obj["width"].(json.Float))
					obj.height = f32(obj_obj["height"].(json.Float))
					append(&layer.objects, obj)
				}
			}
		}
		append(&m.layers, layer)
	}

	// Load tilesets
	tilesets_arr := root["tilesets"].(json.Array)
	for ts_val in tilesets_arr {
		ts_obj := ts_val.(json.Object)
		ts: Tileset
		ts.firstgid = i32(ts_obj["firstgid"].(json.Float))
		source := ts_obj["source"].(json.String)

		// Map TSX path to actual PNG in our directory
		png_path := ""
		if strings.contains(source, "TopDownHouse_DoorsAndWindows") {
			png_path = "Office tiles/assets/house/TopDownHouse_DoorsAndWindows.png"
		} else if strings.contains(source, "TopDownHouse_FurnitureState1") {
			png_path = "Office tiles/assets/house/TopDownHouse_FurnitureState1.png"
		} else if strings.contains(source, "TopDownHouse_FurnitureState2") {
			png_path = "Office tiles/assets/house/TopDownHouse_FurnitureState2.png"
		} else if strings.contains(source, "TopDownHouse_FloorsAndWalls_OpenDoors") {
			png_path = "Office tiles/assets/house/TopDownHouse_FloorsAndWalls_OpenDoors.png"
		} else if strings.contains(source, "aa.tsx") {
			png_path = "Office tiles/assets/house/TopDownHouse_FloorsAndWalls.png" // Fallback based on tiles used
		} else if strings.contains(source, "TopDownHouse_FloorsAndWalls") {
			png_path = "Office tiles/assets/house/TopDownHouse_FloorsAndWalls.png"
		} else if strings.contains(source, "tileset.tsx") {
			png_path = "assets/Kitchen and more tileset [16x16]/tileset.png"
		} else if strings.contains(source, "CP_V1.0.4") {
			png_path = "assets/CP_V1.1.0_nyknck/CP_V1.0.4_nyknck/CP_V1.0.4.png"
		} else {
			fmt.println("Unknown tileset source:", source)
			continue
		}

		ts.texture = rl.LoadTexture(strings.clone_to_cstring(png_path))
		ts.columns = ts.texture.width / m.tilewidth
		ts.tilecount = ts.columns * (ts.texture.height / m.tileheight)
		append(&m.tilesets, ts)
	}

	return m
}

draw_map :: proc(m: ^TiledMap, pos_x: f32, pos_y: f32, scale: f32 = 1.0) {
	for layer in m.layers {
		if !layer.visible do continue
		if layer.type != "tilelayer" do continue

		for y in 0 ..< layer.height {
			for x in 0 ..< layer.width {
				idx := y * layer.width + x
				if idx >= i32(len(layer.data)) do continue

				gid := layer.data[idx]
				if gid == 0 do continue

				// Tiled packs flip flags into the high bits of the GID. Strip them
				// to get the real tile id and apply the flips via negative source
				// dimensions when drawing.
				ugid := transmute(u32)(gid)
				flip_h := (ugid & TILE_FLIP_HORIZONTAL) != 0
				flip_v := (ugid & TILE_FLIP_VERTICAL) != 0
				real_gid := i32(ugid & TILE_ID_MASK)

				// Find correct tileset
				target_ts: ^Tileset = nil
				for i := len(m.tilesets) - 1; i >= 0; i -= 1 {
					if real_gid >= m.tilesets[i].firstgid {
						target_ts = &m.tilesets[i]
						break
					}
				}

				if target_ts != nil {
					local_id := real_gid - target_ts.firstgid

					// Ignore tiles that are technically out of bounds of the image
					if local_id < 0 || local_id >= target_ts.tilecount do continue

					src_x := (local_id % target_ts.columns) * m.tilewidth
					src_y := (local_id / target_ts.columns) * m.tileheight

					tw := f32(m.tilewidth)
					th := f32(m.tileheight)
					src_rec := rl.Rectangle {
						x      = f32(src_x) + (tw if flip_h else 0.0),
						y      = f32(src_y) + (th if flip_v else 0.0),
						width  = tw * (-1.0 if flip_h else 1.0),
						height = th * (-1.0 if flip_v else 1.0),
					}

					dst_rec := rl.Rectangle {
						x      = pos_x + f32(x * m.tilewidth) * scale,
						y      = pos_y + f32(y * m.tileheight) * scale,
						width  = tw * scale,
						height = th * scale,
					}

					rl.DrawTexturePro(
						target_ts.texture,
						src_rec,
						dst_rec,
						rl.Vector2{0, 0},
						0.0,
						rl.WHITE,
					)
				}
			}
		}
	}
}

