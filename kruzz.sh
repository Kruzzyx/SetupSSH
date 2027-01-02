#!/bin/bash
# Kruzzy console

C='\e[1;36m'; N='\e[0m'
# huruf kotak gaya Orbitron (lebar 4, tinggi 5)
declare -A FONT=(
 [A]="15 9 15 9 9" [B]="14 9 14 9 14" [C]="15 8 8 8 15" [D]="14 9 9 9 14" [E]="15 8 14 8 15" [F]="15 8 14 8 8"
 [G]="15 8 11 9 15" [H]="9 9 15 9 9" [I]="14 4 4 4 14" [J]="3 1 1 9 15" [K]="9 10 12 10 9" [L]="8 8 8 8 15"
 [M]="9 15 15 9 9" [N]="9 13 11 9 9" [O]="15 9 9 9 15" [P]="15 9 15 8 8" [Q]="15 9 9 11 15" [R]="15 9 15 10 9"
 [S]="15 8 15 1 15" [T]="15 6 6 6 6" [U]="9 9 9 9 15" [V]="9 9 9 10 4" [W]="9 9 15 15 9" [X]="9 9 6 9 9"
 [Y]="9 9 15 6 6" [Z]="15 1 6 8 15" [0]="15 11 13 9 15" [1]="6 2 2 2 7" [2]="15 1 15 8 15" [3]="15 1 7 1 15"
 [4]="9 9 15 1 1" [5]="15 8 15 1 15" [6]="15 8 15 9 15" [7]="15 1 2 4 4" [8]="15 9 15 9 15" [9]="15 9 15 1 15"
)
declare -A WARNA=(
 [merah]="255;60;60" [biru]="60;140;255" [putih]="235;235;235" [ungu]="160;90;255"
 [hijau]="60;220;130" [kuning]="255;200;40" [pink]="255;90;180" [cyan]="60;220;255"
)

