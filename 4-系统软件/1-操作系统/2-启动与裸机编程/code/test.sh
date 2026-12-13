#!/usr/bin/env bash
# 各步裸机程序的编译与运行测试：bash test.sh
# qemu 一律用 timeout 包住，输出重定向到文件再比对，不依赖图形界面，也不会卡死。
set -u
cd "$(dirname "$0")"
GCC=riscv64-linux-gnu-gcc
OBJDUMP=riscv64-linux-gnu-objdump
READELF=riscv64-linux-gnu-readelf
QEMU=qemu-system-riscv64
OUT=${KEEP:-$(mktemp -d)}; mkdir -p "$OUT"
[ -n "${KEEP:-}" ] || trap 'rm -rf "$OUT"' EXIT
ok=0 bad=0
note() { if [ "$1" = PASS ]; then ok=$((ok+1)); else bad=$((bad+1)); fi; echo "$1 $2"; }

BASEFLAGS="-mabi=lp64 -mcmodel=medany -nostdlib -ffreestanding -Wl,--build-id=none -Wall -Wextra -Werror -O2"
NOPIE="-fno-pie -no-pie"

# 用链接脚本编一步：$1 输出名，$2 运行地址，$3 数据运行地址，其余是源文件
link() {
  local out=$1 base=$2 drun=$3; shift 3
  $GCC -march=rv64imac_zicsr $BASEFLAGS $NOPIE -T kernel.ld \
    -Wl,--defsym=BASE="$base" -Wl,--defsym=DATA_RUN="$drun" -o "$OUT/$out" "$@" 2>"$OUT/$out.err"
}

# 跑一步并把输出留在文件里：$1 可执行文件，$2 期望的退出码，其余是 qemu 选项
run() {
  local elf=$1 want=$2; shift 2
  timeout "${QT:-20}" $QEMU -machine virt -nographic -kernel "$OUT/$elf" "$@" >"$OUT/$elf.out" 2>&1
  local got=$?
  if [ "$want" != any ] && [ "$got" != "$want" ]; then
    note FAIL "$elf 的退出码是 $got，应为 $want"
    return 1
  fi
  return 0
}

has() { grep -qF "$2" "$OUT/$1.out" && note PASS "$1: $2" || note FAIL "$1: 输出里没有 $2"; }

# ---- 第 0 步：一条指令都不借别人的
$GCC -march=rv64imac $BASEFLAGS $NOPIE -Ttext=0x80000000 -o "$OUT/b0.elf" start0.S 2>"$OUT/b0.err" \
  || note FAIL "第 0 步编译失败：$(cat "$OUT/b0.err")"
n=$($READELF -SW "$OUT/b0.elf" | awk '$3==".text"{print $7}')
[ "$n" = 000036 ] && note PASS "第 0 步 .text 共 0x36 即 54 字节" || note FAIL "第 0 步 .text 是 0x$n 字节，应为 0x36"
i=$($OBJDUMP -d "$OUT/b0.elf" | sed -n '/<_start>:/,/<msg>:/p' | grep -cE '^[[:space:]]+[0-9a-f]+:')
[ "$i" = 10 ] && note PASS "第 0 步一共 10 条指令" || note FAIL "第 0 步是 $i 条指令，应为 10"
e=$($READELF -h "$OUT/b0.elf" | awk '/Entry point/{print $NF}')
[ "$e" = 0x80000000 ] && note PASS "第 0 步入口在 0x80000000" || note FAIL "第 0 步入口是 $e"
QT=5 run b0.elf 124 -bios none && has b0.elf "hello, bare metal"

# ---- 第 1 步：默认选项编出来的程序一个字也印不出来
$GCC -march=rv64imac $BASEFLAGS $NOPIE -Ttext=0x80000000 -o "$OUT/b1n.elf" start1.S b1.c
$GCC -march=rv64imac $BASEFLAGS      -Ttext=0x80000000 -o "$OUT/b1p.elf" start1.S b1.c
$OBJDUMP -d "$OUT/b1n.elf" | sed -n '/<_start>:/,/^$/p' >"$OUT/b1n.dis"
$OBJDUMP -d "$OUT/b1p.elf" | sed -n '/<_start>:/,/^$/p' >"$OUT/b1p.dis"
if grep -q 'auipc.*sp' "$OUT/b1n.dis" && grep -qE 'mv[[:space:]]+sp,sp|addi[[:space:]]+sp,sp' "$OUT/b1n.dis"; then
  note PASS "加 -no-pie：la sp 编成 auipc 加一次立即数加法"
else note FAIL "非 PIE 的 la sp 不是 auipc 加 addi"; fi
if grep -qE 'ld[[:space:]]+sp,-?[0-9]+\(sp\)' "$OUT/b1p.dis"; then
  note PASS "不加 -no-pie：la sp 编成 auipc 加一次从全局偏移表读取"
else note FAIL "PIE 的 la sp 不是从表里读"; fi
grep -q R_RISCV_RELATIVE <<<"$($READELF -r "$OUT/b1p.elf")" \
  && note PASS "PIE 的全局偏移表项上挂着一条 R_RISCV_RELATIVE" || note FAIL "PIE 里没有 R_RISCV_RELATIVE"
