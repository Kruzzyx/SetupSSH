#!/bin/bash
# Kruzzy console

# Mode panel (jalankan di VPS): bash kruzz.sh panel
if [ "$1" = panel ]; then
  cd /var/www/pterodactyl || exit 1
  python3 - <<'PY' || exit 1
import re, shutil, os, pathlib

def simpan(p, s):
    bak = '/root/' + os.path.basename(p) + '.asli.bak'
    if not os.path.exists(bak): shutil.copy(p, bak)
    open(p, 'w').write(s)

# 1. Filter pesan console
p = 'resources/scripts/components/server/console/Console.tsx'
s = open(p).read()
if 'const kz = ' in s:
    print('Filter sudah dipasang')
else:
    mark, call = 'const TERMINAL_PRELUDE', 'line.replace(/(?:'
    if mark not in s or call not in s: raise SystemExit('GAGAL: kode beda, file tidak diubah')
    kz = r"""const kz = (line: string): string => {
    const t = line.replace(/\u001b\[[0-9;]*m/g, '').trim();
    const hide = ['/home/container$', 'for line in $vars', 'Pulling from ', 'Status: ', 'Digest: '];
    if (hide.some((h) => t.includes(h)) || /^v\d+\.\d+\.\d+$/.test(t)) return '';
    return [
        ['[Pterodactyl Daemon]:', '[Kruzzy Daemon]:'],
        ['container@pterodactyl', 'kruzzy@panel'],
        ['Updating process configuration files...', 'Siapin konfigurasi...'],
        ['Ensuring file permissions are set correctly, this could take a few seconds...', 'Cek izin file...'],
        ['Pulling Docker container image, this could take a few minutes to complete...', 'Siapin image...'],
        ['Finished pulling Docker container image', 'Image siap'],
    ].reduce((out, [a, b]) => out.split(a).join(b), line);
};

"""
    s = s.replace(call, 'kz(line).replace(/(?:')
    s = s.replace('container@pterodactyl~', 'kruzzy@panel~')
    s = s.replace(mark, kz + mark, 1)
    simpan(p, s)
    print('Filter OK')

# 2. Tampilan offline
files = [str(f) for f in pathlib.Path('resources/scripts').rglob('*.ts*') if 'Pencet Start' in f.read_text()]
call = re.compile(r'^(\s*)([\w.?]+)\.(?:writeln|write)\(.*\);\s*$')
if len(files) != 1:
    print('Offline dilewati: teks "Pencet Start" ketemu di', len(files), 'file')
    raise SystemExit(0)
f = files[0]
s = open(f).read()
if 'KRUZZY EGG' in s:
    print('Offline sudah dipasang')
    raise SystemExit(0)
lines = s.split('\n')
hit = [i for i, l in enumerate(lines) if 'Pencet Start' in l]
m = call.match(lines[hit[0]])
if len(hit) != 1 or not m:
    print('Offline dilewati: format baris beda di', f)
    raise SystemExit(0)
pad, term = m.group(1), m.group(2)
block = r"""[
    '\x1b[1;36m╭─ ⚡ KRUZZY EGG ─────\x1b[0m',
    ...[
        ['OS', 'Debian GNU/Linux 13 (trixie)'],
        ['CPU', 'AMD EPYC 9754'],
        ['Core', '1'],
        ['RAM', 'Unlimited'],
        ['Node', 'v24.24.0'],
        ['Status', '\x1b[1;31m● OFFLINE\x1b[0m'],
    ].map(([k, v]) => `\x1b[1;36m│\x1b[0m ${k.padEnd(7)} ${v}`),
    '\x1b[1;36m╰─────────────────────\x1b[0m',
    '',
    '🚀 Pencet \x1b[1;32mStart\x1b[0m buat nyalain server',
].forEach((row) => TERM.writeln(row));""".replace('TERM', term)
out = []
for i, l in enumerate(lines):
    if i == hit[0]:
        out += [pad + b for b in block.split('\n')]
    elif not ('SERVER OFFLINE' in l and call.match(l)):
        out.append(l)
simpan(f, '\n'.join(out))
print('Offline OK')
PY
  export NODE_OPTIONS=--openssl-legacy-provider
  yarn build:production
  exit
fi
cd "${KDIR:-/home/container}" || exit 1
C='\e[1;36m'; G='\e[1;32m'; R='\e[1;31m'; Y='\e[1;33m'; N='\e[0m'
LOG=.kruzzy.log
trap ':' INT
export FORCE_COLOR=1 npm_config_color=always
printf '\e[2J\e[3J\e[H'

row() { printf "${C}│${N} %-7s %s\n" "$1" "$2"; }

printf '\e[1;36m%s\n' '█   █ ████  █   █ █████ █████ █   █' '█  █  █   █ █   █    █     █   █ █ ' '███   ████  █   █   █     █     █  ' '█  █  █  █  █   █  █     █      █  ' '█   █ █   █  ███  █████ █████   █  '
printf '\e[1;35m%s\n' '█████  ████  ████' '█     █     █    ' '████  █  ██ █  ██' '█     █   █ █   █' '█████  ███   ███ '
printf '\e[0m\n'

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
${CMD_RUN:-npm start} 2>&1 | tee -i "$LOG"
rc=${PIPESTATUS[0]}
case $rc in
  0|130) echo "Server berhenti." ;;
  *) gagal CRASH "$rc" ;;
esac
