#!/bin/sh
# 控制组的进程数控制器：先读出本进程所在控制组的 pids.* 几项，再试着新建一个子组。
# 新建和改限额都要对控制组目录有写权限，普通用户没有，这一步只报出失败的原因。
set -u
CG=/sys/fs/cgroup$(cut -d: -f3 /proc/self/cgroup | head -1)
echo "本进程所在的控制组深度为 $(cut -d: -f3 /proc/self/cgroup | head -1 | tr -cd / | wc -c) 层"
echo "可用的控制器：$(cat "$CG/cgroup.controllers" 2>/dev/null)"
for f in pids.max pids.current pids.peak pids.events; do
  [ -r "$CG/$f" ] && echo "  $f = $(tr '\n' ' ' < "$CG/$f")"
done
if mkdir "$CG/probe" 2>/dev/null; then
  echo 16 > "$CG/probe/pids.max"
  echo "新建子组成功，pids.max 已设为 $(cat "$CG/probe/pids.max")"
  rmdir "$CG/probe"
else
  echo "跳过设限额：在本控制组下新建子组被拒绝，$(mkdir "$CG/probe" 2>&1 | sed 's/.*: //')。"
  echo "需要 root，或者由 systemd 的 Delegate= 把这棵子树的属主交给本用户。"
fi
