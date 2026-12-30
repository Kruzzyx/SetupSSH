#!/bin/bash
# Kruzzy console

# Mode panel (jalankan di VPS): bash kruzz.sh panel
if [ "$1" = panel ]; then
cd "${PANEL:-/var/www/pterodactyl}" || exit 1
python3 - <<'PY' || exit 1
import re, shutil
p = 'resources/scripts/components/server/console/Console.tsx'
s = open(p).read()
new = {
 'STATUS': "(state: string) => { if (state === 'starting') (terminal as any).kzErr = false; },",
 'CONSOLE_OUTPUT': "(line: string) => { if (line.includes('Kruzzy EGG — ERROR')) (terminal as any).kzErr = true; if (kz(line) !== '' && !line.includes('Daemon]:')) handleConsoleOutput(line); },",
}
for k, v in new.items():
    s, n = re.subn(r'(?m)^(\s*\[SocketEvent\.%s\]:).*,[ \t]*$' % k, lambda m: m.group(1) + ' ' + v, s)
    if n != 1: raise SystemExit('GAGAL di ' + k + ', file tidak diubah')
if 'kzStatus' not in s:
    mark = '\n    return (\n'
    if s.count(mark) != 1: raise SystemExit('GAGAL: kode beda, file tidak diubah')
    hook = """
    const kzStatus = ServerContext.useStoreState((state) => state.status.value);

    useEffect(() => {
        if (connected && kzStatus === 'offline' && !(terminal as any).kzErr) {
            handlePowerChangeEvent('offline');
        }
    }, [connected, kzStatus]);
"""
    s = s.replace(mark, hook + mark)
shutil.copy(p, '/root/Console.tsx.v6.bak' if not __import__('os').environ.get('SKIP_BUILD') else p + '.bak')
open(p, 'w').write(s)
print('OK')
PY
[ -n "$SKIP_BUILD" ] || NODE_OPTIONS=--openssl-legacy-provider yarn build:production
exit
fi

# Mode egg
cd "${KDIR:-/home/container}" || exit 1
C='\e[1;36m'; G='\e[1;32m'; R='\e[1;31m'; Y='\e[1;33m'; N='\e[0m'
LOG=/tmp/kruzzy.log
trap ':' INT
export FORCE_COLOR=1 npm_config_color=always

banner() {
printf '\e[2J\e[3J\e[H'
printf '\e[1;36m%s\n' '█   █ ████  █   █ █████ █████ █   █' '█  █  █   █ █   █    █     █   █ █ ' '███   ████  █   █   █     █     █  ' '█  █  █  █  █   █  █     █      █  ' '█   █ █   █  ███  █████ █████   █  '
printf '\e[1;35m%s\n' '█████  ████  ████' '█     █     █    ' '████  █  ██ █  ██' '█     █   █ █   █' '█████  ███   ███ '
printf '\e[0m\n'
}

row() { printf "${C}│${N} %-7s %s\n" "$1" "$2"; }

banner
printf "${C}╭─ ⚡ KRUZZY EGG ─────${N}\n"
row OS "$(. /etc/os-release; echo "$PRETTY_NAME")"
row Kernel "$(uname -r)"
row CPU "$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | xargs)"
row Core "$(nproc)"
ram="${SERVER_MEMORY:-?} MB"; [ "$SERVER_MEMORY" = 0 ] && ram=Unlimited
row RAM "$ram"
row Disk "$(du -sh . 2>/dev/null | cut -f1) terpakai"
row Alamat "${SERVER_IP:-?}:${SERVER_PORT:-?}"
row Node "$(node -v 2>/dev/null)"
printf "${C}╰─────────────────────${N}\n\n"

