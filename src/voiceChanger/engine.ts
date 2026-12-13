/* SPDX-License-Identifier: GPL-3.0-or-later */

interface VoicePreferences {
    enabled: boolean;
    pitch: number;
    autoCall: boolean;
    inputId: string;
    outputId: string;
}

const VOICE_PREFERENCE_KEY = "YoruCord.voiceChanger";
const voicePreferences: VoicePreferences = { enabled: true, pitch: 0, autoCall: true, inputId: "", outputId: "" };
let voicePrefsLoaded = false;

export function readVoicePreferences() {
    if (!voicePrefsLoaded) {
        voicePrefsLoaded = true;
        try {
            const saved = JSON.parse(localStorage.getItem(VOICE_PREFERENCE_KEY) ?? "{}");
            if (typeof saved.enabled === "boolean") voicePreferences.enabled = saved.enabled;
            if (typeof saved.autoCall === "boolean") voicePreferences.autoCall = saved.autoCall;
            if (typeof saved.inputId === "string") voicePreferences.inputId = saved.inputId;
            if (typeof saved.outputId === "string") voicePreferences.outputId = saved.outputId;
            if (Number.isFinite(saved.pitch)) voicePreferences.pitch = Math.max(-12, Math.min(12, Math.round(saved.pitch)));
        } catch { /* Storage may be unavailable. */ }
    }
    return { ...voicePreferences };
}

export function updateVoicePreferences(next: VoicePreferences) {
    Object.assign(voicePreferences, next);
    try {
        localStorage.setItem(VOICE_PREFERENCE_KEY, JSON.stringify(voicePreferences));
    } catch { /* Keep the settings for the current session. */ }
}

export function createPitchShift(sampleRate: number, channels: number) {
    const grain = Math.round(sampleRate * 0.05);
    const minimum = Math.round(sampleRate * 0.008);
    const size = grain + minimum + 3;
    const ring = Array.from({ length: channels }, () => new Float32Array(size));
    let write = 0;
    let phase = 0;
    let wet = 0;

    function at(buffer: Float32Array, delay: number) {
        const point = write + size - delay;
        const left = Math.floor(point);
        const fraction = point - left;
        return buffer[left % size] * (1 - fraction) + buffer[(left + 1) % size] * fraction;
    }

    return (input: (Float32Array | undefined)[], output: Float32Array[], semitones: number) => {
        const step = (1 - 2 ** (semitones / 12)) / grain;
        const target = semitones === 0 ? 0 : 1;
        const slew = 1 / (sampleRate * 0.012);

        for (let i = 0; i < output[0].length; i++) {
            wet += Math.max(-slew, Math.min(slew, target - wet));
            phase += step;
            phase -= Math.floor(phase);
            const offset = (phase + 0.5) % 1;
            const mix = phase < 0.5 ? 2 * phase : 2 * (1 - phase);

            for (let channel = 0; channel < channels; channel++) {
                const buffer = ring[channel];
                const dry = input[channel]?.[i] ?? 0;
                buffer[write] = dry;
                if (wet === 0) {
                    output[channel][i] = dry;
                    continue;
                }

                // Two overlapping reads keep the pitch shift continuous when one read head jumps back.
                const shifted = at(buffer, minimum + grain * phase) * mix +
                    at(buffer, minimum + grain * offset) * (1 - mix);
                output[channel][i] = dry + (shifted - dry) * wet;
            }
            write = (write + 1) % size;
        }
    };
}

function createVoiceGraph(input: MediaStream, monitor = false, context = new AudioContext({ latencyHint: "interactive" }), directOutput = monitor) {
    try {
        const tracks = input.getAudioTracks();
        const channels = Math.max(1, Math.min(2, tracks[0]?.getSettings().channelCount ?? 1));
        const source = context.createMediaStreamSource(input);
        const processor = context.createScriptProcessor(1024, channels, channels);
        const destination = context.createMediaStreamDestination();
        const gain = context.createGain();
        const shift = createPitchShift(context.sampleRate, channels);

        gain.gain.value = monitor ? 0.3 : 1;
        const inputData: (Float32Array | undefined)[] = new Array(channels);
        const outputData: Float32Array[] = new Array(channels);
        processor.onaudioprocess = event => {
            for (let i = 0; i < channels; i++) {
                inputData[i] = i < event.inputBuffer.numberOfChannels ? event.inputBuffer.getChannelData(i) : undefined;
                outputData[i] = event.outputBuffer.getChannelData(i);
            }
            shift(inputData, outputData, voicePreferences.enabled ? voicePreferences.pitch : 0);
        };
        source.connect(processor);
        processor.connect(gain);
        if (directOutput) gain.connect(context.destination);
        else gain.connect(destination);

        let closed = false;
        const stop = () => {
            if (closed) return;
            closed = true;
            processor.onaudioprocess = null;
            source.disconnect();
            processor.disconnect();
            gain.disconnect();
            destination.stream.getTracks().forEach(track => track.stop());
            tracks.forEach(track => track.stop());
            void context.close().catch(() => {});
        };
        for (const track of tracks) track.addEventListener("ended", stop, { once: true });

        const track = destination.stream.getAudioTracks()[0];
        const nativeStop = track.stop.bind(track);
        track.stop = () => {
            nativeStop();
            stop();
        };
        return { context, stream: destination.stream, stop };
    } catch (error) {
        void context.close().catch(() => {});
        throw error;
    }
}

