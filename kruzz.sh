#!/bin/bash
# Kruzzy console


# ============================================================
# BANNER CUSTOM
# ============================================================
declare -A FONT=(
  [A]='01110 10001 11111 10001 10001'
  [B]='11110 10001 11110 10001 11110'
  [C]='01111 10000 10000 10000 01111'
  [D]='11110 10001 10001 10001 11110'
  [E]='11111 10000 11110 10000 11111'
  [F]='11111 10000 11110 10000 10000'
  [G]='01111 10000 10111 10001 01110'
  [H]='10001 10001 11111 10001 10001'
  [I]='11111 00100 00100 00100 11111'
  [J]='00111 00010 00010 10010 01100'
  [K]='10001 10010 11100 10010 10001'
  [L]='10000 10000 10000 10000 11111'
  [M]='10001 11011 10101 10001 10001'
  [N]='10001 11001 10101 10011 10001'
  [O]='01110 10001 10001 10001 01110'
  [P]='11110 10001 11110 10000 10000'
  [Q]='01110 10001 10101 10010 01101'
  [R]='11110 10001 11110 10010 10001'
  [S]='01111 10000 01110 00001 11110'
  [T]='11111 00100 00100 00100 00100'
  [U]='10001 10001 10001 10001 01110'
  [V]='10001 10001 10001 01010 00100'
  [W]='10001 10001 10101 11011 10001'
  [X]='10001 01010 00100 01010 10001'
  [Y]='10001 01010 00100 00100 00100'
  [Z]='11111 00010 00100 01000 11111'
  [0]='01110 10011 10101 11001 01110'
  [1]='00100 01100 00100 00100 01110'
  [2]='11110 00001 01110 10000 11111'
  [3]='11110 00001 01110 00001 11110'
  [4]='10010 10010 11111 00010 00010'
  [5]='11111 10000 11110 00001 11110'
  [6]='01111 10000 11110 10001 01110'
  [7]='11111 00001 00010 00100 00100'
  [8]='01110 10001 01110 10001 01110'
  [9]='01110 10001 01111 00001 11110'
)

tanya_banner() {
  local simpan="$1" lama t
  lama=$(cat "$simpan" 2>/dev/null); lama=${lama:-KRUZZY EGG}
  printf 'Masukkan Teks Untuk Banner : (Enter = %s)\n' "$lama"
  read -r -t 30 t
  t=$(printf '%s' "${t:-$lama}" | tr '[:lower:]' '[:upper:]' | tr -cd 'A-Z0-9 ' | cut -c1-30)
  TEKS=${t:-$lama}
  printf '%s\n' "$TEKS" > "$simpan"
}

