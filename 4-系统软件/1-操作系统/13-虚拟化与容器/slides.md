# 虚拟化与容器

## 客户机内核跑在用户模式上，敏感指令自己陷下来

<!-- 大纲 虚拟机监控器原理 -->

![](fig/trap.svg){width=74%}

监控器持有每台客户机的虚拟特权状态，客户机碰它就陷入。Popek 与 Goldberg 在 1974 年给出的判据是敏感指令集合要是特权指令集合的子集；Robin 与 Irvine 在 2000 年查出早期 x86 有十七条敏感而不特权的指令，于是才有二进制翻译与半虚拟化两条出路。

## 影子页表与硬件两级页表各自的代价

<!-- 大纲 内存虚拟化 -->

![](fig/shadow.svg){width=76%}

影子页表把两张表合成一张，硬件仍只走四级，代价是客户机改表换表都要截获；硬件两级页表省掉全部截获，代价是最坏一次翻译 24 次访存。

## 气球驱动让客户机自己决定换哪一页

![](fig/balloon.svg){width=94%}

监控器自己挑页换出会与客户机的换页撞车，白做两趟。气球驱动只向客户机的页分配器要页，回收策略仍在客户机手里，本机的 `virtio_balloon` 就是它的 virtio 版本。

## 根模式与非根模式，一次来回八百拍

<!-- 大纲 硬件辅助与输入输出虚拟化 -->

::: 上下
![](fig/exit.svg){width=74%}

```c
  for (int n = 1;; n++) {
    ioctl(vcpu, KVM_RUN, 0);
    printf("第 %d 次退出：%s", n, reason(run->exit_reason));
```
:::

`/dev/kvm` 把这套硬件包成一组 `ioctl`，每次 `KVM_RUN` 返回就是一次退出。退出的代价逐代下降，减少退出次数因此成了性能工作的主线。

## 输入输出的四条路

![](fig/io.svg){width=100%}

从全模拟到单根多功能虚拟化，陷出越来越少，而隔离与共享越来越依赖设备自身。中间那两条是今天的主力：virtio 一批请求通知一次，直通把设备整块交出去并由输入输出内存管理单元限住它的直接存储器访问。

## 同一个进程，宿主机与容器里各有一个编号

<!-- 大纲 容器 -->

::: {.并排 left=50%}
![](fig/ns.svg){width=100%}

```c
  int flags = CLONE_NEWUSER | CLONE_NEWPID | CLONE_NEWNS | CLONE_NEWUTS |
              CLONE_NEWNET | CLONE_NEWIPC | SIGCHLD;
  pid_t pid = clone(child, stack + sizeof stack, flags, NULL);
```
:::

用户命名空间自 Linux 3.8 起不要特权，建成之后在它里面就有全部能力，别的几类于是也能一起建出来。实测宿主机上的进程号是 2383131，它自己 `getpid` 得到 1。

## 丢掉一项能力，同一件事就做不成了

::: 上下
![](fig/cap.svg){width=86%}

```c
  if (drop_cap(CAP_SYS_ADMIN)) perror("capset");
  errno = 0;
  int r = sethostname("box2", 4);
```
:::

超级用户的权力被拆成 41 项可以分别丢弃的能力。把 `CAP_SYS_ADMIN` 从有效集与许可集里清掉之后，刚才还成功的 `sethostname` 返回 −1 并给出 `EPERM`。

## 三层目录叠成一张视图

::: 上下
![](fig/overlay.svg){width=88%}

```sh
mount -t overlay overlay -o lowerdir=lower2:lower1,upperdir=upper,workdir=work merged
```
:::

上层优先，写一个下层来的文件会把整个文件复制上来，删一个下层来的文件只能在上层盖一个主次设备号都是 0 的字符设备当白障。容器镜像的每一层就是这样叠起来的。

## 启动一个容器与启动一台虚拟机

<!-- 大纲 代价对照与前沿 -->

![](fig/cost.svg){width=96%}

同样是跑一次 `/bin/true`，普通进程 1.01 毫秒，六类命名空间 1.93 毫秒，多出来的那一倍几乎全在网络命名空间上。虚拟机那一侧要先启动一个完整的客户机内核，它本身就占掉 83 MiB。

## 还剩多少个系统调用能打到宿主机内核

![](fig/isolate.svg){width=100%}

容器共用一个内核，内核的一个漏洞就是逃逸面；微虚拟机与用户态内核把这个接口收窄到几十个系统调用，代价分别是客户机内核的几十兆内存和每次系统调用多一次转发。
