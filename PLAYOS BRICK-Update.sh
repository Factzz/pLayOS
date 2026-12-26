#!/bin/sh
# PLAYOS BRICK-Update.sh  -  OTA for release 4.5.2 BRICK
# Package: MinUI.zip = the full system package. This script only downloads and verifies it, then puts it
# in the SD card root. The updater already on the card (.tmp_update/tg5040.sh) installs it on the next
# boot, deletes the zip, and the package itself writes VERSION="4.5.2" to .userdata/shared/playos_brick.cfg
#
# Contract with playfe (Settings -> Device -> System update):
#   * playfe downloads this file over HTTPS, runs it with `sh` as root, and shows every line that contains ">>"
#     (text after ">>" is the status line; a number followed by "%" drives the progress bar)
#   * exit code 0 (or 187) = success -> playfe offers to restart; anything else = "Update failed"
set -e
SD="${SDCARD_PATH:-/mnt/SDCARD}"
URL="${PLAYOS_UPDATE_URL:-https://github.com/Factzz/pLayOS/releases/download/4.5.2/MinUI.zip}"
NEWVER="4.5.2"
NEWBUILD=20270127
SIZE=465065591                      # size of MinUI.zip in bytes, only used for the progress bar
NEED_KB=1600000                     # free space: the zip (~450 MB) + unpacking at boot (~1 GB)
PART="$SD/.playos_update.part"      # never named MinUI.zip until it is complete and verified
CFG="$SD/.userdata/shared/playos_brick.cfg"
CA=""; [ -n "$NX_CA_BUNDLE" ] && CA="--ca-certificate=$NX_CA_BUNDLE"
PID=""

cleanup() { [ -z "$PID" ] || kill "$PID" 2>/dev/null || true; rm -f "$PART"; }
fail() { echo ">> $1"; cleanup; exit "${2:-1}"; }
trap 'cleanup; exit 1' INT TERM

# unzip is not guaranteed on the firmware: use what exists (NX ships one in .tmp_update, 7zzs in shared/bin)
UNZIP=""; SEVEN=""
if [ -x "$SD/.tmp_update/tg5040/unzip" ]; then UNZIP="$SD/.tmp_update/tg5040/unzip"
elif command -v unzip >/dev/null 2>&1; then UNZIP=unzip
elif [ -x "$SD/.system/shared/bin/7zzs.aarch64" ]; then SEVEN="$SD/.system/shared/bin/7zzs.aarch64"
fi
zip_test() { if [ -n "$UNZIP" ]; then "$UNZIP" -tqq "$1" >/dev/null 2>&1; else "$SEVEN" t "$1" >/dev/null 2>&1; fi; }
zip_cat()  { if [ -n "$UNZIP" ]; then "$UNZIP" -p "$1" "$2" 2>/dev/null; else "$SEVEN" x -so "$1" "$2" 2>/dev/null; fi; }
cfg_get()  { sed -n "s/^$1=\"\{0,1\}\([0-9.]*\).*/\1/p" "$CFG" 2>/dev/null | head -n 1; }

echo ">> Checking system 2%"
CUR="$(cfg_get VERSION)"; BUILD="$(cfg_get BUILD)"
if [ "$CUR" = "$NEWVER" ] && [ "${BUILD:-0}" -ge "$NEWBUILD" ] 2>/dev/null; then
	echo ">> Already up to date (v$CUR) 100%"
	exit 0
fi
[ -n "$UNZIP$SEVEN" ] || fail "No unzip tool found" 4
grep -q 'MinUI.zip' "$SD/.tmp_update/tg5040.sh" 2>/dev/null || fail "Boot updater not found on SD card" 5

rm -f "$PART"
FREE="$(df -k "$SD" | awk 'END {print $(NF-2)}')"
[ "${FREE:-0}" -ge "$NEED_KB" ] || fail "Not enough space on SD (need $((NEED_KB / 1024)) MB)" 2

echo ">> Downloading 5%"
wget -q -t 3 -T 60 $CA "$URL" -O "$PART" &
PID=$!
while kill -0 "$PID" 2>/dev/null; do
	sleep "${PROGRESS_SEC:-3}"
	GOT="$(wc -c < "$PART" 2>/dev/null || echo 0)"
	PCT=$((5 + GOT / (SIZE / 80))); [ "$PCT" -le 85 ] || PCT=85
	echo ">> Downloading $((GOT / 1048576)) MB $PCT%"
done
wait "$PID" || fail "Download failed" 3
PID=""
[ -s "$PART" ] || fail "Download failed (empty file)" 3

echo ">> Checking package 88%"
zip_test "$PART" || fail "Downloaded file is damaged" 6
zip_cat "$PART" .system/paks/MinUI.pak/launch.sh | head -n 1 | grep -q '^#!' || fail "Not a PLAYOS BRICK package" 6
zip_cat "$PART" .userdata/shared/playos_brick.cfg | grep -q "VERSION=\"$NEWVER\"" || fail "Package is not version $NEWVER" 6

echo ">> Preparing install 95%"
sync
mv -f "$PART" "$SD/MinUI.zip" || fail "Could not place MinUI.zip" 7
sync

echo ">> Done - restart to install $NEWVER 100%"
exit 0