cetak_baris() {  # $@=kata yang muat dalam satu baris, pakai $RGB
  local r i b c w out rows
  for r in 0 1 2 3 4; do
    out=
    for w in "$@"; do
      [ -n "$out" ] && out+='   '
      for ((i=0; i<${#w}; i++)); do
        c=${w:i:1}
        rows=(${FONT[$c]})
        for b in 8 4 2 1; do
          (( rows[r] & b )) && out+='█' || out+=' '
        done
        out+=' '
      done
    done
    printf '\e[38;2;%sm%s\e[0m\n' "$RGB" "$out"
  done
}

tulis_banner() {  # $1=teks. Kata digabung satu baris selama muat (70 kolom)
  local w lebar=0 n=0 baris=()
  for w in ${1^^}; do
    w=${w//[^A-Z0-9]/}; w=${w:0:14}
    [ -n "$w" ] || continue
    n=$(( ${#w} * 5 ))
    if [ ${#baris[@]} -gt 0 ] && [ $((lebar + 3 + n)) -gt 76 ]; then
      cetak_baris "${baris[@]}"; echo
      baris=(); lebar=0
    fi
    [ ${#baris[@]} -gt 0 ] && lebar=$((lebar + 3))
    baris+=("$w"); lebar=$((lebar + n))
  done
  [ ${#baris[@]} -gt 0 ] && cetak_baris "${baris[@]}"
}

# Ganti banner & warna (di VPS): bash kruzz.sh banner
if [ "$1" = banner ] || [ "$1" = panel ]; then
  PUB=${PUB:-${PANEL:-/var/www/pterodactyl}/public}
  read -r -p "Masukkan Teks Untuk Banner : " teks
  read -r -p "Warna (merah/biru/putih/ungu/hijau/kuning/pink/cyan) : " warna
  teks=${teks:-$(cat "$PUB/kruzz-judul.txt" 2>/dev/null)}
  teks=${teks:-KRUZZY EGG}
  teks=${teks^^}
  warna=${warna,,}
  RGB=
  [ -n "$warna" ] && RGB=${WARNA[$warna]}
  [ -n "$RGB" ] || RGB=$(cat "$PUB/kruzz-warna.txt" 2>/dev/null)
  RGB=${RGB:-${WARNA[ungu]}}
  printf '%s\n' "$teks" > "$PUB/kruzz-judul.txt"
  printf '%s\n' "$RGB" > "$PUB/kruzz-warna.txt"
  tulis_banner "$teks" > "$PUB/kruzz-banner.txt"
  chmod 644 "$PUB"/kruzz-{judul,warna,banner}.txt && echo "Banner disimpan"
  [ "$1" = banner ] && exit
fi

# Mode panel (jalankan di VPS sebagai root): bash kruzz.sh panel
if [ "$1" = panel ]; then
cd "${PANEL:-/var/www/pterodactyl}" || exit 1

cat > "${SPEC_BIN:-/usr/local/bin/kruzz-spec.py}" <<'PY'
#!/usr/bin/env python3
import json, os, subprocess, time
out = os.environ.get('SPEC_OUT', '/var/www/pterodactyl/public/kruzz-spec.json')
def cpu():
    v = list(map(int, open('/proc/stat').readline().split()[1:9]))
    return sum(v), v[3] + v[4]
def first(path, key, sep):
    return next((l.split(sep, 1)[1].strip().strip('"') for l in open(path) if l.startswith(key)), '?')
try: node = subprocess.check_output(['node', '-v'], text=True).strip()
except Exception: node = '?'
os_name = first('/etc/os-release', 'PRETTY_NAME', '=')
model = first('/proc/cpuinfo', 'model name', ':')
t0, i0 = cpu()
while True:
    time.sleep(2)
    t1, i1 = cpu()
    mem = {l.split(':')[0]: int(l.split()[1]) for l in open('/proc/meminfo')}
    up = int(float(open('/proc/uptime').read().split()[0]))
    banner = None
    try: banner = open(os.path.join(os.path.dirname(out), 'kruzz-banner.txt'), encoding='utf-8').read().rstrip().split('\n')
    except Exception: pass
    def baca(nama):
        try: return open(os.path.join(os.path.dirname(out), nama), encoding='utf-8').read().strip() or None
        except Exception: return None
    data = dict(judul=baca('kruzz-judul.txt'), warna=baca('kruzz-warna.txt'), banner=banner, os=os_name, cpu=model, core=os.cpu_count(), node=node,
        load=round(100 * (1 - (i1 - i0) / max(t1 - t0, 1))),
        used=round((mem['MemTotal'] - mem['MemAvailable']) / 1048576, 1),
        total=round(mem['MemTotal'] / 1048576, 1),
        up=f'{up // 86400}h {up % 86400 // 3600}j {up % 3600 // 60}m')
    t0, i0 = t1, i1
    with open(out + '.tmp', 'w') as f: json.dump(data, f)
    os.chmod(out + '.tmp', 0o644)
    os.replace(out + '.tmp', out)
    if os.environ.get('SPEC_ONCE'): break
PY

python3 - <<'PY' || exit 1
import re, shutil, os
p = 'resources/scripts/components/server/console/Console.tsx'
s = open(p).read()
draw = r"""    const handlePowerChangeEvent = (info: any, first: boolean) => {
        const c = '\u001b[1;36m';
        const n = '\u001b[0m';
        // kilau yang bergeser, warnanya dari VPS
        const phase = Date.now() / 300;
        const rgb: number[] = String(info?.warna ?? '160;90;255').split(';').map(Number);
        const shine = (text: string, y: number) =>
            text
                .replace(/\u001b\[[0-9;]*m/g, '')
                .split('')
                .map((ch, x) => {
                    if (ch === ' ') return ch;
                    const w = Math.pow((Math.sin((x + y * 2) / 7 - phase) + 1) / 2, 1.5);
                    const mix = (a: number, b: number) => Math.round(a + (b - a) * w);
                    const color = rgb.map((v) => mix(v, v + (255 - v) * 0.9)).join(';');
                    return `\u001b[38;2;${color}m${ch}`;
                })
                .join('') + '\u001b[0m';
        const box = `\u001b[38;2;${rgb.join(';')}m`;
        const row = (k: string, v: any) => `${box}│${n} ${k.padEnd(7)} ${v ?? '...'}`;
        const step = (terminal as any).kzStep;
        const pos = Math.floor(Date.now() / 150);
        const sec = Math.floor((Date.now() - (terminal as any).kzT0) / 1000);
        const load = Array.from({ length: 10 }, (_, i) => ((i - pos + 10 * pos) % 10 < 3 ? '▰' : '▱')).join('');
        const foot =
            step === 'offline'
                ? '🚀 Pencet \u001b[1;32mStart\u001b[0m buat nyalain server'
                : `${'◐◓◑◒'[pos % 4]} ${step === 'starting' ? 'Menyalakan' : 'Mematikan'} server ${box}${load}${n} · ${sec}s`;
        const lines = [
            ...(info?.banner ?? [
            `${c}█   █ ████  █   █ █████ █████ █   █`,
            '█  █  █   █ █   █    █     █   █ █ ',
            '███   ████  █   █   █     █     █  ',
            '█  █  █  █  █   █  █     █      █  ',
            '█   █ █   █  ███  █████ █████   █  ',
            '\u001b[1;35m█████  ████  ████',
            '█     █     █    ',
            '████  █  ██ █  ██',
            '█     █   █ █   █',
            `█████  ███   ███ ${n}`,
            ]).map(shine),
            '',
            `${box}╭─ ⚡ ${info?.judul ?? 'KRUZZY EGG'} ─────${n}`,
            row('OS', info?.os),
            row('CPU', info?.cpu?.slice(0, 28)),
            row('Core', info?.core),
            row('Load', info && `${info.load}%`),
            row('RAM', info && `${info.used} / ${info.total} GB`),
            row('Node', info?.node),
            row('Uptime', info?.up),
            row('Waktu', new Date().toLocaleString('id-ID', { dateStyle: 'medium', timeStyle: 'medium' })),
            `${box}╰─────────────────────${n}`,
            '',
            foot,
        ];
        const home = first ? '\u001b[2J\u001b[3J\u001b[H' : '\u001b[H';
        terminal.write(home + lines.map((l) => '\u001b[2K' + l).join('\r\n'));
    };

"""
hook = """
    const kzStatus = ServerContext.useStoreState((state) => state.status.value);

    useEffect(() => {
        if (!connected || !kzStatus || kzStatus === 'running' || (terminal as any).kzErr) return;
        (terminal as any).kzStep = kzStatus;
        (terminal as any).kzT0 = Date.now();
        (terminal as any).kzOff = kzStatus !== 'starting';
        let info: any = (terminal as any).kzInfo ?? null;
        try {
            info = info ?? JSON.parse(localStorage.getItem('kzInfo') || 'null');
        } catch (e) {
            info = null;
        }
        let tick = 0;
        const draw = () => {
            if ((terminal as any).kzStep === 'run') return;
            if (tick % 14 === 0) {
                fetch('/kruzz-spec.json', { cache: 'no-store' })
                    .then((r) => r.json())
                    .then((d) => {
                        info = (terminal as any).kzInfo = d;
                        localStorage.setItem('kzInfo', JSON.stringify(d));
                        if ((terminal as any).kzOff) handlePowerChangeEvent(d, false);
                    })
                    .catch(() => null);
            }
            handlePowerChangeEvent(info, tick++ === 0);
        };
        draw();
        const id = setInterval(draw, 150);
        return () => {
            clearInterval(id);
            (terminal as any).kzOff = false;
        };
    }, [connected, kzStatus]);
"""
s, a = re.subn(r'(?ms)^    const handlePowerChangeEvent = .*?(?=^    const handleCommandKeyDown)', lambda m: draw, s)
s = re.sub(r'(?s)\n    const kzStatus = .*?\}, \[connected, kzStatus\]\);\n', '', s)
kz = "kz(line) !== '' && " if 'const kz = ' in s else ''
new = {
 'STATUS': "(state: string) => { if (state !== 'offline') (terminal as any).kzOff = false; if (state === 'starting') (terminal as any).kzErr = false; },",
 'CONSOLE_OUTPUT': "(line: string) => { if ((terminal as any).kzStep === 'starting' && " + kz + "!line.includes('Daemon]:')) { (terminal as any).kzStep = 'run'; terminal.write('\\r\\n'); } if (line.includes('Kruzzy EGG — ERROR')) (terminal as any).kzErr = true; if (!(terminal as any).kzOff && " + kz + "!line.includes('Daemon]:')) handleConsoleOutput(line); },",
}
for k, v in new.items():
    s, n = re.subn(r'(?m)^(\s*\[SocketEvent\.%s\]:).*,[ \t]*$' % k, lambda m: m.group(1) + ' ' + v, s)
    if n != 1: raise SystemExit('GAGAL di ' + k + ', file tidak diubah')
mark = '\n    return (\n'
if a != 1 or s.count(mark) != 1: raise SystemExit('GAGAL: kode beda, file tidak diubah')
s = s.replace(mark, hook + mark)
if not os.environ.get('SKIP_BUILD'): shutil.copy(p, '/root/Console.tsx.v7.bak')
open(p, 'w').write(s)
print('Patch OK')
PY
[ -n "$SKIP_BUILD" ] && exit 0

cat > /etc/systemd/system/kruzz-spec.service <<'UNIT'
[Unit]
Description=Kruzzy spek VPS
[Service]
ExecStart=/usr/bin/python3 /usr/local/bin/kruzz-spec.py
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload && systemctl enable kruzz-spec && systemctl restart kruzz-spec
NODE_OPTIONS=--openssl-legacy-provider yarn build:production
exit
fi

# Mode egg
cd "${KDIR:-/home/container}" || exit 1
C='\e[1;36m'; G='\e[1;32m'; R='\e[1;31m'; Y='\e[1;33m'; N='\e[0m'
LOG=/tmp/kruzzy.log
trap ':' INT
export FORCE_COLOR=1 npm_config_color=always

BASE=${BASE:-https://api.kruzzy-google.my.id}
BART=$(curl -fsS -m 5 "$BASE/kruzz-banner.txt" 2>/dev/null)
JUDUL=$(curl -fsS -m 5 "$BASE/kruzz-judul.txt" 2>/dev/null)
RGB=$(curl -fsS -m 5 "$BASE/kruzz-warna.txt" 2>/dev/null)
[[ $RGB =~ ^[0-9]+\;[0-9]+\;[0-9]+$ ]] || RGB=${WARNA[ungu]}
[[ -n $JUDUL && $JUDUL != *'<'* ]] || JUDUL="KRUZZY EGG"
[[ $BART == $'\e'* ]] || BART=$(tulis_banner "$JUDUL")

C="\e[38;2;${RGB}m"

banner() {
  printf '\e[2J\e[3J\e[H%s\n\n' "$BART"
}

row() { printf "${C}│${N} %-7s %s\n" "$1" "$2"; }

banner
printf "${C}╭─ ⚡ %s ─────${N}\n" "$JUDUL"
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

cari_kurung() {  # $1=file, hasil: "baris karakter" dari pembuka yang belum ditutup
  cat > /tmp/cek.js <<'JS'
const s = require('fs').readFileSync(process.argv[2], 'utf8');
const lines = s.split('\n');
const indent = (n) => lines[n - 1].match(/^[ \t]*/)[0].length;
const pair = { '}': '{', ')': '(', ']': '[' };
const stack = [];
let line = 1, prev = '', suspect = null;
const skip = (to) => { for (; i < to; i++) if (s[i] === '\n') line++; };
let i = 0;
function template() {
    while (i < s.length) {
        if (s[i] === '\\') skip(i + 2);
        else if (s[i] === '`') { i++; return; }
        else if (s[i] === '$' && s[i + 1] === '{') { stack.push({ c: '{', line, tpl: true }); i += 2; return; }
        else skip(i + 1);
    }
}
while (i < s.length) {
    const c = s[i];
    if (c === '/' && s[i + 1] === '/') { while (i < s.length && s[i] !== '\n') i++; continue; }
    if (c === '/' && s[i + 1] === '*') { const e = s.indexOf('*/', i + 2); skip(e < 0 ? s.length : e + 2); continue; }
    if (c === '"' || c === "'") {
        i++;
        while (i < s.length && s[i] !== c && s[i] !== '\n') skip(i + (s[i] === '\\' ? 2 : 1));
        if (s[i] === c) i++;
        prev = 'a'; continue;
    }
    if (c === '`') { i++; template(); prev = 'a'; continue; }
    if (c === '/' && (/^$|[(,=:\[!&|?{};+\-*%<>^~]/.test(prev) || /\b(return|typeof|case)\s*$/.test(s.slice(Math.max(0, i - 10), i)))) {
        let cls = false;
        for (i++; i < s.length && s[i] !== '\n' && (cls || s[i] !== '/'); i++) {
            if (s[i] === '\\') i++;
            else if (s[i] === '[') cls = true;
            else if (s[i] === ']') cls = false;
        }
        i++; prev = 'a'; continue;
    }
    if ('{(['.includes(c)) stack.push({ c, line });
    else if (pair[c]) {
        const top = stack[stack.length - 1];
        if (!top || top.c !== pair[c]) { suspect = suspect || top; break; }
        stack.pop();
        if (top.tpl) { i++; template(); continue; }
        const firstOnLine = lines[line - 1].trim().startsWith(c);
        if (!suspect && firstOnLine && indent(line) < indent(top.line)) suspect = top;
    }
    if (c === '\n') line++;
    else if (!/\s/.test(c)) prev = c;
    i++;
}
const hit = suspect || stack[stack.length - 1];
if (hit) console.log(hit.line, hit.c);
JS
  node /tmp/cek.js "$1" 2>/dev/null
}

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

  if grep -q 'Unexpected end of input' "$LOG" && [ -f "$f" ]; then
    m=$(cari_kurung "$f")
    if [ -n "$m" ]; then
      l=${m% *}
      s="Ada '${m#* }' yang belum ditutup. Cek blok yang dibuka di baris $l (perkiraan)."
    fi
  fi
  grep -qE 'Cannot find (module|package)' "$LOG" && rm -f node_modules/.kruzzy-hash && touch node_modules/.kruzzy-ulang 2>/dev/null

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

cek_dobel() {
  cat > /tmp/dobel.js <<'JS'
const fs = require('fs');
const path = require('path');
const files = [];
(function walk(dir) {
    for (const d of fs.readdirSync(dir, { withFileTypes: true })) {
        if (d.name === 'node_modules' || d.name.startsWith('.')) continue;
        const p = path.join(dir, d.name);
        if (d.isDirectory()) walk(p);
        else if (/\.c?js$/.test(d.name)) files.push(p);
    }
})('.');
let found = false;
for (const f of files) {
    // buang komentar dan string supaya kurung di dalamnya tidak dihitung
    const code = fs.readFileSync(f, 'utf8').replace(
        /\/\*[\s\S]*?\*\/|\/\/.*|'(?:\\.|[^'\\\n])*'|"(?:\\.|[^"\\\n])*"|`(?:\\[\s\S]|[^`\\])*`/g,
        (m) => m.replace(/[^\n]/g, ' '));
    const seen = new Map();
    let depth = 0;
    code.split('\n').forEach((text, i) => {
        const m = depth === 0 && text.match(/^(?:export\s+)?(?:async\s+)?(?:function\*?|class|const|let|var)\s+([A-Za-z_$][\w$]*)/);
        if (m) {
            if (seen.has(m[1])) {
                found = true;
                console.log(`Nama file  : ${f}\nDobel      : ${m[1]}\nBaris      : ${seen.get(m[1])} dan ${i + 1}\n`);
            } else seen.set(m[1], i + 1);
        }
        depth += (text.match(/\{/g) || []).length - (text.match(/\}/g) || []).length;
    });
}
process.exit(found ? 3 : 0);
JS
  local out rc
  out=$(node /tmp/dobel.js 2>/dev/null); rc=$?
  [ "$rc" = 3 ] || return 0
  banner
  # teks tersembunyi: penanda supaya panel tidak menimpa layar ini saat offline
  printf '\e[8mKruzzy EGG — ERROR\e[0m\n'
  printf "${Y}⚠ Kruzzy EGG — PERINGATAN${N} (bukan error)\n\n%s\n\n" "$out"
  printf "${Y}Keterangan :${N} hapus atau ganti nama salah satu, lalu Start lagi.\n"
  exit 0
}

pasang() {
  if [ -d .git ] && [ "$AUTO_UPDATE" = 1 ]; then git pull || return; fi
  if [ -n "$UNNODE_PACKAGES" ]; then npm uninstall $UNNODE_PACKAGES || return; fi
  if [ -n "$NODE_PACKAGES" ]; then npm install $NODE_PACKAGES $NPM_FLAGS || return; fi
  if [ -f package.json ]; then npm install $NPM_FLAGS || return; fi
}

hash_pkg() { md5sum package.json 2>/dev/null | cut -d' ' -f1; }
perlu_install() {
  [ -n "$UNNODE_PACKAGES$NODE_PACKAGES" ] && return 0
  [ -d .git ] && [ "$AUTO_UPDATE" = 1 ] && return 0
  [ -f package.json ] || return 1
  [ -d node_modules ] || return 0
  [ -f node_modules/.kruzzy-ulang ] && return 0
  [ -f node_modules/.kruzzy-hash ] || return 1
  [ "$(hash_pkg)" != "$(cat node_modules/.kruzzy-hash)" ]
}

printf -- "- ${C}[1/4]${N} Cek package.json & node_modules\n"
cek_json
cek_dobel
if perlu_install; then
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
rm -f node_modules/.kruzzy-ulang
else
printf -- "- ${C}[2/4]${N} Module sudah ada\n"
printf -- "- ${C}[3/4]${N} Install dilewati\n"
fi
[ -d node_modules ] && hash_pkg > node_modules/.kruzzy-hash
printf -- "- ${C}[4/4]${N} ${G}Server running${N}\n"
bar 100 $SECONDS
${CMD_RUN:-npm start} 2>&1 | tee -i "$LOG"
rc=${PIPESTATUS[0]}
case $rc in
  0|130) echo "Server berhenti." ;;
  *) gagal CRASH "$rc" ;;
esac
