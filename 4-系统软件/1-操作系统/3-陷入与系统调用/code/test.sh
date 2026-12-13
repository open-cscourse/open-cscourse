#!/usr/bin/env bash
# 各步的编译与运行测试：bash test.sh
# qemu 一律用 timeout 包住、输出重定向到文件再比对，不会卡死。
# 所有 qemu 运行都加 -icount shift=0，于是一条指令算一拍，cycle 的读数完全可复现。
set -u
cd "$(dirname "$0")"
GCC=riscv64-linux-gnu-gcc
QEMU=qemu-system-riscv64
OUT=${KEEP:-$(mktemp -d)}; mkdir -p "$OUT"
[ -n "${KEEP:-}" ] || trap 'rm -rf "$OUT"' EXIT
ok=0 bad=0
note() { if [ "$1" = PASS ]; then ok=$((ok+1)); else bad=$((bad+1)); fi; echo "$1 $2"; }

FLAGS="-march=rv64imac_zicsr -mabi=lp64 -mcmodel=medany -nostdlib -ffreestanding -fno-pie -no-pie
       -Wl,--build-id=none -Wl,--no-warn-rwx-segments -Wall -Wextra -Werror -O2 -T kernel.ld"

# 编一步：$1 输出名，$2 入口汇编，$3 主程序，其余是附加选项
link() {
  local out=$1 entry=$2 main=$3; shift 3
  # shellcheck disable=SC2086
  $GCC $FLAGS "$@" -o "$OUT/$out" "$entry" "$main" console.c lib.c kern.c \
    $([ "$entry" = start2.S ] && echo proc.c) 2>"$OUT/$out.err" \
    || { note FAIL "$out 编译失败：$(tail -2 "$OUT/$out.err")"; return 1; }
}

# 跑一步：$1 可执行文件，$2 期望的退出码，其余是 qemu 选项
run() {
  local elf=$1 want=$2; shift 2
  timeout 60 $QEMU -machine virt -nographic -bios none -icount shift=0 \
    -kernel "$OUT/$elf" "$@" >"$OUT/$elf.out" 2>&1
  local got=$?
  if [ "$got" != "$want" ]; then note FAIL "$elf 的退出码是 $got，应为 $want"; return 1; fi
  return 0
}

has() { grep -qF "$2" "$OUT/$1.out" && note PASS "$1: $2" || note FAIL "$1: 输出里没有 $2"; }
hasnt() { grep -qF "$2" "$OUT/$1.out" && note FAIL "$1: 输出里竟然有 $2" || note PASS "$1: 没有 $2"; }

# ---- 第 0 步：应用与内核同级，什么也挡不住
link t0.elf start0.S t0.c && run t0.elf 0
has t0.elf "内核账本：uid 1000 权限 0 服务 3 次"
has t0.elf "调用应用：!"
has t0.elf "内核账本：uid 0 权限 ffffffffffffffff 服务 0 次"
link t0h.elf start0.S t0.c -DAPP_HALT && run t0h.elf 9 && note PASS "t0h.elf: 应用自己把机器关掉了，退出码 9"

# ---- 第 1 步：陷入入口接住非法指令与访问故障，还能用来模拟缺失的指令
link t1.elf start1.S t1.c && run t1.elf 0
has t1.elf "陷入 2（非法指令）"
has t1.elf "指令编码 ffffffff"
has t1.elf "陷入 5（取数访问故障）"
has t1.elf "出错地址 0x0000000090000000"
has t1.elf "pcnt(123456789abcdef) = 32，软件算出来是 32"
has t1.elf "一千次：靠陷入模拟 354010 周期，直接在本地算 236775 周期，差 117 周期每次"
has t1.elf "共接住 1003 次陷入"

# ---- 第 2 步：降到用户态之后，四件事一件也做不成
link t2.elf start2.S t2.c && run t2.elf 0
has t2.elf "改内核数据：陷入 7（存数访问故障）"
has t2.elf "读特权寄存器：陷入 2（非法指令）"
has t2.elf "写设备寄存器：陷入 7（存数访问故障）出事指令"
has t2.elf "出错地址 0x0000000010000000"
has t2.elf "读周期计数器：陷入 2（非法指令）"
has t2.elf "内核数据原封不动：uid 1000 权限 0 服务 3 次"
# 出错地址正是内核那个结构的地址，说明挡住它的是硬件而不是巧合
a=$(sed -n 's/.*ktab 在 \(0x[0-9a-f]*\)/\1/p' "$OUT/t2.elf.out")
grep -qF "改内核数据：陷入 7（存数访问故障）出事指令 0x0000000080005000 出错地址 $a" "$OUT/t2.elf.out" \
  && note PASS "t2.elf: 出错地址就是 ktab 的地址 $a" || note FAIL "t2.elf: 出错地址与 ktab 对不上"

