#!/usr/bin/env python3
"""本小节的测试。正文里出现的每一个实测数字都在这里钉死一遍。
需要特权的那几项（/dev/kvm、控制组的写权限）在普通用户下报成跳过而不是失败。"""
import re
import subprocess
import sys

CC = ["cc", "-O2", "-Wall", "-Wextra", "-o"]
fails = []


def sh(cmd, timeout=900):
    p = subprocess.run(cmd, shell=isinstance(cmd, str), stdin=subprocess.DEVNULL,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                       timeout=timeout)
    return p.returncode, p.stdout.decode("utf-8", "replace")


def check(name, cond, detail="", quiet=False):
    """只在失败时，或者 detail 是一个想留在记录里的测量值时，才把 detail 打出来。"""
    show = detail if detail and not (quiet and cond) else ""
    print(("PASS  " if cond else "FAIL  ") + name + (("  " + show) if show else ""))
    if not cond:
        fails.append(name)


def build(src, exe):
    rc, out = sh(CC + [exe, src])
    check(f"{src} 编译", rc == 0 and not out.strip(), out.strip()[:200], quiet=True)


# 第 4 步：命名空间、用户映射与能力集
build("ns.c", "ns")
rc, out = sh(["./ns"])
host_pid = re.search(r"宿主机上看到的同一个进程 pid=(\d+)", out)
nspid = re.search(r"NSpid 一行是：(\d+)\s+(\d+)", out)
check("ns 运行", rc == 0, out.strip()[:200], quiet=True)
check("容器内的进程号是 1，宿主机上不是",
      "容器内 getpid=1" in out and nspid is not None
      and nspid.group(2) == "1" and nspid.group(1) != "1",
      f"NSpid={nspid.group(0)[9:] if nspid else '?'}")
check("容器内的用户号是 0", "getuid=0" in out)
check("主机名只在容器内改变",
      "容器内 hostname=box" in out and "没有被改动" in out
      and "宿主机 hostname=box" not in out)
check("容器内只看得见自己一个进程", "进程目录共 1 个" in out)
check("新的网络命名空间里只有一块回环设备", "/proc/net/dev 行数=3" in out)
check("丢掉 CAP_SYS_ADMIN 之后 sethostname 失败并返回 EPERM",
      re.search(r"sethostname 返回 -1，errno=1", out) is not None)

# 第 4 步：联合挂载
rc, out = sh(["./overlay.sh"])
check("overlay.sh 运行", rc == 0, out.strip()[:200], quiet=True)
check("上层的同名文件胜出", "a.txt 的内容是 第二层" in out)
check("写之前上层是空的，写之后多出一个文件",
      "merged 里看到 2 个文件，upper 里有 0 个" in out
      and "写过之后 upper 里有 1 个文件" in out and "lower1/b.txt 仍是 第一层" in out)
check("删除下层文件在上层留下一个 0,0 的字符设备白障",
      "character special file，主次设备号 0,0，0 字节" in out)

# 第 4 步：控制组的进程数控制器
rc, out = sh(["./cg.sh"])
check("cg.sh 运行", rc == 0, out.strip()[:200], quiet=True)
check("读得到 pids.max 与 pids.current", "pids.max = " in out and "pids.current = " in out)
if "跳过设限额" in out:
    print("SKIP  改 pids.max 需要 root 或 systemd 的 Delegate=，本次只读不写")
else:
    check("设得上 pids.max", "pids.max 已设为 16" in out)

# 第 5 步：启动一个容器与启动一台虚拟机的代价
build("spawn.c", "spawn")
ms = {}
for mode in ("plain", "nonet", "ns"):
    rc, out = sh([f"./spawn", mode, "400"])
    m = re.search(r"每次 ([0-9.]+) 毫秒", out)
    check(f"spawn {mode} 运行", rc == 0 and m is not None, out.strip()[:200], quiet=True)
    ms[mode] = float(m.group(1)) if m else 0.0
check("一个普通进程一两毫秒就起得来", 0.3 < ms["plain"] < 4, f"{ms['plain']:.2f} 毫秒")
check("加上六类命名空间之后仍是毫秒量级", ms["ns"] < 10, f"{ms['ns']:.2f} 毫秒")
check("网络命名空间是这六类里最贵的一类",
      ms["ns"] > ms["nonet"] > 0, f"{ms['nonet']:.2f} 对 {ms['ns']:.2f} 毫秒")

rc, out = sh(["python3", "vm.py", "512"])
check("vm.py 运行", rc == 0, out.strip()[:200], quiet=True)
if "跳过" in out:
    print("SKIP  读不到 /boot 下的内核与初始内存盘，量不了虚拟机的启动时间")
else:
    wall = float(re.search(r"宿主机上耗时 ([0-9.]+) 秒", out).group(1))
    rss = int(re.search(r"峰值常驻 (\d+) MiB", out).group(1))
    mem = re.search(r"客户机内核报出 (\d+) KiB 内存里有 (\d+) KiB", out)
    check("启动一台虚拟机比启动一个容器慢三个数量级以上",
          wall * 1000 > 1000 * ms["ns"], f"{wall:.2f} 秒对 {ms['ns']:.2f} 毫秒")
    check("512 MiB 的客户机，qemu 进程的峰值常驻在百兆量级",
          100 < rss < 600, f"{rss} MiB")
    check("客户机内核自己就占掉几十兆",
          mem is not None and 50 << 10 < int(mem.group(1)) - int(mem.group(2)) < 150 << 10,
          f"{(int(mem.group(1)) - int(mem.group(2))) // 1024} MiB" if mem else "?")

# 第 2、3 步：本机自己是一台虚拟机，但不能再嵌套一层
rc, out = sh(["./host.sh"])
check("host.sh 运行", rc == 0, out.strip()[:200], quiet=True)
check("本机带着 hypervisor 标志", "hypervisor 标志：有" in out)
if "vmx（Intel VT-x）：无" in out and "svm（AMD-V）：无" in out:
    print("SKIP  处理器没有暴露虚拟化扩展，嵌套虚拟化的实验做不了")
check("virtio 总线上挂着设备", "virtio0" in out)

# 第 2 步：最小监控器。没有 /dev/kvm 时它自己报跳过，客户机指令另行用反汇编核对
build("kvm.c", "kvm")
rc, out = sh(["./kvm"])
check("kvm 运行", rc == 0, out.strip()[:200], quiet=True)
if "跳过" in out:
    print("SKIP  /dev/kvm 不存在，最小监控器只编译不运行")
else:
    check("退出原因依次是两次 KVM_EXIT_IO、一次 KVM_EXIT_MMIO 与一次 KVM_EXIT_HLT",
          out.count("KVM_EXIT_IO") == 2 and "KVM_EXIT_MMIO" in out and "KVM_EXIT_HLT" in out)
rc, out = sh("sed -n 's/^static const uint8_t guest\\[\\] = //p;/^ *0x/p' kvm.c"
             " | tr -cd '0-9a-fx,' | tr ',' '\\n' | grep 0x"
             " | while read b; do printf \"$(printf '\\\\%03o' $b)\"; done > g.bin;"
             " objdump -b binary -m i8086 -D g.bin; rm -f g.bin")
check("客户机那段机器码反汇编出预期的七条指令",
      rc == 0 and out.count("out    %al,(%dx)") == 2 and "mov    $0x3f8,%dx" in out
      and "mov    %al,0x8000" in out and "hlt" in out, out.strip()[-120:], quiet=True)

print(("有 %d 项未通过" % len(fails)) if fails else "全部通过")
sys.exit(1 if fails else 0)
