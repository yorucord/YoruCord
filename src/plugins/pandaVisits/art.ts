/*
 * Endcord, a Discord client mod
 * Copyright (c) 2026 rootpoi and contributors
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

import { BRAND_PALETTE, VISIT_ROWS } from "@utils/yoruBrand";
export const COLUMNS = 23;
export const ROWS = 25;

const BOUNCE = [".".repeat(COLUMNS), ...VISIT_ROWS.slice(0, -1)];

export type Pose = "stand" | "tuck" | "cheer" | "wave" | "waveOut";

export function frame(pose: Pose, asleep: boolean) {
    return !asleep && (pose === "tuck" || pose === "waveOut") ? BOUNCE : VISIT_ROWS;
}

export const FUR = BRAND_PALETTE;
export const GOLDEN_FUR = { W: "#ffefbe", R: "#e5b964" };
