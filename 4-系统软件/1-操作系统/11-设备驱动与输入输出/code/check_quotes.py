"""检查正文与幻灯片里引用的代码是否与 code/ 下的文件逐字一致（行尾注释可以去掉）。
没有标语言的代码块是命令或输出，不在检查范围内。用法：python3 check_quotes.py"""
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
src = {}
for fn in sorted(os.listdir('.')):
    if os.path.isfile(fn) and not fn.startswith('test.') and not fn.startswith('check_'):
        try:
            src[fn] = open(fn, encoding='utf-8').read()
        except (UnicodeDecodeError, OSError):
            pass


def strip(text):
    """去掉行尾的汇编注释与 C 块注释，幻灯片上允许这样省略。"""
    out = []
    for line in text.split('\n'):
        line = re.sub(r'\s+#.*$', '', line)
        line = re.sub(r'\s+/\*.*\*/\s*$', '', line)
        line = re.sub(r'\s+//.*$', '', line)
        out.append(line.rstrip())
    return '\n'.join(out)


bare = {fn: strip(c) for fn, c in src.items()}
bad = 0
for name in ('../content.md', '../slides.md'):
    text = open(name, encoding='utf-8').read()
    for lang, block in re.findall(r'```(\w*)\n(.*?)```', text, re.S):
        if not lang:
            continue
        body = block.rstrip('\n')
        if any(body in c for c in src.values()):
            continue
        if any(strip(body) in c for c in bare.values()):
            continue
        bad += 1
        print('%s 里的这一段不在 code/ 中：%r' % (name, body.split('\n')[0][:60]))
sys.exit(1 if bad else 0)
