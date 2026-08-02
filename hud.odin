package main

import "core:fmt"
import rl "vendor:raylib"

// =============================================
// HUD (screen-space overlay)
// =============================================

draw_hud :: proc(gun: Gun) {
	rl.DrawRectangle(0, 0, SCREEN_WIDTH, 50, rl.Color{12, 16, 26, 230})
	rl.DrawRectangle(0, 48, SCREEN_WIDTH, 2, rl.Color{0, 200, 140, 180})

	rl.DrawText(
		fmt.ctprintf("GUN SANDBOX - ACTIVE: %s", gun.name),
		20,
		14,
		20,
		rl.GOLD,
	)
	rl.DrawText(
		fmt.ctprintf(
			"FPS: %d | SHOTS: %d | CASINGS: %d | BLOOD SPOTS: %d",
			rl.GetFPS(),
			total_shots,
			casing_count,
			blood_spot_count,
		),
		580,
		16,
		18,
		rl.RAYWHITE,
	)

	for i := 0; i < 4; i += 1 {
		btn_x := i32(20 + i * 220)
		btn_y := i32(65)
		btn_w := i32(210)
		btn_h := i32(40)

		is_sel := (i32(i) == current_gun_idx)
		bg_col := is_sel ? rl.Color{0, 140, 100, 220} : rl.Color{30, 40, 58, 200}
		border_col := is_sel ? rl.GREEN : rl.DARKGRAY

		rl.DrawRectangle(btn_x, btn_y, btn_w, btn_h, bg_col)
		rl.DrawRectangleLines(btn_x, btn_y, btn_w, btn_h, border_col)

		key_label := fmt.ctprintf("[%d] %s", i + 1, guns[i].name)
		rl.DrawText(key_label, btn_x + 10, btn_y + 12, 14, is_sel ? rl.WHITE : rl.LIGHTGRAY)
	}

	rl.DrawRectangle(0, SCREEN_HEIGHT - 35, SCREEN_WIDTH, 35, rl.Color{10, 14, 22, 240})
	rl.DrawText(
		"[WASD] Move  |  [E] Enter/Exit Car  |  [MOUSE AIM] Rotate  |  [CLICK] Fire  |  [HOLD G] Grenade  |  [1-4] Weapons  |  [R] Reset",
		15,
		SCREEN_HEIGHT - 24,
		14,
		rl.SKYBLUE,
	)
}
