#!/usr/bin/env python3
"""量一台虚拟机的启动代价。用 qemu 启动本机自己的内核和初始内存盘，把初始化进程
换成 /bin/true：它一返回，内核就因为初始化进程退出而恐慌，加上 panic=-1 与
-no-reboot，qemu 随即结束，前后两个时刻之差就是从加电到跑起用户代码的时间。
本机读不到 /dev/kvm，qemu 只能逐条翻译客户机指令，所以这个时间是纯软件路线的量级，
不是硬件辅助虚拟化的量级；客户机内核自己报出的那几个数不受翻译速度影响。"""
import os
import re
import resource
import subprocess
import sys
import time

rel = os.uname().release
kern, initrd = f"/boot/vmlinuz-{rel}", f"/boot/initrd.img-{rel}"
mib = int(sys.argv[1]) if len(sys.argv) > 1 else 512
if not (os.access(kern, os.R_OK) and os.access(initrd, os.R_OK)):
    print(f"跳过：读不到 {kern} 或 {initrd}，需要能读 /boot 的权限")
    sys.exit(0)

cmd = ["qemu-system-x86_64", "-nographic", "-no-reboot", "-smp", "1",
       "-m", str(mib), "-kernel", kern, "-initrd", initrd,
       "-append", "console=ttyS0 panic=-1 rdinit=/bin/true"]
before = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss
t0 = time.monotonic()
p = subprocess.run(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                   stderr=subprocess.STDOUT, timeout=900)
wall = time.monotonic() - t0
rss = max(resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss, before)
log = p.stdout.decode("utf-8", "replace")

stamp = [float(m) for m in re.findall(r"^\[\s*([0-9.]+)\]", log, re.M)]
mem = re.search(r"Memory: (\d+)K/(\d+)K available", log)
init = re.search(r"^\[\s*([0-9.]+)\] Run /bin/true as init process", log, re.M)
print(f"给客户机 {mib} MiB：宿主机上耗时 {wall:.2f} 秒，qemu 进程峰值常驻 {rss // 1024} MiB")
if stamp:
    print(f"客户机内核自己记的时刻：第一条 {stamp[0]:.3f} 秒，最后一条 {stamp[-1]:.3f} 秒"
          + (f"，跑起初始化进程是 {float(init.group(1)):.3f} 秒" if init else ""))
if mem:
    total, avail = int(mem.group(2)), int(mem.group(1))
    print(f"客户机内核报出 {total} KiB 内存里有 {avail} KiB 可供用户使用，"
          f"内核自己占掉 {(total - avail) // 1024} MiB")
