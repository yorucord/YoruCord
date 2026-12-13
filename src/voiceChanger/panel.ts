/* SPDX-License-Identifier: GPL-3.0-or-later */

import type { ChangeEvent } from "react";

import { FluxDispatcher, MediaEngineStore, React, SelectedChannelStore, VoiceActions } from "@webpack/common";

import { isVoiceOutput, openVoiceMonitor, readVoicePreferences, updateVoicePreferences } from "./engine";

type VoiceMode = "idle" | "routing" | "call" | "muting" | "testing" | "error";
type Preferences = ReturnType<typeof readVoicePreferences>;
type Session = { channel: string | null; controller: AbortController; restore?: () => void; };

const voiceListeners = new Set<() => void>();
const channelId = () => SelectedChannelStore?.getVoiceChannelId?.() || null;
const wait = (ms: number) => new Promise<void>(resolve => setTimeout(resolve, ms));
let voiceMode: VoiceMode = "idle";
let voiceMessage = "";
let callSession: Session | undefined;
let testSession: Session | undefined;
let autoTimer: ReturnType<typeof setTimeout> | undefined;
let automationRunning = false;

function setVoiceStatus(mode: VoiceMode, message = "") {
    voiceMode = mode;
    voiceMessage = message;
    for (const listener of voiceListeners) listener();
}

function stopCall() {
    const session = callSession;
    callSession = undefined;
    session?.controller.abort();
    session?.restore?.();
}

function stopTest() {
    const session = testSession;
    testSession = undefined;
    session?.controller.abort();
    session?.restore?.();
}

async function findCallInput(session: Session, expected?: string) {
    for (let i = 0; i < 24 && !session.controller.signal.aborted; i++) {
        const devices = Object.values(MediaEngineStore?.getInputDevices?.() ?? {});
        const wanted = devices.find(device => !device.disabled && (expected ? device.id === expected : /yorucord.*microfone|cable output/i.test(device.name)));
        if (wanted && (!expected || MediaEngineStore.getInputDeviceId() === expected)) return wanted;
        await wait(125);
    }
}

async function routeCall() {
    const channel = channelId();
    const config = readVoicePreferences();
    if (!channel || !config.enabled || testSession || callSession?.channel === channel) return;
    stopCall();
    const session: Session = { channel, controller: new AbortController() };
    callSession = session;
    const alive = () => callSession === session && !session.controller.signal.aborted && channelId() === channel;
    setVoiceStatus("routing", "Conectando a voz processada à call…");

    try {
        const target = await findCallInput(session);
        if (!alive()) return;
        if (!target) throw new Error("Entrada virtual indisponível. No Linux, abra pelo launcher; no Windows, habilite um cabo virtual.");

        await openVoiceMonitor(config.inputId, config.outputId, true, session.controller.signal, () => {
            if (!alive()) return;
            stopCall();
            setVoiceStatus("error", "O microfone da call foi desconectado.");
        });
        if (!alive()) return;

        const before = MediaEngineStore.getInputDeviceId();
        if (before !== target.id) {
            if (!before) throw new Error("O Discord não informou qual entrada de voz estava selecionada.");
            session.restore = () => {
                if (MediaEngineStore.getInputDeviceId() === target.id)
                    FluxDispatcher.dispatch({ type: "AUDIO_SET_INPUT_DEVICE", id: before });
            };
            FluxDispatcher.dispatch({ type: "AUDIO_SET_INPUT_DEVICE", id: target.id });
        }

        const confirmed = await findCallInput(session, target.id);
        if (!alive()) return;
        if (!confirmed) throw new Error("O Discord não confirmou a entrada virtual.");
        setVoiceStatus("call", `Em call · ${target.name}`);
    } catch (error) {
        if (callSession !== session) return;
        stopCall();
        setVoiceStatus("error", error instanceof Error ? error.message : "A entrada virtual não pôde ser ativada.");
    }
}

function queueAutoCall() {
    clearTimeout(autoTimer);
    if (!automationRunning) return;
    autoTimer = setTimeout(() => {
        const channel = channelId();
        if (testSession && testSession.channel !== channel) {
            stopTest();
            setVoiceStatus("idle");
        }
        if (testSession) return;
        if (!channel) {
            stopCall();
            setVoiceStatus("idle");
            return;
        }
        if (callSession && callSession.channel !== channel) stopCall();
        const config = readVoicePreferences();
        if (config.enabled && config.autoCall) void routeCall();
    }, 250);
}

