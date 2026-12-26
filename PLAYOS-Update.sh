#!/bin/bash
# ==========================================================
# PLAY OS - OTA Update  (สคริปต์เดียว ตรวจรุ่นเอง / อัปเดตสะสม)
#
#  ตรวจรุ่นจาก VERSION ใน /opt/system/playos_info.cfg
#  ทุกรุ่น ปลายทาง: 4.5.2 build 270127  (ชุด 4.5.2 = opt/ytc + opt/apps ที่แก้ ต้องลงต่อจาก 4.5)
#  ไม่อัปเดต (ยกเลิก ไม่แตะอะไรเลย): เป็น 4.5.2 แล้ว, สาย 3.x และเวอร์ชัน/รุ่นอื่น
#
#  อัปเดตสะสม: ชุดก่อนหน้าที่เครื่องยังไม่มีจะถูกดึงตามไปในรอบเดียว ติดตั้งตามลำดับ:
#     แท้     : 4.0.1 (tag "4.0B") -> 4.0.2 -> 4.0.3 -> 4.0.4 -> 4.1 -> 4.2 -> 4.5 -> 4.5.2
#     X       : 4.0.2 -> 4.0.3 -> 4.1 -> 4.2 -> 4.5 -> 4.5.2
#     RG      : 4.0.2 -> 4.0.3 -> 4.1 -> 4.2 -> 4.2.1 -> 4.2.2 -> 4.5 -> 4.5.1 (PPSSPP) -> 4.5.2
#     ตัวอย่าง: แท้/X 4.5 ได้แค่ 4.5.2 / RG 4.5.1 ได้แค่ 4.5.2
#
#  เครื่องที่ยังต่ำกว่า 4.5: ลบ /opt/apps ของเดิมทั้งโฟลเดอร์ก่อนวางชุดใหม่ และลบ /opt/oldbits-hub
#       (ไฟล์ opt/apps และ opt/oldbits-hub จากชุดเก่ากว่า 4.5 จะไม่ถูกติดตั้ง)
#  4.5.2: ไม่ทับ settings / resume / cast ของ YouTube ที่มีอยู่ในเครื่องแล้ว
#
#  แพ็กเกจแต่ละชุดคัดลอกทับของเดิมแบบ atomic (ไม่ลบไฟล์อื่น ยกเว้น 2 โฟลเดอร์ข้างบน)  ไม่แตะ EmulationStation
#
#  ความปลอดภัย: เช็กพื้นที่/สิทธิ์เขียน /boot ก่อน, สำรองไฟล์เดิมทุกไฟล์ที่จะถูกทับ
#     เป็นไฟล์ .playos_backup_270127.tar ที่ /roms (SD) หรือ /home/ark แล้วแต่ที่ไหนว่างกว่า
#     ถ้าคัดลอกพลาด จะคืนของเดิมและลบไฟล์ใหม่ที่ใส่ไปแล้วให้เอง
#
# แถบหลอดบนหน้าจอ: บรรทัดที่ขึ้นต้นด้วย ">>" คือข้อความสถานะ
#   ถ้ามี "NN%" ในบรรทัด แถบจะเลื่อนตามเปอร์เซ็นต์จริง
# ==========================================================

if [ "$(id -u)" -ne 0 ]; then
    exec sudo -- "$0" "$@"
fi

INFO_FILE="/opt/system/playos_info.cfg"
CURRENT_VERSION_RAW=$(grep -m1 '^VERSION=' "$INFO_FILE" 2>/dev/null | cut -d'"' -f2)
CURRENT_BUILD=$(grep -m1 '^BUILD=' "$INFO_FILE" 2>/dev/null | cut -d'"' -f2 | tr -cd '0-9')

# ===== 4.5 (ทุกรุ่น = ชุดกลางทาง) =====
NEW_BASE_VERSION="4.5.2"
NEW_BUILD=270127
FINAL_URL="https://github.com/Factzz/pLayOS/releases/download/4.5"
FINAL_NAMES=("PlayOS4.5-update270125")
WIPE_DIRS=("opt/apps" "opt/oldbits-hub")     # ลบของเดิมก่อนติดตั้ง (พาธนับจาก /)
P45_VERSION="4.5"
P45_BUILD=270125

# ===== 4.5.1 (เฉพาะ RG = PPSSPP) =====
P451_VERSION="4.5.1"
P451_BUILD=270126
URL_P451="https://github.com/Factzz/pLayOS/releases/download/PPSSPPRG"
P451_NAMES=("ppsspp" "ppsspp-2021")      # zip มีโฟลเดอร์ชื่อเดียวกันข้างใน -> แตกลง /opt
NEED_P45=0; NEED_P451=0; NEED_P452=0

# ===== 4.5.2 (ทุกรุ่น = ชุดสุดท้าย) =====
URL_P452="https://github.com/Factzz/pLayOS/releases/download/4.5.2"
P452_NAMES=("PlayOS4.5.2-update270127")

# ===== 4.2.2 (เฉพาะ RG = ชุดกลางทาง) =====
P422_VERSION="4.2.2"
P422_BUILD=261232
URL_P422="https://github.com/Factzz/pLayOS/releases/download/4.2.2"
P422_NAMES_RG=("PlayOS4_0RG-update261232" "PlayOS4.0RG-update261232")
P422_NAMES=()

# ===== 4.2.1 (เฉพาะ RG = ชุดกลางทาง) =====
P421_VERSION="4.2.1"
P421_BUILD=261231
URL_P421="https://github.com/Factzz/pLayOS/releases/download/4.2.1"
P421_NAMES_RG=("PlayOS4.0RG-update261231" "PlayOS4_0RG-update261231")
P421_NAMES=()

# ===== 4.2 (ชุดกลางทาง ทุกรุ่น) =====
P42_VERSION="4.2"
P42_BUILD=261230
URL_P42="https://github.com/Factzz/pLayOS/releases/download/4.2"
# ชื่อไฟล์ zip บน Release (ไม่รวม .zip) ลองตามลำดับ -- เลือกตามรุ่นหลังตรวจเวอร์ชัน
P42_NAMES_GENUINE=("PlayOS4.0-update261230" "PlayOS4_0-update261230")
P42_NAMES_X=("PlayOS4.0.X.-update261230" "PlayOS4_0_X_-update261230" "PlayOS4.0.X-update261230" "PlayOS4_0_X-update261230")
P42_NAMES_RG=("PlayOS4.0RG-update261230" "PlayOS4_0RG-update261230")
P42_NAMES=()

# ===== 4.1 =====
P41_VERSION="4.1"
P41_BUILD=261217
URL_P41="https://github.com/Factzz/pLayOS/releases/download/4.1"
P41_NAMES_GENUINE=("PlayOS4.0-update261217" "PlayOS4_0-update261217")
P41_NAMES_X=("PlayOS4.0.X.-update261217" "PlayOS4_0_X_-update261217" "PlayOS4.0.X-update261217" "PlayOS4_0_X-update261217")
P41_NAMES_RG=("PlayOS4.0RG-update261217" "PlayOS4_0RG-update261217")
P41_NAMES=()
VARIANT_LABEL="PLAY OS"
IS_RG=0
CHAIN=0     # 1 = แท้ (ดึง 4.0.1-4.0.4 + 4.1) / 2 = X, RG (ดึง 4.0.2-4.0.3 + 4.1; RG ต่อด้วย 4.2 + 4.2.1)

# รูปแบบเวอร์ชันของแต่ละรุ่น
PATTERN_GENUINE='^4\.[0-5](\.[0-9]+)?([[:space:]\(_-]*B(ETA)?\)?)?$'
PATTERN_X='^4\.[0-5](\.[0-9]+)?[[:space:]]*\(X\)$'
PATTERN_RG='^4\.[0-5](\.[0-9]+)?[[:space:]]+RG([[:space:]]+EDITION)?$'

