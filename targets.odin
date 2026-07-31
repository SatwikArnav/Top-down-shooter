package main

import "core:fmt"
import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

// =============================================
// TARGET DUMMIES
// =============================================

update_targets :: proc(dt: f32) {
	for t_idx in 0 ..< 2 {
		t := &targets[t_idx]
		if t.hit_timer > 0 {
			t.hit_timer -= dt
		}
		if t.shake > 0 {
			t.shake = math.lerp(t.shake, f32(0), dt * 10.0)
		}
		if t.destroyed {
			t.respawn_t -= dt
			if t.respawn_t <= 0 {
				t.destroyed = false
				t.hp = t.max_hp
			}
		}
	}
}

draw_targets :: proc() {
	for t_idx in 0 ..< 2 {
		t := targets[t_idx]
		if t.destroyed {
			rl.DrawRectangleV({t.pos.x, t.pos.y + t.height}, {t.width, sc(10)}, rl.DARKGRAY)
			rl.DrawText(
				fmt.ctprintf("RESPAWNING (%.1fs)", t.respawn_t),
				i32(t.pos.x - sc(15)),
				i32(t.pos.y + t.height + sc(15)),
				font_sc(12),
				rl.GRAY,
			)
			continue
		}

		shake_x := rand.float32_range(-t.shake, t.shake)
		t_x := t.pos.x + shake_x

		target_col := rl.Color{220, 70, 70, 255}
		if t.hit_timer > 0 {
			target_col = rl.WHITE
		}

		rl.DrawRectangleV({t_x + t.width / 2 - sc(4), t.pos.y}, {sc(8), t.height}, rl.GRAY)
		rl.DrawRectangleV({t_x, t.pos.y}, {t.width, t.height * 0.75}, target_col)
		rl.DrawRectangleLinesEx({t_x, t.pos.y, t.width, t.height * 0.75}, sc(3), rl.WHITE)
		center := rl.Vector2{t_x + t.width / 2, t.pos.y + (t.height * 0.75) / 2}
		rl.DrawCircleV(center, sc(14), rl.WHITE)
		rl.DrawCircleV(center, sc(8), rl.RED)

		bar_w := t.width
		bar_h: f32 = sc(6)
		hp_ratio := t.hp / t.max_hp
		rl.DrawRectangleV({t_x, t.pos.y - sc(14)}, {bar_w, bar_h}, rl.DARKGRAY)
		rl.DrawRectangleV({t_x, t.pos.y - sc(14)}, {bar_w * hp_ratio, bar_h}, rl.GREEN)
	}
}

draw_target_shadows :: proc() {
	for t_idx in 0 ..< 2 {
		t := targets[t_idx]
		if !t.destroyed {
			rl.DrawEllipse(
				i32(t.pos.x + t.width / 2),
				i32(t.pos.y + t.height),
				t.width * 0.4,
				sc(5),
				rl.Color{0, 0, 0, 80},
			)
		}
	}
}
