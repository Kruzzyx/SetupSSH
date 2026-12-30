#!/bin/bash
# Kruzzy console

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
        if (!connected || kzStatus !== 'offline' || (terminal as any).kzErr) return;
        (terminal as any).kzOff = true;
        let info: any = (terminal as any).kzInfo ?? null;
        try {
            info = info ?? JSON.parse(localStorage.getItem('kzInfo') || 'null');
        } catch (e) {
            info = null;
        }
        let tick = 0;
        const draw = () => {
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
s, a = re.subn(r'(?ms)^    const handlePowerChangeEvent = .*?(?=^    const handleCommandKeyDown)', lambda m: draw, s)
s = re.sub(r'(?s)\n    const kzStatus = .*?\}, \[connected, kzStatus\]\);\n', '', s)
kz = "kz(line) !== '' && " if 'const kz = ' in s else ''
new = {
 'STATUS': "(state: string) => { if (state !== 'offline') (terminal as any).kzOff = false; if (state === 'starting') (terminal as any).kzErr = false; },",
 'CONSOLE_OUTPUT': "(line: string) => { if (line.includes('Kruzzy EGG — ERROR')) (terminal as any).kzErr = true; if (!(terminal as any).kzOff && " + kz + "!line.includes('Daemon]:')) handleConsoleOutput(line); },",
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