# ===== 4.0.4 =====
P404_VERSION="4.0.4"
P404_BUILD=261212
URL_P404="https://github.com/Factzz/pLayOS/releases/download/4.0.4"
P404_NAMES=("4_0_4_261212" "PlayOS4_0-update261212" "PlayOS4.0-update261212")

# ===== ชุด 4.0.3 (เครื่องที่ยังต่ำกว่า 4.0.3) =====
P403_VERSION="4.0.3"
P403_BUILD=261211
URL_P403="https://github.com/Factzz/pLayOS/releases/download/4.0.3"
P403_NAMES=("PlayOS4_0-update261211" "PlayOS4.0-update261211")

# ===== ชุด 4.0.2 (เครื่องที่ยังต่ำกว่า 4.0.2) =====
P402_VERSION="4.0.2"
P402_BUILD=261207
URL_P402="https://github.com/Factzz/pLayOS/releases/download/4.0.2"
P402_NAMES=("PlayOS4.0-update261207" "PlayOS4_0-update261207")

# ===== ชุด 4.0.1 (เครื่องที่ยังต่ำกว่า 4.0.1) =====
P401_VERSION="4.0.1"
P401_BUILD=261203
URL_P401="https://github.com/Factzz/pLayOS/releases/download/4.0B"
P401_NAMES=("PlayOS4.0-update261203" "PlayOS4_0-update261203")
GENUINE_PATTERN='^4\.0(\.[0-9]+)?([[:space:]\(_-]*B(ETA)?\)?)?$'   # "4.0", "4.0.1", "4.0 B", "4.0(B)" (ไม่รวม X / RG)

BACKUP_DIR="/home/ark/.playos_backup_270127"
ES_CFG="/etc/emulationstation/es_systems.cfg"
OTG_DEST="/opt/system/Advanced/OTG_fix.sh"

STAGE_DIR="/home/ark/.playos_stage"

# ---------- log: รายละเอียดลงไฟล์ / หน้าจอแสดงแค่สถานะสั้นๆ ----------
LOG_FILE="/home/ark/PLAYOS-update-270127.log"
exec 3>&1
exec >>"$LOG_FILE" 2>&1
say() { echo ">> $*"; echo ">> $*" >&3; }

# ---------- diagnostics: จดสาเหตุที่สคริปต์จบ/ถูกหยุด ลง log ----------
trap 'rc=$?; echo "[$(date +%T)] script exit rc=$rc"' EXIT
trap 'echo "[$(date +%T)] got SIGPIPE (GUI pipe closed) - continuing"' PIPE
trap 'echo "[$(date +%T)] got SIGHUP - continuing"' HUP
trap 'echo "[$(date +%T)] got SIGTERM"; exit 143' TERM
trap 'echo "[$(date +%T)] got SIGINT"; exit 130' INT
echo "[$(date)] start pid=$$"
df -h / /boot /home/ark 2>&1 | tail -n 3
free -m 2>&1 | sed -n 2p

[ -z "$CURRENT_BUILD" ] && CURRENT_BUILD=0

say "PLAY OS Updater - current: ${CURRENT_VERSION_RAW:-unknown} (build $CURRENT_BUILD) 2%"


# ---------- ตรวจเวอร์ชัน: ตระกูล 4.0.x ทุกสาย ----------
ver_lt() {  # true ถ้า $1 < $2
    [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n1)" = "$1" ]
}
older_than() {  # older_than <ver> <build> : เครื่องนี้ยังไม่ถึง ver/build นั้น
    ver_lt "$VERSION_BASE" "$1" || { [ "$VERSION_BASE" = "$1" ] && [ "$CURRENT_BUILD" -lt "$2" ]; }
}

VERSION_UC=$(echo "$CURRENT_VERSION_RAW" | tr '[:lower:]' '[:upper:]')
VERSION_BASE=$(echo "$CURRENT_VERSION_RAW" | grep -oE '^[0-9]+(\.[0-9]+)*')
VERSION_MM=$(echo "$VERSION_BASE" | cut -d. -f1,2)
MODE="cancel"; NEED_P401=0; NEED_P402=0; NEED_P403=0; NEED_P404=0; NEED_P41=0; NEED_P42=0; NEED_P421=0; NEED_P422=0

# ---- ตรวจรุ่นจากสตริงเวอร์ชัน ----
if [[ "$VERSION_UC" =~ $PATTERN_X ]]; then
    VARIANT_LABEL="PLAY OS 4.x(X)"; CHAIN=2; P41_NAMES=("${P41_NAMES_X[@]}"); P42_NAMES=("${P42_NAMES_X[@]}")
elif [[ "$VERSION_UC" =~ $PATTERN_RG ]]; then
    VARIANT_LABEL="PLAY OS 4.x RG EDITION"; CHAIN=2; P41_NAMES=("${P41_NAMES_RG[@]}"); P42_NAMES=("${P42_NAMES_RG[@]}")
    P421_NAMES=("${P421_NAMES_RG[@]}"); P422_NAMES=("${P422_NAMES_RG[@]}"); IS_RG=1
elif [[ "$VERSION_UC" =~ $PATTERN_GENUINE ]]; then
    VARIANT_LABEL="PLAY OS 4.x"; CHAIN=1; P41_NAMES=("${P41_NAMES_GENUINE[@]}"); P42_NAMES=("${P42_NAMES_GENUINE[@]}")
fi

if [ -z "$VERSION_BASE" ]; then
    CANCEL_MSG="Cannot read current version (yours: UNKNOWN). Update canceled."
elif [ "${VERSION_BASE%%.*}" != "4" ]; then
    CANCEL_MSG="This update only applies to PLAY OS 4.x (yours: ${CURRENT_VERSION_RAW:-UNKNOWN}). Update canceled."
elif [ "$CHAIN" = "0" ]; then
    CANCEL_MSG="This update is not for this model (yours: ${CURRENT_VERSION_RAW:-UNKNOWN}). Update canceled."
elif ! older_than "$NEW_BASE_VERSION" "$NEW_BUILD"; then
    CANCEL_MSG="Already up to date (v$VERSION_BASE, build $CURRENT_BUILD). Update canceled."
else
    MODE="go"
    older_than "$P45_VERSION" "$P45_BUILD" && NEED_P45=1
    [ "$IS_RG" = "1" ] && older_than "$P451_VERSION" "$P451_BUILD" && NEED_P451=1
    NEED_P452=1
    [ "$NEED_P45" = "1" ] || WIPE_DIRS=()      # เป็น 4.5 ขึ้นไปแล้ว ห้ามลบ opt/apps
    # ---- ชุดก่อนหน้า: เครื่องที่ยังไม่มีชุดไหน -> ดึงตามไปด้วย ----
    # 4.2.1 และ 4.2.2 เป็นชุดกลางทางเฉพาะ RG
    if [ "$IS_RG" = "1" ]; then
        older_than "$P421_VERSION" "$P421_BUILD" && NEED_P421=1
        older_than "$P422_VERSION" "$P422_BUILD" && NEED_P422=1
    fi
    older_than "$P42_VERSION" "$P42_BUILD" && NEED_P42=1
    older_than "$P41_VERSION" "$P41_BUILD" && NEED_P41=1
    older_than "$P403_VERSION" "$P403_BUILD" && NEED_P403=1
    older_than "$P402_VERSION" "$P402_BUILD" && NEED_P402=1
    if [ "$CHAIN" = "1" ]; then      # 4.0.1 และ 4.0.4 เฉพาะรุ่นแท้
        older_than "$P404_VERSION" "$P404_BUILD" && NEED_P404=1
        older_than "$P401_VERSION" "$P401_BUILD" && NEED_P401=1
    fi
fi

if [ "$MODE" = "cancel" ]; then
    say "$CANCEL_MSG"
    sleep 3; exit 0
