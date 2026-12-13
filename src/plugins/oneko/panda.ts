/*
 * Endcord, a Discord client mod
 * Copyright (c) 2026 Vendicated and contributors
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

import { BRAND_PALETTE, PET_ROWS } from "@utils/yoruBrand";
import type { Pet } from "./pet";

const BOUNCE = ["................", ...PET_ROWS.slice(0, -1)];

const FRAMES: Pet["frames"] = {
    run1: PET_ROWS,
    run2: BOUNCE,
    sit: PET_ROWS,
    sleep1: PET_ROWS,
    sleep2: PET_ROWS
};

export const panda: Pet = {
    id: "ec-oneko-panda",
    palette: BRAND_PALETTE,
    frames: FRAMES,
    follows: ["ec-oneko-puppy", "oneko"],
    speed: 9,
    sleepAfter: 50
};
