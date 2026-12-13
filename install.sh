#!/bin/sh
# Instalador local do YoruCord para Linux e macOS.
#
#   sh install.sh --install
#
# Options (all optional; without them you get a menu):
#   --install | --repair | --uninstall   choose the action
#   --all                                 selecionar todas as instalações encontradas
#   --resources DIR                      selecionar uma pasta de recursos detectada
#   --client N                            selecionar o número mostrado no menu
#   --replace-endcord                    autorizar a troca do carregador oficial do Endcord
#   --refresh-files                      atualizar só os arquivos de uma instalação existente
#   --launch                             abrir o Discord após a instalação
#   --local DIR                           usar os arquivos desta pasta no lugar de dist/
#
# Endcord's files go to ~/Library/Application Support/YoruCord/dist (macOS) or ~/.config/YoruCord/dist (Linux).
# Each Discord install gets a small loader in its resources folder; Discord's own app.asar is kept as _app.asar.

set -eu

FILES="patcher.js preload.js renderer.js renderer.css"
# Discord's real app.asar is several MB; anything smaller is another mod's loader stub
ORIGINAL_ASAR_MIN_SIZE=100000

ACTION=""
PICK=""
TARGET_RESOURCES=""
LOCAL_DIR=""
REPLACE_ENDCORD=0
LAUNCH=0
while [ $# -gt 0 ]; do
    case "$1" in
        --install) ACTION=install ;;
        --refresh-files) ACTION=refresh-files ;;
        --repair) ACTION=repair ;;
        --uninstall) ACTION=uninstall ;;
        --all) PICK=all ;;
        --client) shift; PICK="${1:-}"; [ -n "$PICK" ] || { echo "Use --client N" >&2; exit 1; } ;;
        --resources) shift; [ "$#" -gt 0 ] || { echo "Use --resources DIR" >&2; exit 1; }; TARGET_RESOURCES="$1" ;;
        --launch) LAUNCH=1 ;;
        --replace-endcord) REPLACE_ENDCORD=1 ;;
        --local) shift; LOCAL_DIR="${1:-}" ;;
        -h|--help) sed -n '2,13p' "$0" 2>/dev/null || true; exit 0 ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
    shift
done

say() { printf '%s\n' "$*"; }
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }

# Reads an answer from the terminal even when the script itself came through a pipe.
# Without a usable terminal (CI, cron) /dev/tty can exist but not open; the default answer is used then.
ask() {
    REPLY=""
    if { printf '%s' "$1" > /dev/tty; } 2>/dev/null; then
        read -r REPLY < /dev/tty 2>/dev/null || REPLY=""
    fi
}

OS=$(uname -s)
case "$OS" in
    Darwin) ENDCORD_DIR="$HOME/Library/Application Support/YoruCord" ;;
    Linux) ENDCORD_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/YoruCord" ;;
    *) fail "Endcord's installer supports macOS and Linux. On Windows, use EndcordInstaller.exe from https://endcord.com/download" ;;
esac
DIST_DIR="$ENDCORD_DIR/dist"

if [ "$(id -u)" -eq 0 ]; then
    fail "Run this as your normal user, not root. It asks for your password only if a Discord install needs it."
fi
if [ "$OS" = Linux ] && grep -qs CHROMEOS_RELEASE_NAME /etc/lsb-release; then
    fail "ChromeOS is not supported."
fi

TMP=$(mktemp -d 2>/dev/null || mktemp -d -t endcord)
trap 'rm -rf "$TMP"' EXIT
trap 'exit 130' INT TERM

copy_local_files() {
    [ -d "$LOCAL_DIR" ] || fail "$LOCAL_DIR is not a folder"
    for f in $FILES; do
        [ -s "$LOCAL_DIR/$f" ] || fail "$LOCAL_DIR has no $f"
        cp "$LOCAL_DIR/$f" "$TMP/$f"
    done
}

install_files() {
    [ -n "$LOCAL_DIR" ] || LOCAL_DIR="$(dirname "$0")/dist"
    copy_local_files
    mkdir -p "$DIST_DIR"
    # Everything is downloaded and checked before the installed copy is touched
    for f in $FILES; do
        cp "$TMP/$f" "$DIST_DIR/$f.new"
    done
    for f in $FILES; do
        mv -f "$DIST_DIR/$f.new" "$DIST_DIR/$f"
    done
    say "Arquivos do YoruCord em $DIST_DIR"
}

if [ "$ACTION" = refresh-files ]; then
    [ -f "$DIST_DIR/patcher.js" ] || fail "Instale o YoruCord antes de atualizar os arquivos."
    install_files
    say "Abra o Discord para carregar a versão atualizada."
    exit 0
