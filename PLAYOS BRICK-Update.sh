#!/bin/sh
# PLAYOS BRICK-Update.sh  -  OTA for release 4.2BRICK
# Package: BRICK4.2.zip (cumulative; the paths inside the zip are the paths on the SD card):
#   .system/bin/suspend                      power-button wake fix (4.1)
#   .system/paks/Emus/PSP.pak/default.cfg    PSP picture fix: Skip Buffer Effects off by default (4.2)
#
# Contract with playfe (Settings -> Device -> System update):
#   * playfe downloads this file over HTTPS, runs it with `sh` as root, and shows every line that contains ">>"
#     (text after ">>" is the status line; a number followed by "%" drives the progress bar)
#   * exit code 0 (or 187) = success -> playfe offers to restart; anything else = "Update failed"
set -e
SD="${SDCARD_PATH:-/mnt/SDCARD}"
URL="${PLAYOS_UPDATE_URL:-https://github.com/Factzz/pLayOS/releases/download/4.2BRICK/BRICK4.2.zip}"
NEWVER="4.2.0"                      # written to .userdata/shared/playos_brick.cfg after a successful install
TMP=/tmp/playos_brick_update
CA=""; [ -n "$NX_CA_BUNDLE" ] && CA="--ca-certificate=$NX_CA_BUNDLE"
CR="$(printf '\r')"

fail() { echo ">> $1"; rm -rf "$TMP"; exit "${2:-1}"; }

# unzip is not guaranteed on the firmware: use what exists (NX ships one in .tmp_update, 7zzs in shared/bin)
unpack() { # $1 = zip, $2 = target dir
	if command -v unzip >/dev/null 2>&1; then
		unzip -q -o "$1" -d "$2"
	elif [ -x "$SD/.tmp_update/tg5040/unzip" ]; then
		"$SD/.tmp_update/tg5040/unzip" -q -o "$1" -d "$2"
	elif [ -x "$SD/.system/shared/bin/7zzs.aarch64" ]; then
		"$SD/.system/shared/bin/7zzs.aarch64" x -y -o"$2" "$1" >/dev/null
	else
		return 127
	fi
}

# check_file <file> <kind>   kind: script (a /bin/sh script) | cfg (minarch core options: "key = value" lines and # comments)
check_file() {
	case "$2" in
	script)
		head -n 1 "$1" | grep -q '^#!/bin/sh' || fail "Invalid $(basename "$1") (no #!/bin/sh)" 6
		! grep -q "$CR" "$1" || fail "Invalid $(basename "$1") (Windows line endings)" 6
		sh -n "$1" || fail "Invalid $(basename "$1") (syntax error)" 6
		;;
	cfg)
		! grep -q "$CR" "$1" || fail "Invalid $(basename "$1") (Windows line endings)" 6
		! grep -v -E '^(#.*|[A-Za-z0-9_]+ = .+)?$' "$1" | grep -q . || fail "Invalid $(basename "$1") (unexpected line)" 6
		grep -q '^ppsspp_' "$1" || fail "Invalid $(basename "$1") (no ppsspp_ options)" 6
		;;
	esac
}

# install_file <path inside the zip = path on the SD> <mode>
install_file() {
	SRC="x/$1"; DST="$SD/$1"
	[ -f "$SRC" ] || return 0                                      # not part of this package
	mkdir -p "$(dirname "$DST")"
	[ -f "$DST" ] && cp -p "$DST" "$DST.prev" 2>/dev/null || true   # one backup of the previous version
	cp "$SRC" "$DST.new" && chmod "$2" "$DST.new" && sync && mv -f "$DST.new" "$DST" || fail "Install failed: $1" 7
}

rm -rf "$TMP"; mkdir -p "$TMP"; cd "$TMP"

echo ">> Downloading 10%"
wget -q -t 3 -T 60 $CA "$URL" -O pkg.zip || fail "Download failed" 3
[ -s pkg.zip ] || fail "Download failed (empty file)" 3

echo ">> Unpacking 40%"
mkdir x
unpack pkg.zip x || fail "Could not unpack the update" 4
[ -f x/.system/bin/suspend ] || [ -f x/.system/paks/Emus/PSP.pak/default.cfg ] || fail "Nothing to install in the update" 5

echo ">> Checking 60%"
[ ! -f x/.system/bin/suspend ] || check_file x/.system/bin/suspend script
[ ! -f x/.system/paks/Emus/PSP.pak/default.cfg ] || check_file x/.system/paks/Emus/PSP.pak/default.cfg cfg

echo ">> Installing 80%"
install_file .system/bin/suspend 755
install_file .system/paks/Emus/PSP.pak/default.cfg 644

CFG="$SD/.userdata/shared/playos_brick.cfg"
[ -f "$CFG" ] && sed -i "s/^VERSION=.*/VERSION=\"$NEWVER\"/" "$CFG" 2>/dev/null || true

echo ">> Done 100%"
rm -rf "$TMP"
exit 0
