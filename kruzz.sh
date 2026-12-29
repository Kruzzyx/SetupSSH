#!/bin/bash
# Kruzzy console
cd "${KDIR:-/home/container}" || exit 1
C='\e[1;36m'; G='\e[1;32m'; R='\e[1;31m'; Y='\e[1;33m'; N='\e[0m'
LOG=.kruzzy.log
trap ':' INT

row() { printf "${C}│${N} %-7s %s\n" "$1" "$2"; }

printf '\e[1;36m%s\n' '█   █ ████  █   █ █████ █████ █   █' '█  █  █   █ █   █    █     █   █ █ ' '███   ████  █   █   █     █     █  ' '█  █  █  █  █   █  █     █      █  ' '█   █ █   █  ███  █████ █████   █  '
printf '\e[1;35m%s\n' '█████  ████  ████' '█     █     █    ' '████  █  ██ █  ██' '█     █   █ █   █' '█████  ███   ███ '
printf '\e[0m\n'

printf "${C}╭─ ⚡ KRUZZY EGG ─────${N}\n"
row OS "$(. /etc/os-release; echo "$PRETTY_NAME")"
row Kernel "$(uname -r)"
row CPU "$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | xargs)"
row Core "$(nproc)"
row RAM "${SERVER_MEMORY:-?} MB"
row Disk "$(du -sh . 2>/dev/null | cut -f1) terpakai"
row Alamat "${SERVER_IP:-?}:${SERVER_PORT:-?}"
row Node "$(node -v 2>/dev/null)"

# benchmark singkat
s=$(date +%s%N)
head -c 200M /dev/zero | sha256sum >/dev/null
ms=$(( ($(date +%s%N) - s) / 1000000 + 1 ))
row "B.CPU" "$(( 200000 / ms )) MB/s"
row "B.Disk" "$(LC_ALL=C dd if=/dev/zero of=.bench bs=1M count=64 conv=fdatasync 2>&1 | tail -1 | awk -F', ' '{print $NF}')"
rm -f .bench
printf "${C}╰─────────────────────${N}\n\n"

gagal() {  # $1=judul $2=exit code
  printf "\n${R}✘ %s (exit %s)${N}\n" "$1" "$2"
  err=$(grep -m1 -E '[A-Za-z]*Error\b|npm (ERR!|error) code' "$LOG")
  [ -n "$err" ] && echo "Error  $err"
  loc=$(grep -v node_modules "$LOG" | grep -m1 -oE "$PWD/[^ :()]+:[0-9]+")
  if [ -n "$loc" ]; then
    f=${loc%:*}; l=${loc##*:}
    echo "File   ${f#$PWD/} baris $l"
    awk -v l="$l" 'NR>=l-2 && NR<=l+2 {printf "%s %4d | %s\n", (NR==l?">":" "), NR, $0}' "$f"
  fi
  if   grep -q ERESOLVE "$LOG"; then s="versi package bentrok, isi NPM Flags: --legacy-peer-deps"
  elif grep -q E404 "$LOG"; then s="nama/versi package salah, cek package.json"
  elif grep -q EJSONPARSE "$LOG"; then s="package.json salah format (koma/kurung)"
  elif grep -qE 'Cannot find (module|package)' "$LOG"; then s="module belum ada, cek nama lalu npm install"
  elif grep -q EADDRINUSE "$LOG"; then s="port sudah dipakai, pakai SERVER_PORT"
  elif grep -qE 'heap out of memory' "$LOG" || [ "$2" = 137 ]; then s="RAM kurang"
  elif grep -q SyntaxError "$LOG"; then s="salah ketik, cek baris di atas"
  else s="baca pesan error di atas"; fi
  printf "${Y}Solusi %s${N}\n" "$s"
  exit "$2"
}

step() {  # $1=nama, sisanya perintah
  local nama=$1; shift
  local t=$SECONDS
  printf "${Y}➜ %s...${N}\n" "$nama"
  "$@" 2>&1 | tee -i "$LOG"
  local rc=${PIPESTATUS[0]}
  [ "$rc" = 0 ] || gagal "GAGAL: $nama" "$rc"
  printf "${G}✔ %s $((SECONDS-t))s${N}\n" "$nama"
}

[ -d .git ] && [ "$AUTO_UPDATE" = 1 ] && step "Cek update" git pull
[ -n "$UNNODE_PACKAGES" ] && step "Hapus package" npm uninstall $UNNODE_PACKAGES
[ -n "$NODE_PACKAGES" ] && step "Package tambahan" npm install $NODE_PACKAGES $NPM_FLAGS
[ -f package.json ] && step "Pasang module" npm install $NPM_FLAGS

printf "\n${G}● Server running${N}\n"
export FORCE_COLOR=0
${CMD_RUN:-npm start} 2>&1 | tee -i "$LOG"
rc=${PIPESTATUS[0]}
case $rc in
  0|130) echo "Server berhenti." ;;
  *) gagal CRASH "$rc" ;;
esac