function keepTestMuted() {
    if (testSession?.channel && testSession.channel === channelId() && !MediaEngineStore.isSelfMute())
        queueMicrotask(() => {
            if (testSession?.channel && testSession.channel === channelId() && !MediaEngineStore.isSelfMute())
                VoiceActions.toggleSelfMute();
        });
}

async function startTest() {
    if (testSession) return;
    const channel = channelId();
    const session: Session = { channel, controller: new AbortController() };
    testSession = session;
    setVoiceStatus("muting", channel ? "Silenciando seu microfone na call…" : "Abrindo o retorno local…");

    try {
        if (channel) {
            if (!MediaEngineStore.isSelfMute()) {
                VoiceActions.toggleSelfMute();
                session.restore = () => {
                    if (channelId() === channel && MediaEngineStore.isSelfMute() && !MediaEngineStore.isSelfDeaf())
                        VoiceActions.toggleSelfMute();
                };
            }
            for (let i = 0; i < 12 && !MediaEngineStore.isSelfMute() && !session.controller.signal.aborted; i++) await wait(100);
            if (!MediaEngineStore.isSelfMute()) throw new Error("O Discord não confirmou o mudo. O teste não foi iniciado.");
        }
        if (testSession !== session || session.controller.signal.aborted) return;
        stopCall();
        const config = readVoicePreferences();
        await openVoiceMonitor(config.inputId, "", false, session.controller.signal, () => {
            if (testSession !== session) return;
            endTest("O microfone foi desconectado.");
        });
        if (testSession !== session || session.controller.signal.aborted) return;
        setVoiceStatus("testing", channel ? "Call silenciada · só você ouve o teste." : "Retorno local · use fones de ouvido.");
    } catch (error) {
        if (testSession !== session) return;
        endTest(error instanceof Error ? error.message : "O teste não pôde ser iniciado.", true);
    }
}

function endTest(message = "", failed = false) {
    stopTest();
    setVoiceStatus(failed ? "error" : "idle", message);
    if (!failed) queueAutoCall();
}

export function startVoiceCallAutomation() {
    if (automationRunning) return;
    automationRunning = true;
    SelectedChannelStore?.addChangeListener?.(queueAutoCall);
    FluxDispatcher.subscribe("RTC_CONNECTION_STATE", queueAutoCall);
    FluxDispatcher.subscribe("AUDIO_TOGGLE_SELF_MUTE", keepTestMuted);
    navigator.mediaDevices?.addEventListener("devicechange", queueAutoCall);
    queueAutoCall();
}

export function stopVoiceCallAutomation() {
    if (!automationRunning) return;
    automationRunning = false;
    clearTimeout(autoTimer);
    SelectedChannelStore?.removeChangeListener?.(queueAutoCall);
    FluxDispatcher.unsubscribe("RTC_CONNECTION_STATE", queueAutoCall);
    FluxDispatcher.unsubscribe("AUDIO_TOGGLE_SELF_MUTE", keepTestMuted);
    navigator.mediaDevices?.removeEventListener("devicechange", queueAutoCall);
    stopCall();
    stopTest();
    setVoiceStatus("idle");
}