gagal() {  # $1=judul $2=exit code
  sed -i 's/\x1b\[[0-9;]*m//g' "$LOG"
  local err loc f= l= s m
  err=$(grep -m1 -E '^([A-Za-z]*Error\b|npm (ERR!|error) code)' "$LOG")
  if grep -q EJSONPARSE "$LOG"; then
    f=package.json
    l=$(grep -m1 -oE 'line [0-9]+' "$LOG" | grep -oE '[0-9]+')
  else
    loc=$(grep -v node_modules "$LOG" | grep -m1 -oE "$PWD/[^ :()]+:[0-9]+")
    [ -n "$loc" ] && { f=${loc%:*}; f=${f#$PWD/}; l=${loc##*:}; }
  fi
  if   grep -q EJSONPARSE "$LOG"; then s="Format JSON salah. Cek koma, kutip, atau kurung di baris ${l:-itu} dan baris sebelumnya."
  elif grep -q ERESOLVE "$LOG"; then s="Versi package bentrok. Isi NPM Flags: --legacy-peer-deps"
  elif grep -q E404 "$LOG"; then s="Nama atau versi package salah. Cek package.json."
  elif grep -qE 'Cannot find (module|package)' "$LOG"; then
    m=$(grep -m1 -oE "Cannot find (module|package) '[^']+'" "$LOG" | cut -d"'" -f2)
    s="Module '$m' tidak ketemu. Kalau package: npm install $m. Kalau file: cek path-nya."
  elif grep -q 'is not defined' "$LOG"; then
    m=$(grep -m1 -oE '[^ ]+ is not defined' "$LOG" | cut -d' ' -f1)
    s="'$m' belum didefinisikan. Hapus kalau salah ketik, atau deklarasikan/require dulu."
  elif grep -q 'Cannot read properties' "$LOG"; then s="Data masih kosong (undefined/null). Cek variabelnya sebelum dipakai."
  elif grep -q SyntaxError "$LOG"; then s="Salah ketik. Cek kurung, koma, atau kutip di sekitar baris itu."
  elif grep -q EADDRINUSE "$LOG"; then s="Port sudah dipakai. Pakai SERVER_PORT."
  elif grep -qE 'heap out of memory' "$LOG" || [ "$2" = 137 ]; then s="RAM kurang."
  else s="Baca pesan error di bawah."; fi

  banner
  printf "${R}⚡ Kruzzy EGG — ERROR${N} (%s, exit %s)\n\n" "$1" "$2"
  printf "${C}Nama file  :${N} %s\n" "${f:-tidak terdeteksi}"
  printf "${C}Error      :${N} %s\n" "${err:-lihat log}"
  printf "${Y}Keterangan :${N} %s\n" "$s"
  if [ -n "$f" ] && [ -f "$f" ] && [ -n "$l" ]; then
    printf "\n${C}Tempat error:${N} %s, line %s\n" "$f" "$l"
    awk -v l="$l" 'NR>=l-2 && NR<=l+2 {printf "%s%4d | %s\033[0m\n", (NR==l?"\033[1;31m>":" "), NR, $0}' "$f"
  else
    echo; tail -n 8 "$LOG"
  fi
  printf "\nLog lengkap: %s\n" "$LOG"
  exit "$2"
}

bar() {  # $1=persen $2=detik
  local i b=
  for ((i=10; i<=100; i+=10)); do [ "$i" -le "$1" ] && b+='▰' || b+='▱'; done
  printf "${G}%s${N} %3d%% · %ss\n" "$b" "$1" "$2"
}

cek_json() {
  [ -f package.json ] || return 0
  local e
  e=$(node -e 'try{JSON.parse(require("fs").readFileSync("package.json","utf8"))}catch(x){console.log(x.message);process.exit(1)}') && return 0
  printf 'npm error code EJSONPARSE\n%s\n' "$e" > "$LOG"
  gagal "Cek package.json" 1
}

pasang() {
  if [ -d .git ] && [ "$AUTO_UPDATE" = 1 ]; then git pull || return; fi
  if [ -n "$UNNODE_PACKAGES" ]; then npm uninstall $UNNODE_PACKAGES || return; fi
  if [ -n "$NODE_PACKAGES" ]; then npm install $NODE_PACKAGES $NPM_FLAGS || return; fi
  if [ -f package.json ]; then npm install $NPM_FLAGS || return; fi
}

printf -- "- ${C}[1/4]${N} Cek package.json\n"
cek_json
printf -- "- ${C}[2/4]${N} Install module\n"
bar 0 0
t=$SECONDS p=0
pasang >"$LOG" 2>&1 &
pid=$!
trap 'kill $pid 2>/dev/null' INT
while kill -0 $pid 2>/dev/null; do
  sleep 1
  p=$(( p + (95 - p) / 8 + 1 )); [ $p -gt 95 ] && p=95
  printf '\e[1A\e[2K'; bar $p $((SECONDS-t))
done
wait $pid; rc=$?
trap ':' INT
[ "$rc" = 0 ] || gagal "Install module" "$rc"
printf "\e[1A\e[2K- ${C}[3/4]${N} Module terpasang %ss\n" $((SECONDS-t))
printf -- "- ${C}[4/4]${N} ${G}Server running${N}\n"
bar 100 $SECONDS
${CMD_RUN:-npm start} 2>&1 | tee -i "$LOG"
rc=${PIPESTATUS[0]}
case $rc in
  0|130) echo "Server berhenti." ;;
  *) gagal CRASH "$rc" ;;
esac