fi
echo "[mode] update $VARIANT_LABEL  need_4.0.1=$NEED_P401 need_4.0.2=$NEED_P402 need_4.0.3=$NEED_P403 need_4.0.4=$NEED_P404 need_4.1=$NEED_P41 need_4.2=$NEED_P42 need_4.2.1=$NEED_P421 need_4.2.2=$NEED_P422 need_4.5=$NEED_P45 need_4.5.1=$NEED_P451 need_4.5.2=$NEED_P452 -> $NEW_BASE_VERSION"


# ---------- ฟังก์ชันร่วม ----------
fail_exit() { rm -rf "$STAGE_DIR"; sleep 3; exit 1; }

PKG_IDX=0
try_get() {  # try_get <url> <ไฟล์ปลายทาง> : ตั้ง GOT=1 ถ้าได้ไฟล์ / MISSING=1 ถ้าเซิร์ฟเวอร์ตอบ 404
    local outtxt
    GOT=0; MISSING=0
    outtxt=$(wget -nv -t 3 -T 60 -O "$2" "$1" 2>&1)
    echo "[$(date +%T)] wget ${1##*/} rc=$? size=$(stat -c %s "$2" 2>/dev/null) $outtxt" | tail -n 3
    if [ -s "$2" ]; then GOT=1; return; fi
    rm -f "$2"
    echo "$outtxt" | grep -q "ERROR 404" && MISSING=1
}

# fetch_pkg <url-base> <ชื่อแพ็กเกจ> [optional]
#   ได้ $STAGE_DIR/<ชื่อ>.zip  (ไฟล์เดียว หรือประกอบจากชิ้น .001 .002 ... ถ้าไม่มีไฟล์เดียว)
#   optional: ถ้าไม่พบบนเซิร์ฟเวอร์ คืนค่า 1 (ไม่หยุดสคริปต์)
fetch_pkg() {
    local ub="$1" p="$2" opt="$3" out="$STAGE_DIR/$2.zip" n=1 part pct
    local base=$((5 + PKG_IDX * 4))

    say "Downloading $p.zip... ${base}%"
    try_get "$ub/$p.zip" "$out"
    if [ "$GOT" = "1" ]; then PKG_IDX=$((PKG_IDX + 1)); return 0; fi
    if [ "$MISSING" != "1" ]; then
        say "FAILED to download $p.zip - nothing was changed."
        fail_exit
    fi

    # ไม่มีไฟล์เดียว -> ลองโหลดแบบแบ่งชิ้น
    : > "$out"
    while [ "$n" -le 99 ]; do
        part=$(printf '%s.zip.%03d' "$p" "$n")
        pct=$((base + n)); [ "$pct" -gt $((base + 4)) ] && pct=$((base + 4))
        say "Downloading $part... ${pct}%"
        try_get "$ub/$part" "$STAGE_DIR/$part"
        if [ "$GOT" = "1" ]; then
            cat "$STAGE_DIR/$part" >> "$out" && rm -f "$STAGE_DIR/$part"
            n=$((n + 1))
        elif [ "$MISSING" = "1" ] && [ "$n" -gt 1 ]; then
            break                                   # หมดชิ้นแล้ว
        elif [ "$MISSING" = "1" ]; then
            rm -f "$out"
            if [ "$opt" = "optional" ]; then return 1; fi
            say "FAILED: $p.zip not found on server - nothing was changed."
            fail_exit
        else
            say "FAILED to download $part - nothing was changed."
            fail_exit
        fi
    done
    echo "[parts] $p: $((n - 1)) part(s) -> $(stat -c %s "$out") bytes"
    PKG_IDX=$((PKG_IDX + 1))
    return 0
}


# ==========================================================
#  4.0  ->  4.0.1 / 261203
# ==========================================================
avail_mb() { df -Pm "$1" 2>/dev/null | awk 'NR==2 {print $4}'; }
fs_id() { stat -c %d "$1" 2>/dev/null; }

reclaim_space() {  # เคลียร์ของที่ลบได้ปลอดภัยบนระบบ (สำรองเก่า/แคช/log เก่า) เมื่อพื้นที่ระบบไม่พอ
    echo "[reclaim] before: root free=$(avail_mb /)MB"
    rm -rf /home/ark/.playos_backup_* /roms/.playos_backup_* 2>/dev/null        # สำรองของอัปเดตรอบก่อนๆ (รอบนี้จะสร้างใหม่)
    command -v apt-get >/dev/null 2>&1 && apt-get clean >/dev/null 2>&1
    rm -rf /var/cache/apt/archives/*.deb /var/cache/apt/archives/partial/* 2>/dev/null
    command -v journalctl >/dev/null 2>&1 && journalctl --vacuum-size=2M >/dev/null 2>&1
    find /var/log -type f \( -name '*.gz' -o -name '*.[0-9]' -o -name '*.old' \) -delete 2>/dev/null
    rm -rf /var/tmp/* 2>/dev/null
    sync
    echo "[reclaim] after: root free=$(avail_mb /)MB"
}

CREATED_LIST=""
copy_tree() {  # copy_tree <src_root> : คัดลอกทุกไฟล์ไปที่ / (แบบ atomic ต่อไฟล์) ตั้ง COPY_FAIL=1 ถ้าพลาด
    local src="$1" f rel dest cnt=0 d ERRF="${STAGE_DIR:-/tmp}/copy.err"
    COPY_FAIL=0; COPY_ERR=""
    while IFS= read -r -d '' f; do
        rel="${f#"$src"/}"
        dest="/$rel"
        if [ -n "$CREATED_LIST" ]; then                # จดโฟลเดอร์ที่ยังไม่เคยมี (ไว้ลบตอนย้อนกลับ)
            d="$(dirname "$dest")"
            while [ ! -d "$d" ] && [ "$d" != "/" ]; do printf '%s\0' "$d" >> "$CREATED_LIST.dirs"; d="$(dirname "$d")"; done
        fi
        if ! mkdir -p "$(dirname "$dest")"; then
            COPY_ERR="cannot create folder ${dest%/*}"; echo "[copy] mkdir FAILED for $dest"; COPY_FAIL=1; break
        fi
        # จดไฟล์ที่ยังไม่เคยมี (ไว้ลบตอนย้อนกลับ)
        if [ -n "$CREATED_LIST" ] && [ ! -e "$dest" ]; then printf '%s\0' "$dest" >> "$CREATED_LIST"; fi
        if cp -f "$f" "$dest.pkgnew" 2>"$ERRF" && mv -f "$dest.pkgnew" "$dest" 2>>"$ERRF"; then
            cnt=$((cnt + 1))
        else
            rm -f "$dest.pkgnew"
            # ที่ไม่พอเก็บไฟล์ 2 ชุดพร้อมกัน: ลบของเดิมก่อนแล้วคัดลอกตรงๆ (ของเดิมมีสำรอง .tar ไว้แล้ว ถ้าพลาดจะคืนให้)
            if [ -f "$dest" ] && rm -f "$dest" 2>"$ERRF" && cp -f "$f" "$dest" 2>"$ERRF"; then
                cnt=$((cnt + 1)); echo "[copy] replaced in place (no room for 2 copies): $dest"
            else
                COPY_ERR="$(tail -n 1 "$ERRF" 2>/dev/null | sed -E 's#^(cp|mv|rm): ##' | cut -c1-80)"
                [ -n "$COPY_ERR" ] || COPY_ERR="cannot write $dest"
                echo "[copy] FAILED $dest : $COPY_ERR"; df -Pm / 2>/dev/null | tail -n 1; df -Pi / 2>/dev/null | tail -n 1
                COPY_FAIL=1; break
            fi
        fi
    done < <(find "$src" -type f -print0)
    echo "[copy] $cnt file(s) copied from $src (fail=$COPY_FAIL)"
}

backup_existing() {  # backup_existing <src_root> : เก็บของเดิมที่จะถูกทับ (เรียกซ้ำได้ ไม่ล้างของที่สำรองไว้ก่อนหน้า)
    local src="$1" f rel
    mkdir -p "$BACKUP_DIR"
    while IFS= read -r -d '' f; do
        rel="${f#"$src"/}"
        case "$rel" in roms/*) continue ;; esac
        [ -f "/$rel" ] || continue
        mkdir -p "$BACKUP_DIR/$(dirname "$rel")" && cp -f "/$rel" "$BACKUP_DIR/$rel"
    done < <(find "$src" -type f -print0)
    echo "[backup] $(find "$BACKUP_DIR" -type f | wc -l) file(s) in $BACKUP_DIR"
}

write_otg_fix() {  # OTG_fix.sh (ฝังไว้ในสคริปต์นี้)
    mkdir -p "$(dirname "$OTG_DEST")"
    cat > "$OTG_DEST.new" <<'OTG_FIX_EOF'
#!/bin/bash
ROOT="/boot"
cd "$ROOT" || exit 1
LOG="$ROOT/OTG_fix.log"

command -v dtc >/dev/null || { echo "dtc not found"; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

{
  printf '\tvcc_host {\n'
  printf '\t\tcompatible = "regulator-fixed";\n'
  printf '\t\tregulator-name = "vcc_host";\n'
  printf '\t\tregulator-min-microvolt = <0x4c4b40>;\n'
  printf '\t\tregulator-max-microvolt = <0x4c4b40>;\n'
  printf '\t\tgpio = <0x5c 0x0f 0x00>;\n'
  printf '\t\tenable-active-high;\n'
  printf '\t\tregulator-always-on;\n'
  printf '\t\tvin-supply = <0x64>;\n'
  printf '\t};\n'
} > "$TMP/vcc_host.txt"

# node_ph FILE HEADER_REGEX END_LINE PHANDLE_LINE_PREFIX -> decimal phandle
node_ph() {
  local h
  h=$(awk -v hdr="$2" -v end="$3" -v pre="$4" '
    $0 ~ hdr {n=1; next}
    n && $0 == end {exit}
    n && index($0, pre) == 1 {match($0, /0x[0-9a-fA-F]+/); print substr($0, RSTART, RLENGTH); exit}
  ' "$1")
  [ -n "$h" ] && echo $((h))
}

pwm0_status() {
  awk '
    /^\tpwm@ff200000 [{]$/ {n=1; next}
    n && /^\t};$/ {exit}
    n && /^\t\tstatus = / {gsub(/.*= "|";.*/, ""); print; exit}
  ' "$1"
}

