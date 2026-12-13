#!/bin/sh
set -eu
base=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
if [ "$1" != --session ]; then
    state="${XDG_STATE_HOME:-$HOME/.local/state}/YoruCord"
    mkdir -p "$state"
    log="$state/discord.log"
    (umask 077; : > "$log")
    ready=$(mktemp "$state/.launch.XXXXXX")

    # Disconnect stdin, stdout and stderr before Discord inherits them.
    # Keep the bridge in the same detached session as the client.
    if command -v setsid >/dev/null 2>&1; then
        nohup setsid sh "$base/launch-discord.sh" --session "$ready" "$@" </dev/null >>"$log" 2>&1 &
    else
        nohup sh "$base/launch-discord.sh" --session "$ready" "$@" </dev/null >>"$log" 2>&1 &
    fi
    # Wait for the detached child to acknowledge startup before the terminal can close.
    attempts=0
    while [ ! -s "$ready" ] && [ "$attempts" -lt 50 ]; do
        attempts=$((attempts + 1))
        sleep 0.05
    done
    if [ ! -s "$ready" ]; then
        rm -f "$ready"
        printf 'O launcher não conseguiu iniciar. Log: %s\n' "$log" >&2
        exit 1
    fi
    rm -f "$ready"
    printf 'Abrindo o Discord. Log: %s\n' "$log"
    exit 0
fi
ready=$2
label=$3
resources=$4
printf 'ready\n' > "$ready"

case "$label" in
    'Discord (Flatpak)') set -- flatpak run com.discordapp.Discord ;;
    'Discord Canary (Flatpak)') set -- flatpak run com.discordapp.DiscordCanary ;;
    *)
        case "$label" in
            'Discord PTB') binary=DiscordPTB ;;
            'Discord Canary') binary=DiscordCanary ;;
            'Discord Development') binary=DiscordDevelopment ;;
            *) binary=Discord ;;
        esac
        native="$(dirname "$resources")/$binary"
        if [ -x "$native" ]; then
            set -- "$native"
        else
            case "$binary" in
                DiscordPTB) set -- discord-ptb ;;
                DiscordCanary) set -- discord-canary ;;
                DiscordDevelopment) set -- discord-development ;;
                *) set -- discord ;;
            esac
        fi ;;
esac

bridge=
cleanup() {
    if [ -n "$bridge" ]; then
        kill "$bridge" 2>/dev/null || true
        wait "$bridge" 2>/dev/null || true
    fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
if command -v pw-loopback >/dev/null 2>&1; then
    sh "$base/voice-bridge.sh" &
    bridge=$!
else
    printf '%s\n' 'Mic virtual indisponível: o PipeWire precisa do utilitário pw-loopback.' >&2
fi
"$@" --autoplay-policy=no-user-gesture-required
