#!/usr/bin/env bash
# 下载版式用到的西文字体到 .fonts/（中文用系统的 Noto CJK）。已存在就跳过。
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .fonts
[ -f .fonts/FiraSans-Regular.otf ] && [ -f .fonts/JetBrainsMono-Regular.ttf ] && exit 0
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
ls .fonts | wc -l
