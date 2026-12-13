#!/bin/sh
# Launch or install the bundled YoruCord build.
set -eu
base=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
config="${XDG_CONFIG_HOME:-$HOME/.config}/YoruCord"
action="${1:-}"

print_menu() {
    color_mode=plain
    if [ -t 1 ] && [ "${TERM:-dumb}" != dumb ] && [ -z "${NO_COLOR+x}" ]; then
        case "${COLORTERM:-}" in
            truecolor|24bit) color_mode=rgb ;;
            *) case "${TERM:-}" in
                *256color*) color_mode=palette ;;
                *) color_mode=ansi ;;
            esac ;;
        esac
    fi

    printf '\n'
    if [ -r "$base/assets/yorucord-terminal.txt" ]; then
        row=0
        while IFS= read -r line; do
            row=$((row + 1))
            case "$color_mode" in
                rgb) printf '\033[38;2;%s;%s;%sm%s\033[0m\n' "$((151 + 14 * row))" "$((17 + 9 * row))" "$((29 + 11 * row))" "$line" ;;
                palette)
                    case "$row" in
                        1) shade=124 ;;
                        2) shade=160 ;;
                        3|4) shade=196 ;;
                        5) shade=203 ;;
                        *) shade=210 ;;
                    esac
                    printf '\033[38;5;%sm%s\033[0m\n' "$shade" "$line" ;;
                ansi) if [ "$row" -lt 4 ]; then
                    printf '\033[31m%s\033[0m\n' "$line"
                else
                    printf '\033[1;31m%s\033[0m\n' "$line"
                fi ;;
                *) printf '%s\n' "$line" ;;
            esac
        done < "$base/assets/yorucord-terminal.txt"
    else
        printf '  YoruCord\n'
    fi

    if [ -s "$config/dist/patcher.js" ]; then
        status='Arquivos do mod instalados'
    else
        status='Primeira instalação'
    fi
    printf '\n  YoruCord · Launcher Linux\n  %s\n\n' "$status"
    printf '  [1] Abrir Discord com YoruCord\n  [2] Instalar ou reparar\n  [3] Desinstalar e restaurar o Discord\n  [0] Sair\n\n'
}

if [ "$action" = --menu ] || { [ -z "$action" ] && [ -t 0 ]; }; then
    if [ "$action" = --menu ]; then shift; fi
    print_menu
    while :; do
        printf '  Escolha uma opção [1]: '
        if ! read -r choice; then exit 0; fi
        case "$choice" in
            ''|1) action=--open; break ;;
            2) action=--install; break ;;
            3) action=--uninstall; break ;;
            0|q|Q) exit 0 ;;
            *) printf '  Opção inválida. Use 0, 1, 2 ou 3.\n' ;;
        esac
    done
    set -- "$action" "$@"
fi

case "${action:---open}" in
    --open)
        if [ -r "$config/launcher-client" ]; then
            label=$(sed -n '1p' "$config/launcher-client")
            resources=$(sed -n '2p' "$config/launcher-client")
            # Versioned Linux installs are replaced by the Discord bootstrapper.
            # Follow its current symlink instead of reopening an old executable.
            client_config="${XDG_CONFIG_HOME:-$HOME/.config}"
            case "$label" in
                Discord) bootstrap="$client_config/discord/Discord" ;;
                'Discord PTB') bootstrap="$client_config/discordptb/DiscordPTB" ;;
                'Discord Canary') bootstrap="$client_config/discordcanary/DiscordCanary" ;;
                *) bootstrap= ;;
            esac
            if [ -n "$bootstrap" ]; then
                case "$resources" in
                    "$(dirname "$bootstrap")"/app-*/resources)
                        active=$(readlink -f "$bootstrap" 2>/dev/null || true)
                        if [ -n "$active" ] && [ -x "$active" ]; then
                            resources="$(dirname "$active")/resources"
                        fi ;;
                esac
            fi
            if [ -f "$resources/app/index.js" ] && grep -qF 'YoruCord Loader' "$resources/app/index.js"; then
                exec sh "$base/linux/launch-discord.sh" "$label" "$resources"
            fi
            if [ -f "$resources/app.asar" ] || [ -f "$resources/_app.asar" ]; then
                printf '%s\n' 'O Discord atualizou ou perdeu o carregador. Reparando o YoruCord…'
                exec sh "$base/install.sh" --repair --resources "$resources" --replace-endcord --launch
            fi
        fi
        exec sh "$base/install.sh" --install --replace-endcord --launch ;;
    --install|--repair)
        shift
        exec sh "$base/install.sh" "$action" --replace-endcord --launch "$@" ;;
    --uninstall)
        shift
        exec sh "$base/install.sh" --uninstall "$@" ;;
    *)
        echo "Uso: sh YoruCord.sh [--menu | --open | --install | --repair | --uninstall]" >&2
        exit 2 ;;
esac
