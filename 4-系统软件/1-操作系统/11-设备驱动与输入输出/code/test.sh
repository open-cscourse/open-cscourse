#!/usr/bin/env bash
# 本小节全部代码的编译与运行测试：bash test.sh
# 裸机那几步在 qemu 上跑，一律用 timeout 包住并把输出重定向到文件再比对；
# 本机那几步直接编译运行，只读设备、只在给定的临时文件上写。
set -u
cd "$(dirname "$0")"
GCC=riscv64-linux-gnu-gcc
QEMU=qemu-system-riscv64
OUT=${KEEP:-$(mktemp -d)}; mkdir -p "$OUT"
ok=0 bad=0
note() { if [ "$1" = PASS ]; then ok=$((ok+1)); else bad=$((bad+1)); fi; echo "$1 $2"; }

# ---------------- 裸机部分 ----------------
# 一条指令算一拍，周期的读数完全可复现；virtio 按 1.0 以后的规范工作而不是旧版布局。
FLAGS="-march=rv64imac_zicsr -mabi=lp64 -mcmodel=medany -nostdlib -ffreestanding
       -Wl,--build-id=none -Wall -Wextra -Werror -O2 -fno-pie -no-pie -T kernel.ld"
QOPT="-machine virt -nographic -bios none -icount shift=0"
VOPT="-global virtio-mmio.force-legacy=false"

build() { local o=$1; shift; $GCC $FLAGS -o "$OUT/$o" start.S lib.c "$@" 2>"$OUT/$o.err" \
  || { note FAIL "$o 编译失败：$(grep -v 'LOAD segment' "$OUT/$o.err" | head -2)"; return 1; }; }

run() { local o=$1; shift; timeout 30 $QEMU $QOPT "$@" -kernel "$OUT/$o" >"$OUT/$o.out" 2>&1
  local e=$?; [ "$e" = 0 ] || note FAIL "$o 的退出码是 $e，应为 0"; }

has() { grep -qF "$2" "$OUT/$1.out" && note PASS "$1：$2" || \
  note FAIL "$1 的输出里没有“$2”，实际是：$(tail -3 "$OUT/$1.out" | tr '\n' ' ')"; }

dd if=/dev/zero of="$OUT/disk.img" bs=1M count=8 status=none
DRIVE="-drive file=$OUT/disk.img,if=none,format=raw,id=hd0 -device virtio-blk-device,drive=hd0"

# 第 0 步：轮询。56 个字节各读一次状态寄存器，每字节 11 拍。
build d0.elf d0.c && { run d0.elf
  has d0.elf "字节 56，状态寄存器读 56 次，占 621 拍，每字节 11 拍"
  has d0.elf "发完之后 LSR = 0x60，第 5 位是 1"
  has d0.elf "分频 2，波特率 115200，一个字节 10 个位时间共 86805 纳秒"; }

# 第 1 步：中断。同一串字符要 57 次中断、6400 拍，主程序一圈也没转成。
build d1.elf d1.c && { run d1.elf
  has d1.elf "字节 56，中断 57 次，总共 6400 拍，其中处理函数占 1817 拍"
  has d1.elf "每次中断 31 拍，每字节 114 拍，主程序在这期间转了 0 圈"; }

# 第 2 步：直接存储器访问。三个描述符一条链，驱动自己只花几十拍。
build d2.elf d2.c virtio.c && { run d2.elf $VOPT $DRIVE
  has d2.elf "块设备在槽位 7，基地址 0x0000000010008000，中断号 8，容量 16384 个扇区共 8 MiB"
  has d2.elf "队列最多 1024 项，本驱动用 8 项"
  has d2.elf "下发一条请求占 58 拍：描述符 0 是 16 字节的头部，1 是 4096 字节的数据，2 是 1 字节的状态"
  has d2.elf "回收占 25 拍：状态字节 0，已用环记下设备写了 4097 字节，两个环的 idx 都是 1"
  has d2.elf "64 条请求搬 262144 字节，驱动自己占 4928 拍，每条 77 拍"
  has d2.elf "通知 64 次，下发描述符 192 个，每字节 0 拍的千分之 18"
  has d2.elf "每条请求的驱动开销从 77 拍变成 94 拍"; }