process() {
  local f="$1"
  local dts="$TMP/in.dts" out="$TMP/out.dts" t2="$TMP/t.dts" new="$TMP/new.dtb"
  local g0 vs jph pwm0 changed=0

  R_RUM="-"; R_PWM="-"; R_VH="-"; R_WR="-"

  if ! dtc -q -I dtb -O dts -o "$dts" "$f" 2>/dev/null; then
    R_WR="DECOMPILE-FAIL"
    return
  fi
  cp "$dts" "$out"

  g0=$(node_ph "$dts" $'^\t\tgpio0@ff040000 [{]$' $'\t\t};' $'\t\t\tphandle = <')
  vs=$(node_ph "$dts" $'^\t(vccsys|vcc_sys) [{]$' $'\t};' $'\t\tphandle = <')

  # ---- rumble: PWM0 (GPIO0_B7) -> rumble-gpio GPIO0_A0, PWM0 disabled
  if awk '
      /^\todroidgo3-joypad [{]$/ {n=1; next}
      n && /^\t};$/ {exit}
      n && /^\t\trumble-gpio = </ {f=1}
      END {exit !f}
    ' "$dts"; then
    R_RUM="ALREADY"
  else
    jph=$(awk '
      /^\todroidgo3-joypad [{]$/ {n=1; next}
      n && /^\t};$/ {exit}
      n && /^\t\tpwms = </ {match($0, /0x[0-9a-fA-F]+/); print substr($0, RSTART, RLENGTH); exit}
    ' "$dts")
    pwm0=$(node_ph "$dts" $'^\tpwm@ff200000 [{]$' $'\t};' $'\t\tphandle = <')

    if [ -z "$jph" ]; then
      R_RUM="SKIP:NO-PWMS"
    elif [ -z "$pwm0" ] || [ $((jph)) -ne "$pwm0" ]; then
      R_RUM="SKIP:PWMS-NOT-PWM0"
    elif [ "$(grep -cE "^\s+pwms = <0x0*$(printf '%x' $((jph)))[ >]" "$dts")" -ne 1 ]; then
      R_RUM="SKIP:PWM0-SHARED"
    elif [ "${g0:-}" != "92" ]; then
      R_RUM="SKIP:GPIO0-PH"
    elif grep -qE '<0x5c 0x0+ |rockchip,pins = <0x0+ 0x0+ ' "$dts"; then
      R_RUM="SKIP:A0-IN-USE"
    else
      awk '
        /^\todroidgo3-joypad [{]$/ {n=1}
        n && /^\t};$/ {n=0}
        n && /^\t\tpwms = </ {print "\t\trumble-gpio = <0x5c 0x00 0x00>;"; next}
        n && /^\t\tpwm-names = / {next}
        {print}
      ' "$out" > "$t2" && mv "$t2" "$out"
      awk '
        /^\tpwm@ff200000 [{]$/ {n=1}
        n && /^\t};$/ {n=0}
        n && /^\t\tstatus = / {print "\t\tstatus = \"disabled\";"; next}
        {print}
      ' "$out" > "$t2" && mv "$t2" "$out"
      R_RUM="MOVED"
      changed=1
    fi
  fi

  # ---- vcc_host
  if grep -qE $'^\tvcc_host [{]$' "$dts"; then
    R_VH="ALREADY"
  elif [ -z "$vs" ]; then
    R_VH="SKIP:NO-VCCSYS"
  elif [ "$vs" != "100" ]; then
    R_VH="SKIP:VCCSYS-PH"
  elif [ "${g0:-}" != "92" ]; then
    R_VH="SKIP:GPIO0-PH"
  elif grep -qE '<0x5c 0x0f ' "$dts"; then
    R_VH="SKIP:B7-IN-USE"
  else
    awk -v blk="$TMP/vcc_host.txt" '
      /^\t(vccsys|vcc_sys) [{]$/ {n=1}
      {print}
      n && /^\t};$/ {n=0; while ((getline l < blk) > 0) print l; close(blk)}
    ' "$out" > "$t2" && mv "$t2" "$out"
    R_VH="ADDED"
    changed=1
  fi

  R_PWM=$(pwm0_status "$out"); R_PWM="${R_PWM:--}"

  if [ "$changed" = 1 ]; then
    if dtc -q -I dts -O dtb -o "$new" "$out" 2>/dev/null && [ -s "$new" ]; then
      cp "$new" "$f" && R_WR="WRITTEN" || R_WR="COPY-FAIL"
    else
      R_WR="COMPILE-FAIL"
    fi
  else
    R_WR="UNCHANGED"
  fi
}

rows=()
total=0; n_moved=0; n_added=0; n_written=0; n_skip=0; n_fail=0

while IFS= read -r -d '' f; do
  rel="${f#./}"
  dir="$(dirname "$rel")"
  base="$(basename "$rel")"
  case "${base,,}" in *uboot*) continue ;; esac

  total=$((total + 1))
  process "$f"

  [ "$R_RUM" = "MOVED" ] && n_moved=$((n_moved + 1))
  [ "$R_VH" = "ADDED" ] && n_added=$((n_added + 1))
  [ "$R_WR" = "WRITTEN" ] && n_written=$((n_written + 1))
  case "$R_RUM$R_VH" in *SKIP*) n_skip=$((n_skip + 1)) ;; esac
  case "$R_WR" in *FAIL*) n_fail=$((n_fail + 1)) ;; esac

  rows+=("$dir"$'\t'"$base"$'\t'"$R_RUM"$'\t'"$R_PWM"$'\t'"$R_VH"$'\t'"$R_WR")
