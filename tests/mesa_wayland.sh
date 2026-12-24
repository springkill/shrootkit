#!/bin/sh
# Run in a Turnip guest with Weston 14+, wayland-info and Vulkan Tools.
set -eu
ulimit -c 0
unset WAYLAND_DISPLAY WAYLAND_SOCKET DISPLAY LIBGL_KOPPER_DISABLE
runtime=$(mktemp -d)
trap 'rm -rf "$runtime"' EXIT
export XDG_RUNTIME_DIR=$runtime

# Weston does not propagate its client's exit status. Require the inner
# Vulkan client to finish and the GL compositor to present to its parent.
cube='
    unset WAYLAND_DEBUG
    vkcube --wsi wayland --width 320 --height 240 --c 30
    touch "$XDG_RUNTIME_DIR/cube-done"
'
desktop='
    wayland-info > "$XDG_RUNTIME_DIR/globals"
    grep -q wl_shm "$XDG_RUNTIME_DIR/globals"
    if grep -q zwp_linux_dmabuf_v1 "$XDG_RUNTIME_DIR/globals"; then exit 1; fi
    export WAYLAND_DEBUG=client
    exec weston --backend=wayland --renderer=gl --shell=kiosk-shell.so \
        --no-config --width=480 --height=360 --socket=nested -- sh -ec "$1"
'
timeout 30 weston --backend=headless --renderer=pixman --shell=kiosk-shell.so \
    --no-config --width=480 --height=360 --socket=parent -- sh -ec "$desktop" sh "$cube" \
    2>"$runtime/log" || { tail -40 "$runtime/log"; exit 1; }
if ! test -f "$runtime/cube-done" || ! grep -i 'GL renderer: zink.*turnip' "$runtime/log" ||
   ! grep -q 'mesa vk display queue.*wl_surface.*attach(wl_buffer' "$runtime/log"; then
    tail -40 "$runtime/log"
    exit 1
fi
