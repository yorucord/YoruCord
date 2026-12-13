#!/bin/sh
# Creates a temporary PipeWire output/input pair while this process runs.
set -eu
command -v pw-loopback >/dev/null 2>&1 || {
    echo "Instale o utilitário pw-loopback para criar o microfone virtual." >&2
    exit 1
}
exec pw-loopback --name yorucord-voice --channels 1 --channel-map '[ MONO ]' \
    --capture-props='media.class=Audio/Sink node.name=yorucord-voice-output node.description="YoruCord Saida de Voz" node.virtual=true priority.session=0' \
    --playback-props='media.class=Audio/Source node.name=yorucord-voice-mic node.description="YoruCord Microfone" node.virtual=true priority.session=0'
