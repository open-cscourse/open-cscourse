#!/usr/bin/env bash
# 下载版式用到的西文字体到 .fonts/（中文用系统的 Noto CJK）。已存在就跳过。
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .fonts
# 中文字体正常由系统提供（Debian/Ubuntu 的 fonts-noto-cjk）。系统里没有时，从 Noto 的
# 发布页取回放进 .fonts/，这样在装不上系统包的机器（例如偶尔取不到软件源的 CI）上也能排版。
# grep -q 会提前退出，在 set -o pipefail 下把整条管道判成失败，所以这里数行数而不用 -q。
need_cjk() {
  [ -f .fonts/NotoSansCJKsc-Regular.otf ] && return 1
  local n; n=$(fc-list : family 2>/dev/null | grep -ci "noto sans cjk" || true)
  [ "${n:-0}" -eq 0 ]
}
fetch_cjk() {
  echo "系统里没有 Noto CJK，改为下载到 .fonts/"
  local t; t=$(mktemp -d); trap 'rm -rf "$t"' RETURN
  local base=https://github.com/notofonts/noto-cjk/releases/download
  curl -sSLo "$t/sans.zip"  $base/Sans2.004/08_NotoSansCJKsc.zip
  curl -sSLo "$t/mono.zip"  $base/Sans2.004/13_NotoSansMonoCJKsc.zip
  curl -sSLo "$t/serif.zip" $base/Serif2.003/09_NotoSerifCJKsc.zip
  python3 - "$t" <<'PYEOF'
import sys, zipfile, os
t = sys.argv[1]
# 每种字重里只取正文要用的 Regular 和 Bold，避免把整包几百兆都摊开。
want = ('-Regular.otf', '-Bold.otf')
for z in ('sans.zip', 'mono.zip', 'serif.zip'):
    zf = zipfile.ZipFile(f'{t}/{z}')
    for n in zf.namelist():
        b = n.split('/')[-1]
        if b.endswith(want) and 'CJK' in b:
            open('.fonts/' + b, 'wb').write(zf.read(n))
            print('   ', b)
PYEOF
}

if [ -f .fonts/FiraSans-Regular.otf ] && [ -f .fonts/JetBrainsMono-Regular.ttf ]; then
  need_cjk && fetch_cjk
  exit 0
fi
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
curl -sSLo "$t/fira.zip" https://github.com/mozilla/Fira/archive/refs/tags/4.202.zip
curl -sSLo "$t/jb.zip" https://github.com/JetBrains/JetBrainsMono/releases/download/v2.304/JetBrainsMono-2.304.zip
python3 - "$t" <<'PY'
import sys, zipfile
t = sys.argv[1]
for n in zipfile.ZipFile(f'{t}/fira.zip').namelist():
    if '/otf/' in n and n.split('/')[-1].startswith(('FiraSans-', 'FiraMono-')) and n.endswith('.otf'):
        open('.fonts/' + n.split('/')[-1], 'wb').write(zipfile.ZipFile(f'{t}/fira.zip').read(n))
z = zipfile.ZipFile(f'{t}/jb.zip')
for n in z.namelist():
    if n.startswith('fonts/ttf/JetBrainsMono-') and n.endswith(('-Regular.ttf', '-Bold.ttf', '-Italic.ttf')):
        open('.fonts/' + n.split('/')[-1], 'wb').write(z.read(n))
PY
need_cjk && fetch_cjk
ls .fonts | wc -l