done < <(find . -maxdepth 1 -type f -iname '*.dtb' -print0 | sort -z)

{
  echo "OTG fix - $(date '+%Y-%m-%d %H:%M:%S')"
  echo "Root: $ROOT"
  echo "DTBs: $total"
  echo
  {
    printf 'FOLDER\tFILE\tRUMBLE\tPWM0\tVCC_HOST\tWRITE\n'
    [ "${#rows[@]}" -gt 0 ] && printf '%s\n' "${rows[@]}"
  } | column -t -s $'\t'
  echo
  echo "Summary:"
  echo "  Rumble moved:     $n_moved"
  echo "  vcc_host added:   $n_added"
  echo "  Files written:    $n_written"
  echo "  With skips:       $n_skip"
  echo "  Failures:         $n_fail"
} | tee "$LOG"
OTG_FIX_EOF
    chmod 755 "$OTG_DEST.new" && chown ark:ark "$OTG_DEST.new" && mv -f "$OTG_DEST.new" "$OTG_DEST"
}


# get_package <url-base> <ตัวแปรที่รับพาธ zip> <ชื่อไฟล์ที่ลองตามลำดับ...>
get_package() {
    local ub="$1" outvar="$2" n idx0=$PKG_IDX
    shift 2
    for n in "$@"; do
        PKG_IDX=$idx0
        if fetch_pkg "$ub" "$n" optional; then printf -v "$outvar" '%s' "$STAGE_DIR/$n.zip"; return 0; fi
    done
    say "Not found (404): tag ${ub##*/} / $1.zip"
    return 1
}

# unpack_pkg <zip> <โฟลเดอร์ปลายทาง> : แตกแล้วตั้ง PKG_ROOT (ข้ามโฟลเดอร์ห่อเดียวที่ไม่ใช่โฟลเดอร์ระบบ)
unpack_pkg() {
    local zip="$1" dir="$2" only
    mkdir -p "$dir"
    unzip -q -o "$zip" -d "$dir" || return 1
    rm -f "$zip"
    PKG_ROOT="$dir"
    if [ "$(ls -A "$dir" | wc -l)" = "1" ]; then
        only="$(ls -A "$dir")"
        case "$only" in
            boot|etc|home|lib|opt|usr|roms|tmp|var|bin|sbin) ;;                 # เป็นโฟลเดอร์ระบบจริง ไม่ใช่ตัวห่อ
            *) [ -d "$dir/$only" ] && PKG_ROOT="$dir/$only" ;;
        esac
    fi
    rm -rf "$PKG_ROOT/tmp"                          # tmp/ = สคริปต์ของ dArkOSen ไม่ใช้
    [ -n "$(find "$PKG_ROOT" -type f | head -n 1)" ]
}