fi

# ---- Finding Discord ------------------------------------------------------------------------------

CLIENTS="$TMP/clients"
: > "$CLIENTS"

# $1 = label, $2 = resources folder of that Discord install
add_client() {
    [ -d "$2" ] || return 0
    [ -f "$2/app.asar" ] || [ -f "$2/_app.asar" ] || [ -f "$2/app/index.js" ] || return 0
    grep -qxF "$1|$2" "$CLIENTS" && return 0
    printf '%s|%s\n' "$1" "$2" >> "$CLIENTS"
}

if [ "$OS" = Darwin ]; then
    for base in /Applications "$HOME/Applications"; do
        for name in "Discord" "Discord PTB" "Discord Canary" "Discord Development"; do
            add_client "$name" "$base/$name.app/Contents/Resources"
        done
    done
else
    for root in /opt/discord /opt/Discord /usr/share/discord /usr/share/Discord /usr/lib/discord /usr/lib64/discord "$HOME/.local/share/discord"; do
        add_client "Discord" "$root/resources"
    done
    for root in /opt/discord-ptb /usr/share/discord-ptb "$HOME/.local/share/discord-ptb"; do
        add_client "Discord PTB" "$root/resources"
    done
    for root in /opt/discord-canary /usr/share/discord-canary "$HOME/.local/share/discord-canary"; do
        add_client "Discord Canary" "$root/resources"
    done
    add_client "Discord Development" /opt/discord-development/resources
    # The Linux bootstrapper points Discord at the active versioned directory.
    for channel in discord discordptb discordcanary; do
        case "$channel" in
            discord) executable=Discord; label=Discord ;;
            discordptb) executable=DiscordPTB; label="Discord PTB" ;;
            discordcanary) executable=DiscordCanary; label="Discord Canary" ;;
        esac
        active=$(readlink -f "${XDG_CONFIG_HOME:-$HOME/.config}/$channel/$executable" 2>/dev/null || true)
        [ -x "$active" ] && add_client "$label" "$(dirname "$active")/resources"
    done
    for flat in /var/lib/flatpak "$HOME/.local/share/flatpak"; do
        add_client "Discord (Flatpak)" "$flat/app/com.discordapp.Discord/current/active/files/discord/resources"
        add_client "Discord Canary (Flatpak)" "$flat/app/com.discordapp.DiscordCanary/current/active/files/discord-canary/resources"
    done
    [ -d /snap/discord ] && say "Snap Discord can't be modded (its files are read-only). Use the .deb, .tar.gz or Flatpak version."
fi

if [ ! -s "$CLIENTS" ]; then
    if [ "$OS" = Darwin ]; then
        fail "No Discord found in /Applications. Install it from https://discord.com/download and open it once."
    fi
    fail "No Discord install found. Install the .deb, .tar.gz or Flatpak version from https://discord.com/download"
fi

# ---- Choosing what to do --------------------------------------------------------------------------

if [ -z "$ACTION" ]; then
    say "Instalador do YoruCord"
    say "  1) Instalar YoruCord"
    say "  2) Reparar YoruCord"
    say "  3) Desinstalar YoruCord"
    say "  4) Quit"
    ask "Choice [1]: "
    case "$REPLY" in
        2) ACTION=repair ;;
        3) ACTION=uninstall ;;
        4|q|Q) exit 0 ;;
        *) ACTION=install ;;
    esac
fi

if [ -n "$TARGET_RESOURCES" ]; then
    PICK=$(awk -F '|' -v target="$TARGET_RESOURCES" '$2 == target { print NR; exit }' "$CLIENTS")
    [ -n "$PICK" ] || fail "Pasta de recursos não detectada: $TARGET_RESOURCES"
fi

if [ -z "$PICK" ] && [ "$(wc -l < "$CLIENTS" | tr -d ' ')" -gt 1 ]; then
    say ""
    say "Discord installs found:"
    i=0
    while IFS='|' read -r label res; do
        i=$((i + 1))
        say "  $i) $label  ($res)"
    done < "$CLIENTS"
    ask "Which one? Number, or Enter for all: "
    PICK="$REPLY"
fi
case "$PICK" in
    ""|all|a|A) PICK=all ;;
    *[!0-9]*) fail "Unknown choice: $PICK" ;;
esac
if [ "$PICK" != all ] && ! sed -n "${PICK}p" "$CLIENTS" | grep -q .; then
    fail "There is no Discord install number $PICK"
fi

# ---- Patching Discord -----------------------------------------------------------------------------