# ---- 第 3 步：ecall 开出来的那条合法通路
link t3.elf start2.S t3.c && run t3.elf 0
has t3.elf "你好，内核。这一行字是一个字符一次系统调用送出来的。"
has t3.elf "一次系统调用往返 133 拍，一次普通函数调用 6 拍"
has t3.elf "不存在的调用号返回 -38"
has t3.elf "用户程序结束，退出码 0，一共服务了 1176 次"

# ---- 第 4 步：用户指针。不检查的那一版泄密并且被用户的烂指针打死
link t4.elf start2.S t4.c && run t4.elf 2
has t4.elf "用户自己的缓冲区"
has t4.elf "内核自己的数据"
has t4.elf "内核自己出事了：陷入 5（取数访问故障）"
has t4.elf "出错地址 0x0000000090000000"
# 检查过的那一版两次都返回 -1 并把 14 号错误码交回去
link t4s.elf start2.S t4.c -DSTRICT=1 && run t4s.elf 0
hasnt t4s.elf "内核自己的数据"
n=$(grep -cF "  返回 -1 14" "$OUT/t4s.elf.out")
[ "$n" = 2 ] && note PASS "t4s.elf: 两个越界的指针都返回 -1 并置 errno 为 14" \
  || note FAIL "t4s.elf: 返回 -1 14 的只有 $n 次"

# ---- 第 6 步：异步的中断与同步的陷入共用一套机制
link t6.elf start2.S t6.c && run t6.elf 0
has t6.elf "内核态被打断 20 次"
has t6.elf "20000100000"
has t6.elf "共收到 222 次计时器中断，其中 20 次打在内核自己身上"

# ---- 第 5 步：本机 x86-64 Linux 上的同一件事
if gcc -O2 -Wall -Wextra -o "$OUT/x5" x5.c 2>"$OUT/x5.err"; then
  "$OUT/x5" >"$OUT/x5.out" 2>&1 && note PASS "x5: 本机程序跑完" || note FAIL "x5: 退出码非零"
  objdump -d "$OUT/x5" | grep -qE '^\s+[0-9a-f]+:\s+0f 05\s+syscall' \
    && note PASS "x5: syscall 的编码是两个字节 0f 05" || note FAIL "x5: 没找到 0f 05 的 syscall"
  objdump -d "$OUT/x5" | grep -q 'mov.*%r10' \
    && note PASS "x5: 第四个参数确实走 r10" || note FAIL "x5: 反汇编里没有 r10"
  python3 - "$OUT/x5.out" <<'PY'
import re, sys
t = open(sys.argv[1], encoding='utf-8').read()
def check(cond, msg):
    print(('PASS' if cond else 'FAIL') + ' x5: ' + msg)
m = re.search(r'getpid：库函数 (\d+)，自己发 syscall (\d+)', t)
check(m and m.group(1) == m.group(2), '库函数与自己发的 syscall 返回同一个 pid')
check('rcx 落在本函数的代码里：是' in t, 'syscall 把返回地址留在了 rcx 里')
m = re.search(r'r11 = ([0-9a-f]+)', t)
check(m and int(m.group(1), 16) >> 9 & 1 == 1, 'r11 里是标志寄存器，中断允许位为 1')
check('写进去读出来是 42，munmap 返回 0' in t, '六个参数的 mmap 与 munmap 都成功')
check('openat 自己发：返回 -2；经库函数：返回 -1，errno 2' in t,
      '内核返回 -2，库函数换成 -1 并把 2 放进 errno')
m = re.search(r'AT_SYSINFO_EHDR = (0x[0-9a-f]+)，.*\[vdso\] = ([0-9a-f]+)-', t)
check(m and int(m.group(1), 16) == int(m.group(2), 16), '辅助向量里的地址就是 [vdso] 那一段')
check('__vdso_clock_gettime' in t, 'vDSO 导出 __vdso_clock_gettime')
m = re.search(r'走 vDSO ([\d.]+) 纳秒，自己发 syscall ([\d.]+) 纳秒', t)
check(m and float(m.group(1)) < 100 and float(m.group(2)) > 300,
      'vDSO 的那条路不到一百纳秒，进内核的那条路三百纳秒以上')
PY
else note FAIL "x5 编译失败：$(tail -2 "$OUT/x5.err")"; fi
r=$(python3 - "$OUT/x5.out" <<'PY'
import sys
print(sum(1 for l in open(sys.argv[1], encoding='utf-8')))
PY
)
[ "$r" -ge 8 ] && note PASS "x5: 输出 $r 行" || note FAIL "x5: 输出只有 $r 行"

# ---- 正文与幻灯片里引用的代码必须与本目录的文件逐字一致
q=$(python3 check_quotes.py 2>&1)
[ -z "$q" ] && note PASS "正文与幻灯片引用的代码都与 code/ 逐字一致" \
  || note FAIL "有代码块与 code/ 对不上：$q"

p=$(grep -c '^PASS' <<<"$(cat /dev/null)" || true)
echo "通过 $ok 项，失败 $bad 项（另有 x5 的若干项由上面的 python 直接报出）"
[ "$bad" = 0 ]