# 第 3 步：函数指针表。同一段上层代码接三个设备。
build d3.elf d3.c virtio.c && { run d3.elf $VOPT $DRIVE
  has d3.elf "1 号设备 disk，块设备，粒度 4096 字节，大小 8388608"
  has d3.elf "把它读回来：4096 字节，头 59 个字节 一致"
  has d3.elf "磁盘上读 100 字节返回 -1，从偏移 1 读一块返回 -1"
  has d3.elf "控制台读 8 字节返回 0，从偏移 12345 读 8 字节返回 0"
  has d3.elf "一千次查表分派 18004 拍，一千次逐个判断 16002 拍"; }

# 第 6 步：中断风暴。批量化把中断次数压到十二分之一，代价是处理函数变长六倍。
build d4.elf d4.c && { run d4.elf
  has d4.elf "一字节一中断：69 字节 70 次中断，共 7929 拍，处理函数 2586 拍，最长一次 40 拍，主程序 0 圈"
  has d4.elf "一次灌 16 字节：69 字节 6 次中断，共 1596 拍，处理函数 1118 拍，最长一次 247 拍"
  has d4.elf "轮询：69 字节读状态 69 次，共 697 拍"
  has d4.elf "一次中断共 113 拍，其中处理函数本体 36 拍，进出陷入 77 拍"
  has d4.elf "每字节：一字节一中断 114 拍，一次灌 16 字节 23 拍，轮询 10 拍"; }

# ---------------- 本机部分 ----------------
HFLAGS="-std=c11 -O2 -Wall -Wextra -Werror"
# 测试文件必须落在要测的那个块设备上。/tmp 在很多机器上是内存文件系统，
# 放在那里 O_DIRECT 也读不到设备，所以默认放在家目录下，可以用 OC_IO_DIR 改。
IODIR=${OC_IO_DIR:-$HOME/.cache/oc-io-test}
mkdir -p "$IODIR"
case "$(df -T "$IODIR" | tail -1 | awk '{print $2}')" in
  tmpfs|ramfs) note FAIL "$IODIR 在内存文件系统上，本机的块设备实验测不到真设备";;
esac
BIG="$IODIR/big.bin"
trap 'rm -f "$BIG" "$IODIR/tmp.bin"; rmdir "$IODIR" 2>/dev/null; [ -n "${KEEP:-}" ] || rm -rf "$OUT"' EXIT
hbuild() { gcc $HFLAGS -o "$OUT/$1" "$1.c" ${2:-} 2>"$OUT/$1.err" \
  || { note FAIL "$1 编译失败：$(head -2 "$OUT/$1.err")"; return 1; }; }
hhas() { grep -qE "$2" "$OUT/$1.out" && note PASS "$1：$2" || \
  note FAIL "$1 的输出里没有匹配 $2 的行"; }

# 终端：同一个字符设备，中间多一层行规程
if hbuild h3 -lutil; then
  "$OUT/h3" >"$OUT/h3.out" 2>&1 || note FAIL "h3 没有正常结束"
  hhas h3 '伪终端的默认属性：ICANON=1 ECHO=1 ISIG=1 OPOST=1 ONLCR=1'
  hhas h3 '擦除字符是 0x7f，中断字符是 0x03，文件结尾字符是 0x04'
  hhas h3 '规范模式下写 hi 与换行，另一端读到 共 4 字节：hi.r.n'
  hhas h3 '规范模式下送 a b 退格 c 换行，程序读到 共 3 字节：ac.n'
  hhas h3 '原始模式下写 hi 与换行，另一端读到 共 3 字节：hi.n'
  hhas h3 '原始模式下送 a b 退格 c，程序读到 共 4 字节：ab.x7fc'
  hhas h3 '用 ioctl 设成 24 行 80 列之后再问，答的是 24 行 80 列'
fi

# 块设备：请求次序与大小。数字随这台虚拟盘的负载波动，只钉住结构性的结论。
if hbuild h4 -lpthread; then
  "$OUT/h4" "$BIG" sda >"$OUT/h4.out" 2>&1 || note FAIL "h4 没有正常结束"
  hhas h4 '^设备 sda：rotational=1 逻辑块 512 物理块 4096 单条请求上限 256 KiB'
  # 顺序比随机快，而且一次读得越大每字节越便宜
  python3 - "$OUT/h4.out" <<'PY' || note FAIL "h4 的顺序与随机、大块与小块的关系不成立"