# Same loader the Windows installer writes; it falls back to plain Discord if Endcord can't load
mkdir -p "$TMP/loader"
printf '%s\n' '{' '  "name": "discord",' '  "main": "index.js"' '}' > "$TMP/loader/package.json"
cat > "$TMP/loader/index.js" <<'EOF'
// YoruCord Loader
const { existsSync } = require('fs');
const { join } = require('path');
const appData = process.env.APPDATA || (process.platform === 'darwin' ? join(process.env.HOME, 'Library/Application Support') : (process.env.XDG_CONFIG_HOME || join(process.env.HOME, '.config')));
const localPatcher = join(appData, 'YoruCord', 'dist', 'patcher.js');
const patcherPath = existsSync(localPatcher) ? localPatcher : join(process.env.HOME, '.config', 'YoruCord', 'dist', 'patcher.js');
try {
    require(patcherPath);
} catch (e) {
    console.error('[YoruCord] Failed to load patcher.js, falling back to vanilla _app.asar:', e);
    require(join(__dirname, '..', '_app.asar'));
}
EOF

# Runs as root only when the resources folder isn't writable (system-wide Linux installs)
as_owner() {
    res="$1"
    shift
    if [ -w "$res" ]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    elif command -v doas >/dev/null 2>&1; then
        doas "$@"
    else
        fail "$res needs admin rights, but neither sudo nor doas is installed."
    fi
}

# Keep these two in sync with PRIV_BASH in linux/gui.py. umask and chmod: root's files must stay readable to Discord.
# A full-size app.asar is Discord's own, also right after a package update; a smaller one is another mod's stub.
# The loader is complete before anything of Discord's is moved, and a failed swap puts the old app/ and app.asar back.
# $1 = resources folder, $2 = loader folder, $3 = original-asar size threshold; exit 3 = no Discord app.asar to fall back to
PATCH_SCRIPT='
set -e
umask 022
res="$1"; loader="$2"; min="$3"
asar="$res/app.asar"; backup="$res/_app.asar"; app="$res/app"
new="$res/app.endcord-new"; prev="$res/app.endcord-prev"
size() { if [ -f "$1" ]; then wc -c < "$1" | tr -d " "; else echo 0; fi; }
real=0
[ "$(size "$asar")" -ge "$min" ] && real=1
if [ "$real" = 0 ] && [ "$(size "$backup")" -lt "$min" ]; then
    echo "Discord'"'"'s app.asar is missing in $res; reinstall Discord and try again." >&2
    exit 3
fi
ok=0
rollback() {
    rm -rf "$new"
    [ "$ok" = 1 ] && return
    if [ ! -e "$app" ] && [ -e "$prev" ]; then mv "$prev" "$app"; fi
    if [ ! -e "$app" ] && [ ! -e "$asar" ] && [ "$real" = 1 ]; then mv "$backup" "$asar"; fi
}
trap rollback EXIT
rm -rf "$new"
mkdir "$new"
cp "$loader/index.js" "$loader/package.json" "$new/"
chmod 644 "$new/index.js" "$new/package.json"
if [ "$real" = 1 ]; then mv -f "$asar" "$backup"; else rm -rf "$asar"; fi
rm -rf "$prev"
if [ -e "$app" ]; then mv "$app" "$prev"; fi
mv "$new" "$app"
ok=1
rm -rf "$prev"
'

# $1 = resources folder, $2 = original-asar size threshold; exit 4 = app/ is another mod's loader, left as it is
RESTORE_SCRIPT='
set -e
umask 022
res="$1"; min="$2"
asar="$res/app.asar"; backup="$res/_app.asar"; app="$res/app"
size() { if [ -f "$1" ]; then wc -c < "$1" | tr -d " "; else echo 0; fi; }
if [ ! -f "$app/index.js" ] || ! grep -q YoruCord "$app/index.js"; then
    exit 4
fi
if [ -f "$backup" ]; then
    if [ "$(size "$asar")" -ge "$min" ]; then
        rm -f "$backup"
    else
        rm -rf "$asar"
        mv -f "$backup" "$asar"
    fi
fi
rm -rf "$app"
'

close_discord() {
    if [ "$OS" = Darwin ]; then
        for name in "Discord" "Discord PTB" "Discord Canary" "Discord Development"; do
            pgrep -xq "$name" || continue
            osascript -e "tell application \"$name\" to quit" >/dev/null 2>&1 || true
        done
        sleep 2
        for name in "Discord" "Discord PTB" "Discord Canary" "Discord Development"; do
            pkill -x "$name" 2>/dev/null || true
        done
    else
        for name in Discord DiscordPTB DiscordCanary DiscordDevelopment discord discord-ptb discord-canary; do
            pkill -x "$name" 2>/dev/null || true
        done
    fi
    sleep 1
}