# ---------- 4.2.2 (RG): แก้ "Argument list too long" ใน PortMaster control.txt ----------
# ถ้า sdl_controllerconfig ใหญ่เกิน ~100KB (ฐานข้อมูลจอยทั้งไฟล์) Linux ปฏิเสธทุกคำสั่งที่รันต่อ
# แทรกโค้ดจำกัดขนาดหลังบรรทัดที่อ่านไฟล์เข้าตัวแปร (สำรอง control.txt.bak ก่อนแก้, รันซ้ำไม่แทรกซ้ำ)
patch_pm_sdl() {
    local d f n blk TARGET_LINE MARK
    TARGET_LINE='sdl_controllerconfig="$(< "${SDL_GAMECONTROLLERCONFIG_FILE}")"'
    MARK='PATCH: limit sdl_controllerconfig'
    blk="$(mktemp)"
    cat > "$blk" <<'EOB'
# --- PATCH: limit sdl_controllerconfig (Linux จำกัด 1 ตัวแปรไม่เกิน ~128KB) ---
if [ "${#sdl_controllerconfig}" -gt 100000 ]; then
  _pad="$(grep -o 'deviceName="[^"]*"' "${HOME}/.config/emulationstation/es_input.cfg" 2>/dev/null | head -n1 | cut -d'"' -f2)"
  sdl_controllerconfig=""
  [ -n "$_pad" ] && sdl_controllerconfig="$(grep -F -e "$_pad" "${SDL_GAMECONTROLLERCONFIG_FILE}" | head -n 20)"
fi
# --- END PATCH ---
EOB
    for d in ${PM_PATCH_DIRS:-/opt/system/Tools/PortMaster /roms/ports/PortMaster /roms2/ports/PortMaster}; do
        f="$d/control.txt"
        [ -f "$f" ] || { echo "[pm-patch] skip (no file): $f"; continue; }
        if grep -q -F "$MARK" "$f"; then echo "[pm-patch] already patched: $f"; continue; fi
        n="$(grep -n -F "$TARGET_LINE" "$f" | head -n1 | cut -d: -f1)"
        if [ -z "$n" ]; then echo "[pm-patch] target line not found: $f (left untouched)"; continue; fi
        [ -f "$f.bak" ] || cp -a "$f" "$f.bak"
        sed -i "${n}r $blk" "$f" && echo "[pm-patch] patched: $f (after line $n)"
    done
    rm -f "$blk"
}

run_update() {
    local zip401="" zip402="" zip403="" zip404="" zip41="" zip42="" zip421="" zip422="" zipfinal="" z roots=() root pct zip_mb=0 un_mb=0 need_stage need_root need_boot
    local f rel

    say "Preparing update files... 5%"
    local sb="/home/ark"
    if [ -d /roms ] && touch /roms/.playos_w 2>/dev/null; then
        rm -f /roms/.playos_w
        if [ "$(avail_mb /roms)" -gt "$(avail_mb /home/ark)" ] 2>/dev/null; then sb="/roms"; fi
    fi
    rm -rf /home/ark/.playos_stage /roms/.playos_stage
    STAGE_DIR="$sb/.playos_stage"; mkdir -p "$STAGE_DIR"
    echo "[stage] using $STAGE_DIR (free: /home/ark=$(avail_mb /home/ark)MB /roms=$(avail_mb /roms)MB)"

    # --- ดาวน์โหลดแพ็กเกจ (ครบก่อนค่อยแตะระบบ) ---
    if [ "$NEED_P401" = "1" ]; then
        if ! get_package "$URL_P401" zip401 "${P401_NAMES[@]}"; then
            say "FAILED: 4.0.1 package not found on server - nothing was changed."
            fail_exit
        fi
    fi
    if [ "$NEED_P402" = "1" ]; then
        if ! get_package "$URL_P402" zip402 "${P402_NAMES[@]}"; then
            say "FAILED: 4.0.2 package not found on server - nothing was changed."
            fail_exit
        fi
    fi
    if [ "$NEED_P403" = "1" ]; then
        if ! get_package "$URL_P403" zip403 "${P403_NAMES[@]}"; then
            say "FAILED: 4.0.3 package not found on server - nothing was changed."
            fail_exit
        fi
    fi
    if [ "$NEED_P404" = "1" ]; then
        if ! get_package "$URL_P404" zip404 "${P404_NAMES[@]}"; then
            say "FAILED: 4.0.4 package not found on server - nothing was changed."
            fail_exit
        fi
    fi
    if [ "$NEED_P41" = "1" ]; then
        if ! get_package "$URL_P41" zip41 "${P41_NAMES[@]}"; then
            say "FAILED: 4.1 package not found on server - nothing was changed."
            fail_exit
        fi
    fi
    if [ "$NEED_P42" = "1" ]; then
        if ! get_package "$URL_P42" zip42 "${P42_NAMES[@]}"; then
            say "FAILED: 4.2 package not found on server - nothing was changed."
            fail_exit
        fi
    fi
    if [ "$NEED_P421" = "1" ]; then
        if ! get_package "$URL_P421" zip421 "${P421_NAMES[@]}"; then
            say "FAILED: 4.2.1 package not found on server - nothing was changed."
            fail_exit
        fi
    fi
    if [ "$NEED_P422" = "1" ]; then
        if ! get_package "$URL_P422" zip422 "${P422_NAMES[@]}"; then
            say "FAILED: 4.2.2 package not found on server - nothing was changed."
            fail_exit
        fi
    fi
    if [ "$NEED_P45" = "1" ]; then
        if ! get_package "$FINAL_URL" zipfinal "${FINAL_NAMES[@]}"; then
            say "FAILED: 4.5 package not found on server - nothing was changed."
            fail_exit
        fi
    fi
    local zips451=() n451
    if [ "$NEED_P451" = "1" ]; then
        for n451 in "${P451_NAMES[@]}"; do
            if ! fetch_pkg "$URL_P451" "$n451" optional; then
                say "FAILED: $n451.zip not found on server - nothing was changed."
                fail_exit
            fi
            zips451+=("$STAGE_DIR/$n451.zip")
        done
    fi

    local zip452=""
    if [ "$NEED_P452" = "1" ]; then
        if ! get_package "$URL_P452" zip452 "${P452_NAMES[@]}"; then
            say "FAILED: 4.5.2 package not found on server - nothing was changed."
            fail_exit
        fi
    fi

    say "Verifying packages... 46%"
    for z in $zip401 $zip402 $zip403 $zip404 $zip41 $zip42 $zip421 $zip422 $zipfinal "${zips451[@]}" $zip452; do
        if ! unzip -tq "$z" >/dev/null 2>&1; then
            say "Update package is not a valid zip - nothing was changed."
            fail_exit
        fi
        zip_mb=$(( zip_mb + $(stat -c %s "$z") / 1048576 + 1 ))
        un_mb=$(( un_mb + $(unzip -l "$z" | tail -n 1 | awk '{print $1}') / 1048576 + 1 ))
    done

    # --- เช็กพื้นที่ว่างก่อนแตะอะไร ---
    need_stage=$(( un_mb + 25 ))                    # zip โหลดเสร็จแล้ว (กินที่ไปแล้ว) -> เหลือต้องการที่สำหรับไฟล์ที่แตก
    need_root=$(( un_mb + 15 ))                     # ไฟล์ที่ลงระบบ
    need_boot=12
    if [ "$(fs_id /)" = "$(fs_id "$STAGE_DIR")" ]; then need_stage=$(( need_stage + need_root )); fi
    echo "[space] zip=${zip_mb}MB unpacked=${un_mb}MB | need stage>=${need_stage}MB root>=${need_root}MB boot>=${need_boot}MB | free stage=$(avail_mb "$STAGE_DIR")MB root=$(avail_mb /)MB boot=$(avail_mb /boot)MB"
    if [ "$(avail_mb "$STAGE_DIR")" -lt "$need_stage" ] 2>/dev/null; then
        say "Not enough free space (need ${need_stage} MB, free $(avail_mb "$STAGE_DIR") MB) - nothing was changed."
        fail_exit
    fi

    # --- แตกแพ็กเกจใน stage ---
    say "Unpacking packages... 50%"
    local root401="" root402="" root403="" root404="" root41="" root42="" root421="" root422="" rootfinal="" root452="" pkg_has_otg=0
    if [ -n "$zip401" ]; then
        if ! unpack_pkg "$zip401" "$STAGE_DIR/p401"; then say "Failed to unpack 4.0.1 package - nothing was changed."; fail_exit; fi
        root401="$PKG_ROOT"; roots+=("$root401")
        [ -f "$root401/opt/system/Advanced/OTG_fix.sh" ] && pkg_has_otg=1
    fi
    if [ -n "$zip402" ]; then
        if ! unpack_pkg "$zip402" "$STAGE_DIR/p402"; then say "Failed to unpack 4.0.2 package - nothing was changed."; fail_exit; fi
        root402="$PKG_ROOT"; roots+=("$root402")
    fi
    if [ -n "$zip403" ]; then
        if ! unpack_pkg "$zip403" "$STAGE_DIR/p403"; then say "Failed to unpack 4.0.3 package - nothing was changed."; fail_exit; fi
        root403="$PKG_ROOT"; roots+=("$root403")
    fi
    if [ -n "$zip404" ]; then
        if ! unpack_pkg "$zip404" "$STAGE_DIR/p404"; then say "Failed to unpack 4.0.4 package - nothing was changed."; fail_exit; fi
        root404="$PKG_ROOT"; roots+=("$root404")
    fi
    if [ -n "$zip41" ]; then
        if ! unpack_pkg "$zip41" "$STAGE_DIR/p41"; then say "Failed to unpack 4.1 package - nothing was changed."; fail_exit; fi
        root41="$PKG_ROOT"; roots+=("$root41")
    fi
    if [ -n "$zip42" ]; then
        if ! unpack_pkg "$zip42" "$STAGE_DIR/p42"; then say "Failed to unpack 4.2 package - nothing was changed."; fail_exit; fi
        root42="$PKG_ROOT"; roots+=("$root42")
    fi
    if [ -n "$zip421" ]; then
        if ! unpack_pkg "$zip421" "$STAGE_DIR/p421"; then say "Failed to unpack 4.2.1 package - nothing was changed."; fail_exit; fi
        root421="$PKG_ROOT"; roots+=("$root421")
    fi
    if [ -n "$zip422" ]; then
        if ! unpack_pkg "$zip422" "$STAGE_DIR/p422"; then say "Failed to unpack 4.2.2 package - nothing was changed."; fail_exit; fi
        root422="$PKG_ROOT"; roots+=("$root422")
    fi
    if [ -n "$zipfinal" ]; then
        if ! unpack_pkg "$zipfinal" "$STAGE_DIR/pfinal"; then say "Failed to unpack 4.5 package - nothing was changed."; fail_exit; fi
        rootfinal="$PKG_ROOT"; roots+=("$rootfinal")  # ชุดสุดท้ายใส่ทีหลังสุด -> ทับชุดก่อนหน้า
    fi

    # --- PPSSPP: แตกลง opt/ โดยคงโฟลเดอร์ชั้นนอกไว้ (ห้ามใช้ unpack_pkg) ---
    if [ "$NEED_P451" = "1" ]; then
        mkdir -p "$STAGE_DIR/p451/opt"
        for z in "${zips451[@]}"; do
            if ! unzip -q -o "$z" -d "$STAGE_DIR/p451/opt"; then say "Failed to unpack PPSSPP - nothing was changed."; fail_exit; fi
            rm -f "$z"
        done
        roots+=("$STAGE_DIR/p451")
    fi

    # --- 4.5.2 ใส่ท้ายสุด -> ทับทุกชุด ---
    if [ -n "$zip452" ]; then
        if ! unpack_pkg "$zip452" "$STAGE_DIR/p452"; then say "Failed to unpack 4.5.2 package - nothing was changed."; fail_exit; fi
        root452="$PKG_ROOT"; roots+=("$root452")
        local uf                                   # ข้อมูลผู้ใช้ของ YouTube ที่มีอยู่แล้ว: ไม่ทับ
        for uf in settings.json resume.json cast.json; do
            [ -f "/opt/ytc/config/$uf" ] && rm -f "$root452/opt/ytc/config/$uf"
        done
        rm -f "$root452/opt/ytc/log.txt"
    fi

    # --- opt/apps และ oldbits-hub: ชุด 4.5 ต้องมี opt/apps จริงก่อนจะยอมลบของเดิม ---
    if [ "$NEED_P45" = "1" ] && [ -z "$(find "$rootfinal/opt/apps" -type f 2>/dev/null | head -n 1)" ]; then
        say "4.5 package has no opt/apps - nothing was changed."
        fail_exit
    fi
    local wd
    for root in "${roots[@]}"; do
        rm -rf "$root/opt/oldbits-hub"
        [ "$NEED_P45" != "1" ] || [ "$root" = "$rootfinal" ] || [ "$root" = "$root452" ] || rm -rf "$root/opt/apps"     # apps เอาจาก 4.5 / 4.5.2 เท่านั้น
    done

    # --- ตัดไฟล์ซ้ำ: ไฟล์ที่ชุดหลังมีอยู่แล้ว ชุดก่อนไม่ต้องลง (เหลือแค่เวอร์ชันสุดท้ายของแต่ละไฟล์) ---
    local -A seen=()
    local ri sf srel
    for (( ri=${#roots[@]}-1; ri>=0; ri-- )); do
        root="${roots[$ri]}"
        while IFS= read -r -d '' sf; do
            srel="${sf#"$root"/}"
            if [ -n "${seen[$srel]+x}" ]; then rm -f "$sf"; else seen[$srel]=1; fi
        done < <(find "$root" -type f -print0)
    done
    unset seen

    # --- พื้นที่ที่ระบบต้องใช้จริง = ขนาดไฟล์ใหม่ที่เพิ่มขึ้นจากของเดิม (ไฟล์ที่ทับของเดิมนับเฉพาะส่วนต่าง) ---
    local net_b=0 nsz osz nfiles=0
    for root in "${roots[@]}"; do
        while IFS= read -r -d '' sf; do
            srel="${sf#"$root"/}"
            case "$srel" in roms/*|boot/*) continue ;; esac
            nsz=$(stat -c %s "$sf" 2>/dev/null || echo 0)
            osz=0; [ -f "/$srel" ] && osz=$(stat -c %s "/$srel" 2>/dev/null || echo 0)
            [ "$nsz" -gt "$osz" ] && net_b=$(( net_b + nsz - osz ))
            nfiles=$(( nfiles + 1 ))
        done < <(find "$root" -type f -print0)
    done
    need_root=$(( net_b / 1048576 + nfiles * 4096 / 1048576 + 25 ))      # + ปัดเศษบล็อกของไฟล์เล็กๆ
    echo "[space] net growth on system=$(( net_b / 1048576 ))MB files=${nfiles} need root>=${need_root}MB free root=$(avail_mb /)MB"; df -Pi / 2>/dev/null | tail -n 1
    if [ "$(avail_mb /)" -lt "$need_root" ] 2>/dev/null; then
        say "Freeing up system space... 52%"
        reclaim_space
    fi
    if [ "$(avail_mb /)" -lt "$need_root" ] 2>/dev/null; then
        say "Not enough free space on system (need ${need_root} MB, free $(avail_mb /) MB) - nothing was changed."
        fail_exit
    fi

    for root in "${roots[@]}"; do
        if [ -n "$(find "$root/boot" -type f 2>/dev/null | head -n 1)" ]; then
            if ! { touch /boot/.playos_w 2>/dev/null && rm -f /boot/.playos_w; }; then
                say "Boot partition is not writable - nothing was changed."
                fail_exit
            fi
            if [ "$(avail_mb /boot)" -lt "$need_boot" ] 2>/dev/null; then
                say "Not enough free space on boot partition - nothing was changed."
                fail_exit
            fi
        fi
    done

    # --- สำรองของเดิม แล้วคัดลอก (ทุกแพ็กเกจ แล้วค่อยทำขั้นตอนหลังติดตั้ง) ---
    # สำรองของเดิมเป็นไฟล์ .tar เดียว (เก็บสิทธิ์ไฟล์ไว้ในตัว ใช้ได้แม้การ์ดเป็น exFAT/FAT) ไปไว้ที่ดิสก์ที่ว่างกว่า (มัก = SD /roms)
    local bk_b=0 bk_mb bk_n=0 need_bk bkb="/home/ark" BK_LIST="$STAGE_DIR/backup.list"
    : > "$BK_LIST"
    for root in "${roots[@]}"; do
        while IFS= read -r -d '' f; do
            rel="${f#"$root"/}"
            case "$rel" in roms/*|opt/apps/*|opt/oldbits-hub/*) continue ;; esac   # 2 โฟลเดอร์นี้สำรองทั้งโฟลเดอร์ด้านล่าง
            if [ -f "/$rel" ]; then
                bk_b=$(( bk_b + $(stat -c %s "/$rel" 2>/dev/null || echo 0) )); bk_n=$(( bk_n + 1 ))
                printf '%s\0' "$rel" >> "$BK_LIST"
            fi
        done < <(find "$root" -type f -print0)
    done
    for wd in "${WIPE_DIRS[@]}"; do
        [ -e "/$wd" ] || continue
        printf '%s\0' "$wd" >> "$BK_LIST"
        bk_b=$(( bk_b + $(du -sb "/$wd" 2>/dev/null | cut -f1) )); bk_n=$(( bk_n + $(find "/$wd" ! -type d | wc -l) + 1 ))
    done
    if [ "$NEED_P401" = "1" ] && [ -f "$ES_CFG" ]; then
        printf '%s\0' "${ES_CFG#/}" >> "$BK_LIST"; bk_n=$(( bk_n + 1 )); bk_b=$(( bk_b + $(stat -c %s "$ES_CFG" 2>/dev/null || echo 0) ))
    fi
    if [ -d /roms ] && touch /roms/.playos_w 2>/dev/null; then
        rm -f /roms/.playos_w
        [ "$(avail_mb /roms)" -gt "$(avail_mb /home/ark)" ] 2>/dev/null && bkb="/roms"
    fi
    BACKUP_TAR="$bkb/.playos_backup_270127.tar"
    bk_mb=$(( bk_b / 1048576 + bk_n / 1000 + 2 ))
    need_bk=$(( bk_mb + 10 ))
    if [ "$(fs_id /)" = "$(fs_id "$bkb")" ]; then need_bk=$(( need_bk + need_root )); fi
    echo "[space] backup=${bk_mb}MB (${bk_n} files) need>=${need_bk}MB free on $bkb=$(avail_mb "$bkb")MB"
    if [ "$(avail_mb "$bkb")" -lt "$need_bk" ] 2>/dev/null; then
        rm -rf /home/ark/.playos_backup_* /roms/.playos_backup_* 2>/dev/null; sync      # ลบสำรองของรอบก่อนๆ แล้วเช็กใหม่
        [ -d /roms ] && [ "$(avail_mb /roms)" -gt "$(avail_mb "$bkb")" ] 2>/dev/null && touch /roms/.playos_w 2>/dev/null && { rm -f /roms/.playos_w; bkb="/roms"; BACKUP_TAR="$bkb/.playos_backup_270127.tar"; }
    fi
    if [ "$(avail_mb "$bkb")" -lt "$need_bk" ] 2>/dev/null; then
        say "Not enough free space for backup (need ${need_bk} MB, free $(avail_mb "$bkb") MB) - nothing was changed."
        fail_exit
    fi

    say "Backing up current files... 56%"
    rm -f "$BACKUP_TAR"
    if [ "$bk_n" -gt 0 ]; then
        if ! tar -C / -cpf "$BACKUP_TAR" --null -T "$BK_LIST"; then
            rm -f "$BACKUP_TAR"
            say "Backup failed - nothing was changed."
            fail_exit
        fi
    fi
    echo "[backup] ${bk_n} file(s) -> $BACKUP_TAR ($(du -m "$BACKUP_TAR" 2>/dev/null | cut -f1)MB)"

    say "Removing old apps... 60%"
    for wd in "${WIPE_DIRS[@]}"; do
        if ! rm -rf "/$wd"; then
            [ -f "$BACKUP_TAR" ] && tar -C / -xpf "$BACKUP_TAR"
            say "Cannot remove /$wd - update canceled. Previous files restored."
            fail_exit
        fi
        echo "[wipe] /$wd removed"
    done

    say "Installing update files... 62%"
    CREATED_LIST="$STAGE_DIR/created.list"; : > "$CREATED_LIST"; : > "$CREATED_LIST.dirs"
    COPY_FAIL=0
    for root in "${roots[@]}"; do
        copy_tree "$root"
        [ "$COPY_FAIL" = "1" ] && break
    done
    if [ "$COPY_FAIL" = "1" ]; then
        say "Install failed: ${COPY_ERR:-unknown error} - restoring previous files..."
        local cl="$CREATED_LIST" d
        CREATED_LIST=""
        while IFS= read -r -d '' d; do rm -f "$d"; done < "$cl"   # ลบไฟล์ใหม่ที่เพิ่งใส่
        if [ -f "$cl.dirs" ]; then                                  # ลบโฟลเดอร์ใหม่ที่ว่างเปล่า (ลูกก่อนพ่อ)
            sort -rz "$cl.dirs" | while IFS= read -r -d '' d; do rmdir "$d" 2>/dev/null; done
        fi
        for wd in "${WIPE_DIRS[@]}"; do rm -rf "/$wd"; done
        [ -f "$BACKUP_TAR" ] && tar -C / -xpf "$BACKUP_TAR"        # คืนของเดิม (ต้องทำหลังลบไฟล์ใหม่)
        echo "[rollback] removed $(tr -cd '\0' < "$cl" | wc -c) new file(s)"
        say "Update canceled (${COPY_ERR:-unknown error}). Previous files restored."
        fail_exit
    fi
    CREATED_LIST=""
    [ -d "$rootfinal/roms/apps" ] && mkdir -p /roms/apps     # โฟลเดอร์ว่างในแพ็กเกจ copy_tree ไม่สร้างให้

    # --- สิทธิ์การรัน + เจ้าของไฟล์ ---
    say "Setting permissions... 80%"
    for root in "${roots[@]}"; do
        while IFS= read -r -d '' f; do
            rel="${f#"$root"/}"
            case "$rel" in
                usr/local/bin/*)  chmod 755 "/$rel"; chown ark:ark "/$rel" ;;
                home/ark/*)       chown ark:ark "/$rel" ;;
                opt/*)            chown ark:ark "/$rel" ;;
            esac
        done < <(find "$root" -type f -print0)
    done
    # 4.0.2: gamestore
    if [ -d /opt/gamestore ]; then
        chmod 755 /opt/gamestore/gamestore 2>/dev/null
        chown -R ark:ark /opt/gamestore
    fi
    # 4.0.4: ไฟล์รันได้ในแพ็กเกจเป็นสิทธิ์ 644 ต้องเติมสิทธิ์รันเอง
    for z in /opt/linapple/linapple /opt/mupen64plus/mupen64plus /opt/scummvm/scummvm /opt/solarus/solarus-run; do
        [ -f "$z" ] && chmod 755 "$z"
    done
    # 4.5.1 (RG): PPSSPP ต้องมีสิทธิ์รัน
    for z in /opt/ppsspp/PPSSPPSDL /opt/ppsspp-2021/PPSSPPSDL; do
        [ -f "$z" ] && chmod 755 "$z"
    done
    # 4.5.2: YouTube (ytc)
    if [ -d /opt/ytc ]; then
        chmod 755 /opt/ytc/ytc.aarch64 2>/dev/null
        chown -R ark:ark /opt/ytc
    fi
    # 4.1 ขึ้นไป: DraStic (ไฟล์รันได้) + เจ้าของไฟล์
    for z in /opt/drastic/drastic /opt/drastic/drastic.nearest /opt/drastic/drastic.bilinear /opt/drastic/drastic_hotkeys; do
        [ -f "$z" ] && chmod 755 "$z"
    done
    [ -d /opt/drastic ] && chown -R ark:ark /opt/drastic
    # 4.0.3: /opt/apps (สคริปต์แอปต้องรันได้ เช่น PortMaster.sh ในแพ็กเกจเป็น 644)
    if [ -d /opt/apps ]; then
        chmod 755 /opt/apps/*.sh 2>/dev/null
        chown -R ark:ark /opt/apps
    fi

    # ---- ขั้นตอนหลังติดตั้งของชุด 4.0.1 (เฉพาะเครื่องที่ได้ชุดนี้) ----
    if [ "$NEED_P401" = "1" ]; then
        chmod +x /opt/gzdoom/gzdoom /opt/dsperate/dsperate /opt/yabasanshiro/yabasanshiro-pirry 2>/dev/null
        [ -d /opt/gzdoom ] && chown -R ark:ark /opt/gzdoom
        [ -d /opt/dsperate ] && chown -R ark:ark /opt/dsperate
        [ -f /opt/yabasanshiro/yabasanshiro-pirry ] && chown ark:ark /opt/yabasanshiro/yabasanshiro-pirry

        # เครื่องมือ OTG_fix.sh (ไม่รันอัตโนมัติ) -- ใช้ตัวในแพ็กเกจถ้ามี ไม่งั้นใช้ตัวที่ฝังไว้
        if [ "$pkg_has_otg" = "0" ]; then write_otg_fix; fi
        chmod 755 "$OTG_DEST" 2>/dev/null; chown ark:ark "$OTG_DEST" 2>/dev/null

        # es_systems.cfg: เพิ่ม dsperate ต่อจาก drastic + แก้กรณีซ้อนผิดโครงสร้าง
        say "Updating system configuration... 86%"
        if [ -f "$ES_CFG" ]; then
            sed -i -E '/^[[:space:]]*<emulator name="drastic">/{N;N;/name="dsperate"/!s/^([[:space:]]*)(<emulator name="drastic">\n[[:space:]]*<\/emulator>)\n/\1\2\n\1<emulator name="dsperate">\n\1<\/emulator>\n/}' "$ES_CFG"
            sed -i '/<emulator name="drastic">/{N;N;N;s#^\([[:space:]]*\)<emulator name="drastic">\n[[:space:]]*<emulator name="dsperate">\n[[:space:]]*</emulator>\n[[:space:]]*</emulator>#\1<emulator name="drastic">\n\1</emulator>\n\1<emulator name="dsperate">\n\1</emulator>#;}' "$ES_CFG"
            echo "[es_systems] dsperate entries: $(grep -c '<emulator name="dsperate">' "$ES_CFG")"
        else
            echo "[es_systems] $ES_CFG not found - skipped"
        fi

        say "Refreshing services... 90%"
        systemctl daemon-reload 2>&1
        systemctl enable --now night-filter.timer 2>&1
        depmod -a 2>&1
    fi

    # ---- ขั้นตอนหลังติดตั้งของ 4.2.2 (RG): แพตช์ control.txt ของ PortMaster ----
    if [ "$NEED_P422" = "1" ]; then
        say "Fixing PortMaster... 92%"
        patch_pm_sdl
    fi

    # --- ประทับเวอร์ชัน (ท้ายสุด) : คงรูปแบบเดิม เช่น "4.0(X)" -> "4.0.2(X)" ---
    say "Finishing... 96%"
    local newver
    newver=$(echo "$CURRENT_VERSION_RAW" | sed -E "s/^4\.[0-9]+(\.[0-9]+)?/$NEW_BASE_VERSION/")
    cat > "$INFO_FILE" <<EOT
VERSION="$newver"
BUILD="$NEW_BUILD"
EOT
    rm -rf "$STAGE_DIR"
    say "Update completed! (PLAY OS v$newver) Restarting... 100%"
    sleep 3
    exit 187
}

run_update
