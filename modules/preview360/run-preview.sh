#!/bin/sh
# Short USB-only preview; no direct clock writes or startup changes.
set -eu
cd /code/camera-preview80/360p
thermal=/sys/class/thermal/thermal_zone0/temp
temp() { cat "$thermal"; }
check_temp() {
    t=$(temp) || return 1
    case "$t" in ''|*[!0-9]*) return 1 ;; esac
    [ "$t" -lt "$1" ]
}
check_temp 70000 || { echo 'REFUSED: temperature unavailable or >=70 C'; exit 1; }
lock=/code/fly_LicheeRV/.camera.lock
if [ -e "$lock" ]; then
    for name in camera.pid supervisor.pid; do
        pid=$(cat "$lock/$name") || exit 1
        case "$pid" in ''|*[!0-9]*) exit 1 ;; esac
        [ ! -e "/proc/$pid" ] || { echo "REFUSED: live PID in $lock"; exit 1; }
    done
fi
[ ! -e /code/camera/run/lock ] || { echo 'REFUSED: /code/camera/run/lock exists'; exit 1; }
if ps w | grep -E '[c]amera_algo80|[c]amera_36long|[f]ly_LicheeRV/camera|[c]amera-preview80 10[.]168'; then
    echo 'REFUSED: camera already in use'; exit 1
fi
[ ! -e /proc/cvitek/vi ] || ! grep -Eq '^ +[0-9]+ +[01] +[0-9]+ +[0-9]{3,}' /proc/cvitek/vi || {
    echo 'REFUSED: VI may already be in use'; exit 1;
}
run=$(mktemp -d "$PWD/run.XXXXXX")
echo "RUN_DIR=$run"
child=
cleanup() {
    if [ -n "$child" ]; then
        kill -TERM "$child" 2>/dev/null || :
        wait "$child" 2>/dev/null || :
    fi
}
trap cleanup EXIT
trap 'exit 0' INT TERM
export LD_LIBRARY_PATH=/mnt/system/usr/lib:/mnt/system/usr/lib/3rd:/usr/bin/lib
./camera-preview80 10.168.97.1 "$run" 80 >"$run/capture.log" 2>&1 &
child=$!
echo "$child" >"$run/camera.pid"
elapsed=0
while kill -0 "$child" 2>/dev/null && [ "$elapsed" -lt 600 ]; do
    check_temp 74500 || { echo 'STOP: temperature unavailable or >=74.5 C'; exit 0; }
    sleep 2
    elapsed=$((elapsed + 2))
done
if kill -0 "$child" 2>/dev/null; then echo 'STOP: 600-second preview limit'; else wait "$child"; fi