# macOS only lets Terminal change other apps once it has App Management access
explain_mac_permission() {
    say ""
    say "macOS blocked the change. Give your terminal permission to update apps:"
    say "  System Settings > Privacy & Security > App Management > turn on Terminal (or the terminal app you use)"
    say "Then quit and reopen the terminal and run this installer again."
}

flatpak_access() {
    case "$1" in
        *com.discordapp.DiscordCanary*) id=com.discordapp.DiscordCanary ;;
        *com.discordapp.Discord*) id=com.discordapp.Discord ;;
        *) return 0 ;;
    esac
    command -v flatpak >/dev/null 2>&1 || return 0
    # Read access to load Endcord, write access so Endcord can update itself
    if flatpak override --user --filesystem="$ENDCORD_DIR" "$id"; then
        say "  Gave the Flatpak access to $ENDCORD_DIR"
    else
        say "  Couldn't give the Flatpak access. Run: flatpak override --user --filesystem=$ENDCORD_DIR $id"
    fi
}

# On macOS a folder can look writable and still be blocked by App Management, so try a real write first
can_modify() {
    [ "$OS" = Darwin ] || return 0
    if as_owner "$1" touch "$1/.endcord-write-test" 2>/dev/null; then
        as_owner "$1" rm -f "$1/.endcord-write-test"
        return 0
    fi
    explain_mac_permission
    return 1
}

patch_client() {
    if [ -f "$2/app/index.js" ] && ! grep -q YoruCord "$2/app/index.js"; then
        if ! grep -qF "// Endcord Loader" "$2/app/index.js" ||
           ! grep -qF "'Endcord', 'dist', 'patcher.js'" "$2/app/index.js"; then
            say "  $1 já tem outro mod instalado. Restaure o cliente original primeiro."
            return 1
        fi
        if [ "$REPLACE_ENDCORD" != 1 ]; then
            say "  $1 carrega o Endcord. Use --replace-endcord para trocar pelo YoruCord."
            return 1
        fi
    fi
    can_modify "$2" || return 1
    as_owner "$2" sh -c "$PATCH_SCRIPT" sh "$2" "$TMP/loader" "$ORIGINAL_ASAR_MIN_SIZE" || return 1
    say "  Patched $1"
    [ "$OS" = Linux ] && flatpak_access "$2"
    return 0
}

restore_client() {
    can_modify "$2" || return 1
    rc=0
    as_owner "$2" sh -c "$RESTORE_SCRIPT" sh "$2" "$ORIGINAL_ASAR_MIN_SIZE" || rc=$?
    case "$rc" in
        0) say "  Restored $1" ;;
        4) say "  Left $1 as it is: its app folder is another mod's loader" ;;
        *) return 1 ;;
    esac
}

# ---- Doing it -------------------------------------------------------------------------------------

if [ "$ACTION" != uninstall ]; then
    install_files
fi

close_discord

failed=0
selected_label=
selected_resources=
i=0
while IFS='|' read -r label res; do
    i=$((i + 1))
    [ "$PICK" = all ] || [ "$PICK" = "$i" ] || continue
    say "$label:"
    if [ "$ACTION" = uninstall ]; then
        restore_client "$label" "$res" < /dev/null || failed=1
    else
        if patch_client "$label" "$res" < /dev/null; then
            if [ -z "$selected_label" ]; then
                selected_label="$label"
                selected_resources="$res"
            fi
        else
            failed=1
        fi
    fi
done < "$CLIENTS"

say ""
if [ "$ACTION" = uninstall ]; then
    still_used=0
    while IFS='|' read -r label res; do
        grep -qs YoruCord "$res/app/index.js" && still_used=1
    done < "$CLIENTS"
    if [ "$still_used" = 0 ]; then
        rm -rf "$DIST_DIR"
        say "YoruCord desinstalado. As configurações foram guardadas em $ENDCORD_DIR in case you come back."
    else
        say "Removed YoruCord from the selected Discord. Other Discord installs still use it, so its files stay in $DIST_DIR"
    fi
elif [ "$failed" = 0 ]; then
    if [ -n "$selected_label" ] && [ "$OS" = Linux ]; then
        printf '%s\n%s\n' "$selected_label" "$selected_resources" > "$ENDCORD_DIR/launcher-client"
        if [ "$LAUNCH" = 1 ]; then
            sh "$(dirname "$0")/linux/launch-discord.sh" "$selected_label" "$selected_resources"
            exit $?
        fi
    fi
    say "Pronto! Abra o Discord para carregar o YoruCord."
    [ "$OS" = Darwin ] && say "When Discord updates itself on macOS, run this installer again e use --repair."
fi
exit "$failed"