export function VoiceChangerPanel() {
    const { createElement: h, useEffect, useState } = React;
    const [config, setConfig] = useState(readVoicePreferences);
    const [devices, setDevices] = useState<MediaDeviceInfo[]>([]);
    const [status, setStatus] = useState(() => ({ mode: voiceMode, message: voiceMessage, channel: channelId() }));
    const [preset, setPreset] = useState<number | null>(null);
    const inputs = devices.filter(device => device.kind === "audioinput" && device.deviceId && device.deviceId !== "default" && !/yorucord|cable output/i.test(device.label));
    const outputs = devices.filter(isVoiceOutput);
    const testing = status.mode === "testing" || status.mode === "muting";
    const routed = status.mode === "call" || status.mode === "routing";
    const formatPitch = (pitch: number) => (pitch > 0 ? `+${pitch}` : String(pitch));

    useEffect(() => {
        const media = navigator.mediaDevices;
        let mounted = true;
        const refreshDevices = () => void media?.enumerateDevices().then(list => {
            if (mounted) setDevices(list);
        }).catch(() => {});
        const refreshStatus = () => {
            setStatus({ mode: voiceMode, message: voiceMessage, channel: channelId() });
            if (voiceMode === "testing" || voiceMode === "call") refreshDevices();
        };
        refreshDevices();
        voiceListeners.add(refreshStatus);
        media?.addEventListener("devicechange", refreshDevices);
        SelectedChannelStore?.addChangeListener?.(refreshStatus);
        return () => {
            mounted = false;
            voiceListeners.delete(refreshStatus);
            media?.removeEventListener("devicechange", refreshDevices);
            SelectedChannelStore?.removeChangeListener?.(refreshStatus);
            if (testSession) endTest();
        };
    }, []);

    function save(change: Partial<Preferences>) {
        const next = { ...config, ...change };
        updateVoicePreferences(next);
        setConfig(next);
        if (!next.enabled) {
            stopTest();
            stopCall();
            setVoiceStatus("idle", "VoiceChanger desativado.");
            return;
        }
        if (change.inputId !== undefined || change.outputId !== undefined) {
            stopCall();
            setVoiceStatus("idle");
        }
        queueAutoCall();
    }

    const badge = testing ? "Teste privado" : status.mode === "call" ? "Em chamada" :
        status.mode === "routing" ? "Conectando" : status.mode === "error" ? "Verificar áudio" : "Pronto";

    return h("section", { className: "yoru-voice yoru-voice-v2", "aria-labelledby": "yoru-voice-title" },
        h("header", { className: "yoru-voice-hero" },
            h("div", { className: "yoru-voice-art", "aria-hidden": true },
                [13, 24, 40, 53, 35, 20, 11].map((height, index) => h("i", { key: index, style: { height } }))),
            h("div", null, h("h2", { id: "yoru-voice-title" }, "Voice Changer"),
                h("p", null, "Seu pitch, na call e em tempo real.")),
            h("label", { className: "yoru-voice-switch" },
                h("input", { type: "checkbox", checked: config.enabled, onChange: (event: ChangeEvent<HTMLInputElement>) =>
                    save({ enabled: event.currentTarget.checked }) }), "Ativado")),
        h("div", { className: "yoru-voice-control" },
            h("label", { htmlFor: "yoru-voice-pitch" }, "Pitch da voz"),
            h("output", { htmlFor: "yoru-voice-pitch" }, `${formatPitch(config.pitch)} st`),
            h("input", { id: "yoru-voice-pitch", type: "range", min: -12, max: 12, step: 1, value: config.pitch,
                onChange: (event: ChangeEvent<HTMLInputElement>) => { setPreset(null); save({ pitch: event.currentTarget.valueAsNumber }); } }),
            h("div", { className: "yoru-voice-scale", "aria-hidden": true }, h("span", null, "-12 st"), h("span", null, "0"), h("span", null, "+12 st")),
            h("div", { className: "yoru-voice-presets", "aria-label": "Presets de pitch" },
                ([["Grave", -5], ["Natural", 0], ["Agudo", 5]] as const).map(([label, pitch]) => h("button", {
                    key: label, type: "button", "aria-pressed": (preset ?? config.pitch) === pitch,
                    onClick: () => { setPreset(pitch); save({ pitch }); }
                }, label)))),
        h("div", { className: "yoru-voice-devices" },
            h("label", null, "Microfone físico",
                h("select", { value: config.inputId, disabled: testing, onChange: (event: ChangeEvent<HTMLSelectElement>) => save({ inputId: event.currentTarget.value }) },
                    h("option", { value: "" }, "Microfone padrão"),
                    inputs.map((device, index) => h("option", { key: device.deviceId, value: device.deviceId }, device.label || `Microfone ${index + 1}`)))),
            h("label", null, "Saída da call",
                h("select", { value: config.outputId, disabled: testing, onChange: (event: ChangeEvent<HTMLSelectElement>) => save({ outputId: event.currentTarget.value }) },
                    h("option", { value: "" }, "Detectar automaticamente"),
                    outputs.map(device => h("option", { key: device.deviceId, value: device.deviceId }, device.label))))),
        h("label", { className: "yoru-voice-auto" },
            h("span", null, h("strong", null, "Aplicar ao entrar na call"),
                h("small", null, "Mantém o efeito ativo mesmo com o painel fechado.")),
            h("input", { type: "checkbox", checked: config.autoCall, onChange: (event: ChangeEvent<HTMLInputElement>) =>
                save({ autoCall: event.currentTarget.checked }) })),
        h("div", { className: "yoru-voice-session", "data-mode": status.mode },
            h("span", { className: "yoru-voice-state" }, badge),
            h("p", { role: "status" }, status.message || "O teste silencia seu microfone na call antes de ligar o retorno local.")),
        h("div", { className: "yoru-voice-actions" },
            h("button", { type: "button", className: "yoru-voice-primary", disabled: !config.enabled, onClick: () => testing ? endTest() : void startTest() },
                testing ? "Encerrar teste" : "Testar microfone"),
            !testing && status.channel && !routed && h("button", { type: "button", disabled: !config.enabled, onClick: () => void routeCall() }, "Conectar à call")));
}