QT=5 run b1n.elf 124 -bios none && has b1n.elf "hello from C"
QT=5 run b1p.elf 124 -bios none
if grep -q hello "$OUT/b1p.elf.out"; then note FAIL "PIE 的那一版居然印出了东西"
else note PASS "PIE 的那一版一个字也印不出来"; fi
timeout 5 $QEMU -machine virt -nographic -bios none -kernel "$OUT/b1p.elf" -d int -D "$OUT/int.log" >/dev/null 2>&1
if head -1 "$OUT/int.log" | grep -q 'desc=fault_store'; then
  note PASS "PIE 的那一版第一次压栈就是存数访问异常：$(head -1 "$OUT/int.log" | grep -o 'tval:[0-9a-fx]*')"
else note FAIL "PIE 的那一版没有在压栈时触发存数异常：$(head -1 "$OUT/int.log")"; fi

# ---- 第 2 步：三样例程之上的 printf 与 malloc
$GCC -march=rv64imac $BASEFLAGS $NOPIE -Ttext=0x80000000 -o "$OUT/b2.elf" start2.S b2.c uart.c lib.c
run b2.elf 0 -bios none
has b2.elf "a[63] = 3969"
has b2.elf "间隔 256 字节"
has b2.elf "十六进制 beef deadbeef，字符 Z，字符串 ok"
# halt 把退出码交到外面：写 0x3333 加上左移十六位的状态码
sed 's/halt(0)/halt(7)/' b2.c >"$OUT/b2x.c"
$GCC -march=rv64imac $BASEFLAGS $NOPIE -I. -Ttext=0x80000000 -o "$OUT/b2x.elf" start2.S "$OUT/b2x.c" uart.c lib.c
run b2x.elf 7 -bios none && note PASS "halt(7) 让 qemu 以 7 退出"

# ---- 第 3 步：链接脚本安排布局，运行地址与加载地址分家
link b3.elf 0x80000000 0x80100000 start3.S b3.c uart.c lib.c || note FAIL "第 3 步链接失败"
lma=$($READELF -lW "$OUT/b3.elf" | awk '$3=="0x0000000080100000"{print $4}')
case "$lma" in 0x00000000800*) note PASS "数据段的虚拟地址 0x80100000，物理地址字段 $lma";;
  *) note FAIL "数据段的物理地址字段是 $lma";; esac
run b3.elf 0 -bios none
has b3.elf "initialised = 1234  zeroed[255] = 0"
has b3.elf "data   运行 0x0000000080100000 装载 $lma"
# 换一个运行地址重链一次，布局整体平移
link b3b.elf 0x80000000 0x80200000 start3.S b3.c uart.c lib.c
run b3b.elf 0 -bios none
has b3b.elf "data   运行 0x0000000080200000"
# 把整个映像挪到 0x80200000，没有固件时硬件够不到它
link b3c.elf 0x80200000 0x80300000 start3.S b3.c uart.c lib.c
QT=5 run b3c.elf 124 -bios none
grep -q "step 3" "$OUT/b3c.elf.out" && note FAIL "挪到 0x80200000 之后居然还能跑起来" \
  || note PASS "没有固件时映像必须落在 0x80000000，挪开就起不来"

# ---- 第 4 步：真正的启动过程，固件在前面
link b4.elf 0x80200000 0x80300000 start3.S b4.c sbi.c lib.c || note FAIL "第 4 步链接失败"
run b4.elf 0
has b4.elf "OpenSBI"
has b4.elf "Domain0 Next Address        : 0x0000000080200000"
has b4.elf "入口     0x0000000080200000"
has b4.elf "a0 hart  0"
has b4.elf "a1 dtb   0x0000000087e00000  magic edfe0dd0"
has b4.elf "satp 0x0000000000000000"
has b4.elf "SBI 版本 2.0"
has b4.elf "扩展 SRST 1  DBCN 1  HSM 1"

# ---- 第 5 步：设备树
link b5.elf 0x80200000 0x80300000 start3.S b5.c sbi.c lib.c fdt.c || note FAIL "第 5 步链接失败"
run b5.elf 0
has b5.elf "model        riscv-virtio,qemu"
has b5.elf "stdout-path  /soc/serial@10000000"
has b5.elf "内存         0x0000000080000000 长 128 MiB"
has b5.elf "串口         0x0000000010000000 窗口 256 字节"
has b5.elf "固件保留     0x0000000080000000 .. 0x0000000080060000"
has b5.elf "hart 数      1"
# 换一台机器，同一份内核问出不同的答案
run b5.elf 0 -smp 4 -m 256M
has b5.elf "内存         0x0000000080000000 长 256 MiB"
has b5.elf "hart 数      4"

# ---- 第 6 步：最小系统
link b6.elf 0x80000000 0x80100000 start6.S b6.c uart.c lib.c fdt.c || note FAIL "第 6 步链接失败"
run b6.elf 0 -bios none -smp 4
has b6.elf "启动 hart 0"
has b6.elf "4 个 hart"
has b6.elf "串口 0x0000000010000000，输入时钟 3686400 Hz，分频 2"
has b6.elf "最小系统到此为止"
run b6.elf 0 -bios none -smp 8 -m 1G
has b6.elf "8 个 hart"
has b6.elf "内存 0x0000000080000000 .. 0x00000000c0000000"

# ---- 正文与幻灯片里引用的代码必须与本目录的文件逐字一致
q=$(python3 check_quotes.py 2>&1)
[ -z "$q" ] && note PASS "正文与幻灯片引用的代码都与 code/ 逐字一致" \
  || note FAIL "有代码块与 code/ 对不上：$q"

echo "通过 $ok 项，失败 $bad 项"
[ "$bad" = 0 ]
