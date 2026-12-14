#!/bin/sh
# 联合挂载实测：两层只读目录叠上一层可写目录，看同名文件谁胜出、改动落在哪里、
# 删除下层文件时上层留下什么。挂载要在自己的挂载命名空间里做，没有特权时先用
# 用户命名空间换一个身份，自 Linux 5.11 起普通用户也可以在里面挂载 overlayfs。
set -e
if [ "$1" != inner ]; then
  exec unshare --user --map-root-user --mount --propagation private "$0" inner
fi
D=$(mktemp -d)
cd "$D"
mkdir lower1 lower2 upper work merged
echo "第一层" > lower1/a.txt
echo "第一层" > lower1/b.txt
echo "第二层" > lower2/a.txt            # 与 lower1 同名，看哪一层胜出
mount -t overlay overlay -o lowerdir=lower2:lower1,upperdir=upper,workdir=work merged

echo "merged/a.txt 的内容是 $(cat merged/a.txt)"
echo "merged 里看到 $(ls merged | wc -l) 个文件，upper 里有 $(ls upper | wc -l) 个"
echo "改第一层来的 b.txt" > merged/b.txt  # 写时复制：整个文件先被复制到 upper
echo "写过之后 upper 里有 $(ls upper | wc -l) 个文件，lower1/b.txt 仍是 $(cat lower1/b.txt)"
rm merged/a.txt                          # 删不掉下层的文件，只能在上层盖一个白障
echo "删除之后 merged 里剩 $(ls merged | wc -l) 个文件，upper/a.txt 成了 $(stat -c '%F，主次设备号 %t,%T，%s 字节' upper/a.txt)"
umount merged
cd /
rm -rf "$D"