besar() {  # $1=satu kata (maks 13 huruf)
  local kata=${1:0:13} r i line bit
  for r in 0 1 2 3 4; do
    line=
    for ((i=0; i<${#kata}; i++)); do
      read -ra bit <<<"${FONT[${kata:i:1}]}"
      line+="${bit[r]} "
    done
    line=${line//1/█}
    printf '%s\n' "${line//0/ }"
  done
}

render_banner() {  # warna selang-seling per kata
  local w n=0 warna
  for w in $TEKS; do
    warna=$'\e[1;36m'; ((n++ % 2)) && warna=$'\e[1;35m'
    besar "$w" | while IFS= read -r l; do printf '%s%s\e[0m\n' "$warna" "$l"; done
  done
}

# ============================================================
# MODE PANEL (jalankan di VPS sebagai root): bash kruzz.sh panel
# ============================================================
if [ "$1" = panel ]; then
  cd "${PANEL:-/var/www/pterodactyl}" || exit 1
  tanya_banner /root/.kruzz-banner
  export KZ_BANNER="$(render_banner)"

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
    data = dict(os=os_name, cpu=model, core=os.cpu_count(), node=node,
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
        const row = (k: string, v: any) => `${c}│${n} ${k.padEnd(7)} ${v ?? '...'}`;
        const lines = [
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
            '',
            `${c}╭─ ⚡ KRUZZY EGG ─────${n}`,
            row('OS', info?.os),
            row('CPU', info?.cpu?.slice(0, 28)),
            row('Core', info?.core),
            row('Load', info && `${info.load}%`),
            row('RAM', info && `${info.used} / ${info.total} GB`),
            row('Node', info?.node),
            row('Uptime', info?.up),
            row('Waktu', new Date().toLocaleString('id-ID', { dateStyle: 'medium', timeStyle: 'medium' })),
            `${c}╰─────────────────────${n}`,
            '',
            '🚀 Pencet \u001b[1;32mStart\u001b[0m buat nyalain server',
        ];
        const home = first ? '\u001b[2J\u001b[3J\u001b[H' : '\u001b[H';
        terminal.write(home + lines.map((l) => '\u001b[2K' + l).join('\r\n'));
    };

"""
hook = """
    const kzStatus = ServerContext.useStoreState((state) => state.status.value);

    useEffect(() => {
        if (!connected || kzStatus !== 'offline' || (terminal as any).kzLog) return;
        (terminal as any).kzOff = true;
        let info: any = (terminal as any).kzInfo ?? null;
        try {
            info = info ?? JSON.parse(localStorage.getItem('kzInfo') || 'null');
        } catch (e) {
            info = null;
        }
        let tick = 0;
        const draw = () => {
            if ((terminal as any).kzLog) return;
            if (tick % 2 === 0) {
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
        const id = setInterval(draw, 1000);
        return () => {
            clearInterval(id);
            (terminal as any).kzOff = false;
        };
    }, [connected, kzStatus]);
"""
import json
art = ''.join('            %s,\n' % json.dumps(l) for l in os.environ['KZ_BANNER'].split('\n'))
i = draw.index('        const lines = [\n') + len('        const lines = [\n')
j = draw.index("            '',\n            `${c}╭─")
draw = draw[:i] + art + draw[j:]
s, a = re.subn(r'(?ms)^    const handlePowerChangeEvent = .*?(?=^    const handleCommandKeyDown)', lambda m: draw, s)
s = re.sub(r'(?s)\n    const kzStatus = .*?\}, \[connected, kzStatus\]\);\n', '', s)
kz = "kz(line) !== '' && " if 'const kz = ' in s else ''
new = {
 'STATUS': "(state: string) => { if (state !== 'offline') (terminal as any).kzOff = false; if (state === 'starting') (terminal as any).kzLog = true; },",
 'CONSOLE_OUTPUT': "(line: string) => { const t = terminal as any; if (" + kz + "!line.includes('Daemon]:')) { if (t.kzOff) terminal.write('\\r\\n'); t.kzLog = true; t.kzOff = false; handleConsoleOutput(line); } },",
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

# ============================================================
# MODE EGG
# ============================================================
cd "${KDIR:-/home/container}" || exit 1
C='\e[1;36m'; G='\e[1;32m'; R='\e[1;31m'; Y='\e[1;33m'; N='\e[0m'
LOG=/tmp/kruzzy.log
trap ':' INT
export FORCE_COLOR=1 npm_config_color=always

# ============================================================
# TAMPILAN
# ============================================================
banner() {  # tanpa teks: layar tidak dihapus, banner dari panel tetap tampil
  [ -n "$TEKS" ] || return 0
  printf '\e[2J\e[3J\e[H'
  render_banner
  echo
}

row() { printf "${C}│${N} %-7s %s\n" "$1" "$2"; }

# pas Start tidak bertanya; teks opsional dari variabel BANNER_TEXT atau file banner.txt
TEKS=$(printf '%s' "${BANNER_TEXT:-$(cat banner.txt 2>/dev/null)}" | tr '[:lower:]' '[:upper:]' | tr -cd 'A-Z0-9 ' | cut -c1-30)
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

# ============================================================
# PENANGANAN ERROR
# ============================================================
cari_kurung() {  # $1=file, hasil: "baris_pembuka karakter baris_sisip"
  cat > /tmp/cek.js <<'JS'
const vm = require('vm');
const s = require('fs').readFileSync(process.argv[2], 'utf8');
const lines = s.split('\n');
const indent = (n) => lines[n - 1].match(/^[ \t]*/)[0].length;
const pair = { '}': '{', ')': '(', ']': '[' };
const close = { '{': '}', '(': ')', '[': ']' };
const stack = [], cand = [];
let line = 1, prev = '', seen = 0, broken = false;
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
    // baris baru sejajar/lebih kiri dari pembuka = blok itu harusnya sudah ditutup
    if (!/\s/.test(c) && line !== seen) {
        seen = line;
        const top = stack[stack.length - 1];
        const t = lines[line - 1].trim();
        if (top && !top.tpl && line > top.line && indent(line) <= indent(top.line) &&
            !/^([})\]\.\?:+|&{\[(]|\/\/|\/\*|\*|case\b|default\b)/.test(t))
            cand.push({ c: top.c, open: top.line, at: line });
    }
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
        if (!top || top.c !== pair[c]) { broken = true; if (top) cand.push({ c: top.c, open: top.line, at: line }); break; }
        stack.pop();
        if (top.tpl) { i++; template(); continue; }
        if (lines[line - 1].trim().startsWith(c) && indent(line) < indent(top.line))
            cand.push({ c: top.c, open: top.line, at: line });
    }
    if (c === '\n') line++;
    else if (!/\s/.test(c)) prev = c;
    i++;
}
if (stack.length || broken) {
    // pilih kandidat pertama yang bikin kodenya valid kalau kurungnya ditambahkan
    const valid = (k) => {
        const copy = lines.slice();
        copy.splice(k.at - 1, 0, close[k.c]);
        try { vm.compileFunction(copy.join('\n').replace(/^#!.*/, '')); return true; } catch (e) { return false; }
    };
    const last = stack[stack.length - 1];
    const hit = cand.slice(0, 60).find(valid) || cand[0] || (last && { c: last.c, open: last.line, at: lines.length });
    if (hit) console.log(`${hit.open} ${hit.c} ${hit.at}`);
}
JS
  node /tmp/cek.js "$1" 2>/dev/null
}

gagal() {  # $1=judul $2=exit code
  sed -i 's/\x1b\[[0-9;]*m//g' "$LOG"
  local err loc f= l= s m o k at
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

  if grep -qE "Unexpected (end of input|token)|missing \)" "$LOG" && [ -f "$f" ]; then
    m=$(cari_kurung "$f")
    if [ -n "$m" ]; then
      read -r o k at <<<"$m"
      l=$at
      case $k in '{') m='}' ;; '(') m=')' ;; *) m=']' ;; esac
      s="'$k' di baris $o belum ditutup. Tambahin '$m' sebelum baris $at (perkiraan)."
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
    awk -v l="$l" 'NR>=l-2 && NR<=l+2 {printf "%s%5d | %s\033[0m\n", (NR==l?"\033[1;31m>":" "), NR, $0}' "$f"
  else
    echo; tail -n 8 "$LOG"
  fi
  printf "\nLog lengkap: %s\n" "$LOG"
  exit "$2"
}

# ============================================================
# INSTALL MODULE
# ============================================================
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

cek_dobel() {  # peringatan kalau ada function/variabel kembar di satu file
  cat > /tmp/dobel.js <<'JS'
const fs = require('fs');
let ada = false;
for (const f of process.argv.slice(2)) {
    const s = fs.readFileSync(f, 'utf8').replace(
        /\/\*[\s\S]*?\*\/|\/\/.*|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|`(?:\\.|[^`\\])*`|\/(?<=[(,=:\[!&|?;{}][ \t]{0,8}\/)(?:\\.|\[(?:\\.|[^\]\\\n])*\]|[^\/\\\n])+\//g,
        (m) => m.replace(/[^\n]/g, '_'));
    const re = /[{}()\[\]]|\b(function\b\s*\*?|var\b|let\b|const\b|class\b)\s*([A-Za-z_$][\w$]*)/g;
    const seen = new Map();
    let depth = 0, m;
    while ((m = re.exec(s))) {
        if (!m[1]) { depth += '{(['.includes(m[0]) ? 1 : -1; continue; }
        if (depth !== 0 || !/(^|[;}\n])\s*(export\s+(default\s+)?)?(async\s+)?$/.test(s.slice(Math.max(0, m.index - 60), m.index))) continue;
        const line = s.slice(0, m.index).split('\n').length;
        if (seen.has(m[2])) { ada = true; console.log(`${f}: '${m[2]}' dibuat 2 kali (baris ${seen.get(m[2])} dan ${line})`); }
        else seen.set(m[2], line);
    }
}
process.exit(ada ? 3 : 0);
JS
  local files hasil
  mapfile -t files < <(find . \( -name node_modules -o -name '.?*' -o -name dist -o -name build -o -name session -o -name sessions \) -prune -o -type f \( -name '*.js' -o -name '*.cjs' -o -name '*.mjs' \) -size -200k -print)
  [ ${#files[@]} -eq 0 ] && return 0
  hasil=$(timeout 8 node /tmp/dobel.js "${files[@]}" 2>/dev/null)
  [ $? -eq 3 ] || return 0
  printf "\n${Y}⚠ PERINGATAN (ini bukan error)${N}\n%s\nHapus atau ganti nama salah satunya, lalu Start lagi.\n" "$hasil"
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

# ============================================================
# JALANKAN SERVER
# ============================================================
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
