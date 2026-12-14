#!/bin/sh
# 本机自己就是一台虚拟机，这一步把能读到的证据列出来：处理器特性里的客户机标志、
# 有没有可以再嵌套一层的虚拟化扩展、固件报出的厂商，以及挂在 virtio 总线上的设备。
set -u
F=$(grep -m1 '^flags' /proc/cpuinfo | cut -d: -f2-)
has() { case " $F " in *" $1 "*) echo 有;; *) echo 无;; esac; }
echo "hypervisor 标志：$(has hypervisor)（置位说明本机运行在监控器之下）"
echo "vmx（Intel VT-x）：$(has vmx)；svm（AMD-V）：$(has svm)；ept：$(has ept)"
echo "/dev/kvm：$([ -e /dev/kvm ] && echo 存在 || echo 不存在)"
echo "固件报出的厂商与机型：$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null) / $(cat /sys/class/dmi/id/product_name 2>/dev/null)"
for d in /sys/bus/virtio/devices/*/; do
  [ -d "$d" ] || continue
  echo "  $(basename "$d") 设备号 $(cat "$d/device") 驱动 $(basename "$(readlink "$d/driver" 2>/dev/null)" 2>/dev/null)"
done