import re, sys
t = open(sys.argv[1], encoding='utf-8').read()
m = re.search(r'顺序 ([\d.]+) 微秒一次共 ([\d.]+) MiB/s，随机 ([\d.]+) 微秒一次', t)
assert m and float(m.group(3)) > 2 * float(m.group(1)), m and m.groups()
sizes = dict((int(a), float(b)) for a, b in re.findall(r'一次读\s+(\d+) KiB，128 次：[\d.]+ 微秒一次，([\d.]+) MiB/s', t))
assert set(sizes) == {4, 16, 64, 256}, sizes
assert sizes[256] > 10 * sizes[4], sizes
PY
  note PASS "h4：随机读比顺序读慢一倍以上，256 KiB 的请求比 4 KiB 的快十倍以上"
  # 相邻的 256 次读到了设备上变成几十次以内，散开的仍是两百多次
  python3 - "$OUT/h4.out" <<'PY' || note FAIL "h4 测出的相邻与散开的设备请求数不对"
import re, sys
t = open(sys.argv[1], encoding='utf-8').read()
m = re.search(r'相邻时设备上做了 (\d+) 次读、(\d+) 个扇区.*?散开时 (\d+) 次读', t, re.S)
assert m, t
adj, sec, sca = int(m.group(1)), int(m.group(2)), int(m.group(3))
assert adj <= 40 and sca >= 200 and sec >= 2048, m.groups()
PY
  note PASS "h4：相邻的 256 次读在设备上合成几十次以内，散开的仍是两百多次"
  hhas h4 '两次里块层自己合并掉的读请求分别是 0 次和 0 次'
  hhas h4 '先来先服务 3460，最短寻道 1375，电梯 1335，循环扫描 1978'
  hhas h4 '最短寻道：服务了 1000 个近处请求之后，990 柱面上那一个仍然没有被处理'
fi

# 虚拟文件系统：同一组系统调用落在四类对象上
if hbuild h5; then
  "$OUT/h5" "$IODIR/tmp.bin" >"$OUT/h5.out" 2>&1 || note FAIL "h5 没有正常结束"
  hhas h5 '普通文件：read 返回 16，lseek 返回 16'
  hhas h5 '字符设备 /dev/zero：read 返回 64，lseek 返回 0'
  hhas h5 '管道的读端：read 返回 5，lseek 返回 -1，错误是 Illegal seek'
  hhas h5 '伪文件 /proc/uptime：read 返回 22，lseek 返回 22'
  hhas h5 '/dev/null      字符设备，主设备号 1 次设备号 3，大小 0，驱动 mem'
  hhas h5 '/dev/sda       块设备，主设备号 8 次设备号 0，大小 0，驱动 sd'
  hhas h5 '/dev/zero 读出来 全是零'
  hhas h5 'stat 报出的大小是 0，两次 read 各返回 22 和 22 个字节'
  hhas h5 '内容变了'
  hhas h5 '比上一次更晚'
  hhas h5 '指向 pipe:'
fi

# 中断：一次块设备请求对应几次中断
if hbuild h6; then
  "$OUT/h6" "$BIG" >"$OUT/h6.out" 2>&1 || note FAIL "h6 没有正常结束"
  # 这条线上也有系统里别的进程的请求，所以只钉住量级：一次请求对应一次左右的中断
  python3 - "$OUT/h6.out" <<'PZ' || note FAIL "h6 测出的每次请求的中断数不在一次上下"
import re, sys
m = re.search(r'每次请求 ([\d.]+) 次', open(sys.argv[1], encoding='utf-8').read())
assert m and 0.8 <= float(m.group(1)) <= 3.0, m and m.group(1)
PZ
  note PASS "h6：一次块设备请求对应一次左右的中断"
  hhas h6 '空闲一秒：本地计时器中断 [0-9]+ 次'
fi

# ---------------- 引用的代码必须与 code/ 逐字一致 ----------------
q=$(python3 check_quotes.py 2>&1)
[ -z "$q" ] && note PASS "正文与幻灯片引用的代码都与 code/ 逐字一致" \
  || note FAIL "有代码块与 code/ 对不上：$q"

echo "通过 $ok 项，失败 $bad 项"
[ "$bad" = 0 ]
