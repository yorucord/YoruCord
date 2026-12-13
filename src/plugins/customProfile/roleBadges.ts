/* SPDX-License-Identifier: GPL-3.0-or-later */

import { BRAND_PALETTE, LOGO_ROWS } from "@utils/yoruBrand";

import bestFriendBadge from "file://../../../assets/yoru-best-friend-badge.png?base64";

const definitions = [
    { id: "yorucord_owner", role: "1581461935269085386", label: "Owner", color: "#f5bd46", crown: true },
    { id: "yorucord_administrator", role: "1581501908806537227", label: "Administrator", color: "#a01b28" },
    { id: "yorucord_moderator", role: "1581501953215828038", label: "Moderator", color: "#9854e9" },
    { id: "yorucord_colaborator", role: "1581474600930250803", label: "Colaborator", color: "#2bc46a" },
    { id: "yorucord_supporter", role: "1581501576999342110", label: "Supporter", color: "#efd161" },
    { id: "yorucord_yoru_best_friend", role: "1581502286415532153", label: "Yoru's Best Friend", color: "#f27ead", portrait: true }
];

function roleBadgeIcon(color: string, crown?: boolean) {
    const pixel = (x: number, y: number) => `M${x} ${y}h1v1h-1z`;
    const moon: string[] = [];
    const quotes: string[] = [];
    const outline = new Set<string>();
    LOGO_ROWS.forEach((row, y) => [...row].forEach((cell, x) => {
        if (cell === "W") {
            moon.push(pixel(x + 1, y + 1));
            for (const [dx, dy] of [[0, -1], [-1, 0], [1, 0], [0, 1]])
                outline.add(pixel(x + 1 + dx, y + 1 + dy));
        }
        if (cell === "R") quotes.push(pixel(x + 1, y + 1));
    }));
    const mark = crown
        ? `<path fill="${color}" stroke="#000" stroke-width="1" stroke-linejoin="round" d="M12.5 4.5l2.5 2 2.5-3 2.5 3 2-2-1.5 7h-6.5z"/><path fill="#ffe5a0" d="M15 9h5v1h-5z"/>`
        : `<path fill="${color}" d="${quotes.join("")}"/>`;
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 23 22"><g shape-rendering="crispEdges"><path fill="#000" d="${[...outline].join("")}"/><path fill="${BRAND_PALETTE.W}" d="${moon.join("")}"/></g>${mark}</svg>`;
    return `data:image/svg+xml,${encodeURIComponent(svg)}`;
}

export const YORU_ROLE_BADGES = definitions.map((badge, index) => ({ ...badge, bit: 1 << index, icon: badge.portrait ? `data:image/png;base64,${bestFriendBadge}` : roleBadgeIcon(badge.color, badge.crown) }));
export const YORU_ROLE_BADGE_IDS = new Set(YORU_ROLE_BADGES.map(badge => badge.id));

export const yoruRoleBadgeMask = (roles?: readonly string[]) =>
    YORU_ROLE_BADGES.reduce((mask, badge) => roles?.includes(badge.role) ? mask | badge.bit : mask, 0);
