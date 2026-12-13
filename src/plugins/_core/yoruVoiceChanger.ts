/* SPDX-License-Identifier: GPL-3.0-or-later */

import definePlugin from "@utils/types";
import { startVoiceChanger, stopVoiceChanger } from "../../voiceChanger/engine";
import { startVoiceCallAutomation, stopVoiceCallAutomation, VoiceChangerPanel } from "../../voiceChanger/panel";

export default definePlugin({
    name: "VoiceChanger",
    description: "Ajusta o pitch do microfone em tempo real. Abra a engrenagem do plugin para configurar.",
    authors: [],
    tags: ["Voice", "Utility"],
    enabledByDefault: true,
    settingsAboutComponent: VoiceChangerPanel,
    start() {
        startVoiceChanger();
        startVoiceCallAutomation();
    },
    stop() {
        stopVoiceCallAutomation();
        stopVoiceChanger();
    }
});