let originalCapture: MediaDevices["getUserMedia"] | undefined;
let captureWrapper: MediaDevices["getUserMedia"] | undefined;
const voiceMonitorStops = new Set<() => void>();

export function startVoiceChanger() {
    readVoicePreferences();
    const media = navigator.mediaDevices;
    if (!media?.getUserMedia || captureWrapper) return;
    const capture = originalCapture = media.getUserMedia;
    captureWrapper = async function (this: MediaDevices, constraints) {
        const input = await capture.call(this, constraints);
        if (!constraints?.audio || !voicePreferences.enabled || voicePreferences.pitch === 0 ||
            input.getAudioTracks().some(track => /(yorucord|cable output)/i.test(track.label))) return input;
        let graph: ReturnType<typeof createVoiceGraph> | undefined;
        try {
            graph = createVoiceGraph(input, false);
            void graph.context.resume().catch(() => {});
            return new MediaStream([...graph.stream.getAudioTracks(), ...input.getVideoTracks()]);
        } catch (error) {
            graph?.stop();
            console.warn("[YoruCord] Voice changer could not process this capture", error);
            return input;
        }
    };
    media.getUserMedia = captureWrapper;
}

export function stopVoiceChanger() {
    const media = navigator.mediaDevices;
    if (originalCapture && media?.getUserMedia === captureWrapper) media.getUserMedia = originalCapture;
    captureWrapper = undefined;
    for (const stop of voiceMonitorStops) stop();
}

export function isVoiceOutput(device: MediaDeviceInfo) {
    return device.kind === "audiooutput" && !!device.deviceId && device.deviceId !== "default" &&
        device.deviceId !== "communications" && /yorucord|cable input/i.test(device.label);
}

export async function openVoiceMonitor(inputId: string, outputId: string, virtual: boolean, signal: AbortSignal, onEnd: () => void) {
    readVoicePreferences();
    const media = navigator.mediaDevices;
    if (!media?.getUserMedia) throw new Error("O microfone não está disponível.");
    const capture = originalCapture ?? media.getUserMedia;
    // Resume under the click that opened the controls, before waiting for permissions or device enumeration.
    const context = new AudioContext({ latencyHint: "interactive" }) as AudioContext & { setSinkId?: (id: string) => Promise<void>; };
    const ready = context.resume();
    void ready.catch(() => {});
    let input: MediaStream | undefined;
    let graph: ReturnType<typeof createVoiceGraph> | undefined;
    let element: (HTMLAudioElement & { setSinkId?: (id: string) => Promise<void>; }) | undefined;
    let stopped = false;

    const finish = () => {
        stop();
        onEnd();
    };
    const stop = () => {
        if (stopped) return;
        stopped = true;
        voiceMonitorStops.delete(finish);
        if (element) {
            element.pause();
            element.srcObject = null;
        }
        if (graph) graph.stop();
        else {
            input?.getTracks().forEach(track => track.stop());
            void context.close().catch(() => {});
        }
        signal.removeEventListener("abort", stop);
    };
    voiceMonitorStops.add(finish);
    signal.addEventListener("abort", stop, { once: true });

    try {
        if (signal.aborted) throw signal.reason;
        input = await capture.call(media, {
            audio: {
                deviceId: inputId ? { exact: inputId } : undefined,
                channelCount: { ideal: 1 },
                echoCancellation: !virtual,
                autoGainControl: false
            },
            video: false
        });
        if (stopped || signal.aborted) {
            input.getTracks().forEach(track => track.stop());
            throw signal.reason ?? new Error("Captura encerrada.");
        }
        const track = input.getAudioTracks()[0];
        if (!track || track.readyState === "ended") throw new Error("O microfone físico não enviou uma trilha de áudio.");
        if (/(yorucord|cable output)/i.test(track.label)) {
            throw new Error("Escolha seu microfone físico no plugin antes de ativar a chamada.");
        }
        track.addEventListener("ended", finish, { once: true });

        let directOutput = !virtual;
        if (virtual) {
            const outputs = (await media.enumerateDevices()).filter(isVoiceOutput);
            const selected = outputs.find(device => device.deviceId === outputId) ?? (outputs.length === 1 ? outputs[0] : undefined);
            if (!selected) throw new Error(outputs.length
                ? "Escolha a saída virtual do YoruCord na lista."
                : "Saída virtual não encontrada. No Linux, abra o Discord pelo launcher do YoruCord; no Windows, verifique o VB-CABLE.");
            if (context.setSinkId) {
                try {
                    await context.setSinkId(selected.deviceId);
                    directOutput = true;
                } catch { /* Use the media element when the context cannot switch output. */ }
            }
            if (!directOutput) {
                element = new Audio();
                if (!element.setSinkId) throw new Error("Esta versão do Discord não permite escolher uma saída de áudio.");
                await element.setSinkId(selected.deviceId);
            }
        }

        if (stopped || signal.aborted) throw signal.reason ?? new Error("Captura encerrada.");
        graph = createVoiceGraph(input, !virtual, context, directOutput);
        if (element) {
            element.srcObject = graph.stream;
            await Promise.all([ready, element.play()]);
        } else {
            await ready;
        }
        if (stopped || signal.aborted) throw signal.reason ?? new Error("Captura encerrada.");
        return stop;
    } catch (error) {
        stop();
        throw error;
    }
}
