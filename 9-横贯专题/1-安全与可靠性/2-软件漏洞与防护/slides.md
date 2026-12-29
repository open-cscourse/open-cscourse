# 软件漏洞与防护

## 栈帧反向生长几何与返回地址覆写劫持
<!-- 大纲 内存破坏同源机理 -->

![](fig/stack_frame_overflow.svg){width=48%}

非内存安全系统语言将可写业务数组与保存的函数返回地址混置于同一虚拟地址空间，未限长写入越过数组末尾覆写返回地址并在 `ret` 时劫持指令流。

## 堆释放后使用与悬垂虚表指针劫持

![](fig/uaf_vptr_hijack.svg){width=48%}

动态堆对象释放归还后残留的悬垂指针仍指向原堆槽地址；分配器将该热槽位复用作可控缓冲区并覆盖首部虚表指针 `vptr` 后，虚函数调用即跳往恶意目标。

## 有符号长度转换与乘法截断回绕校验

::: {.并排 left=55%}
```python
    # 脆弱路径 仅做有符号上界比较，负数隐式转为 32 位无符号大整数
    naive_len_pass = req_len <= max_buf
    unsigned_copy_bytes = req_len & UINT32_MAX
    safe_len_pass = 0 <= req_len <= max_buf
```

```python
    # 脆弱路径 32 位无符号乘法溢出回绕导致分配小块却按原计数写入
    actual_needed_bytes = count * elem_size
    wrapped_alloc_bytes = actual_needed_bytes & UINT32_MAX
    mul_overflow = elem_size > 0 and count > (UINT32_MAX // elem_size)
```
:::

有符号负数隐式转为无符号巨量字节数或 32 位无符号乘法溢出回绕都会击穿缓冲区边界，必须施加非负双侧校验与整数除法前置防溢出守卫。

## 栈金丝雀哨兵与写异或执行页表防护
<!-- 大纲 多层内存防护与代码复用 -->

![](fig/canary_and_nx.svg){width=48%}

编译器在局部数组与控制指针间安插随机金丝雀哨兵字拦截连续栈覆盖，硬件页表不可执行位（NX 位）强制兑现写异或执行不变量以终结直接机器码注入。

## 返回导向编程小配件链式接力机理

![](fig/rop_gadget_chain.svg){width=48%}

在数据栈不可取指约束下，返回导向编程（ROP）搜集既有可执行代码页中以 `ret` 结尾的短指令小配件，以 `RSP` 充当虚拟程序计数器链式拼出系统调用。

## 多层返回栈防护与小配件链调度沙箱

::: {.并排 left=55%}
```python
    if canary is not None:
        observed_canary = struct.unpack_from("<Q", frame, buf_size)[0]
        if observed_canary != canary:
            return "BLOCKED_STACK_CANARY"

    target_rip = struct.unpack_from("<Q", frame, rip_off)[0]

    # 第四道防线 硬件影子栈独立比对返回地址
    if shadow_stack_enabled and target_rip != legit_ret_addr:
        return "BLOCKED_SHADOW_STACK"
```

```python
    if gadget_table and target_rip in gadget_table:
        trace: list[str] = []
        cursor = rip_off
        while cursor + 8 <= frame_len:
            addr = struct.unpack_from("<Q", frame, cursor)[0]
            if addr not in gadget_table:
                break
            mnem, pop_slots = gadget_table[addr]
            trace.append(mnem)
            cursor += 8 * (1 + pop_slots)
            if mnem == "syscall":
                break
        return "HIJACKED_ROP_" + "_".join(trace)
```
:::

栈金丝雀遭定点跳写或信息泄露回填后即失效，唯有启用硬件只读影子栈独立核对返回地址才能在 `ret` 出口彻底阻断小配件链劫持。

## 地址空间随机化位熵核算与泄露降熵

::: {.并排 left=55%}
```python
def evaluate_aslr_entropy(
    random_bits: int, leaked_bits: int = 0, probes_per_sec: float = 500.0
) -> dict[str, float | int]:
    """核算地址空间随机化的剩余有效熵、搜索空间规模与崩溃重启碰撞期望耗时。"""
    if random_bits < 0 or probes_per_sec <= 0.0:
        raise ValueError("随机位数与探测速率必须合法")
    eff_bits = max(0, random_bits - max(0, leaked_bits))
    space_size = 1 << eff_bits
    expected_trials = space_size
    median_trials = math.ceil(math.log(2.0) * space_size) if eff_bits > 0 else 1
    expected_seconds = expected_trials / probes_per_sec
```

| 架构与场景 | 有效熵 | 候选基址数 | 500 次/秒耗时 |
|---|---|---|---|
| 32 位共享库 | 16 位 | 65,536 | 131.07 秒 |
| 64 位共享库 | 28 位 | 268,435,456 | 6.21 天 |
| 泄露单枚指针 | 0 位 | 1 | 0.002 秒 |
:::

64 位系统将共享库随机基址空间扩大至两亿以上，但模块内部符号偏移固定，单次 8 字节指针泄露即可反推出精确基址令随机熵归零。

## 控制流完整性与硬件只读影子栈

![](fig/aslr_cfi_shadow_stack.svg){width=48%}

前向控制流完整性校验间接调用落点标记与函数类型签名等价类，后向硬件影子栈在调用与返回时双栈硬件比对，配合内存安全语言从源头收敛攻击面。

## 规范路径前缀约束与跨通道语法分离
<!-- 大纲 系统接口竞态与残留防护 -->

::: {.并排 left=55%}
```python
def resolve_confined_path(base_dir: str, user_rel_path: str) -> str | None:
    """规范化解析真实文件系统路径，拦截 ../ 目录遍历与指向根目录外的符号链接。"""
    if "\x00" in user_rel_path:
        return None
    real_base = os.path.realpath(base_dir)
    joined = os.path.join(real_base, user_rel_path.lstrip("/\\"))
    real_target = os.path.realpath(joined)
    if os.path.commonpath([real_base, real_target]) != real_base:
        return None
    return real_target
```

| 交互场景 | 脆弱单通道混拼 | 稳健通道分离接口 |
|---|---|---|
| 文件访问 | 字符串拼路径黑名单 | `realpath` 规范化前缀约束 |
| 数据库查询 | 拼接 SQL 改变语法树 | 参数化预编译冻结语法树 |
| 子进程执行 | 经外壳解释元字符 | `execve` 定长数组直传 |
:::

调用 `realpath` 展开软链接后再核验基准目录前缀可根除目录遍历，跨组件调用须严格贯彻控制语法与不可信外部数据的通道分离。

## 文件检查与使用竞态及句柄原子绑定

![](fig/toctou_fd_binding.svg){width=48%}

分两步调用 `access` 与 `open` 重复解析路径会被并发符号链接掉包击穿，应以单次无跟随打开取得文件描述符 `fd` 并将权限核验锁定在同一内核索引节点上。

## 两步路径竞态与无跟随句柄绑定实现

::: {.并排 left=55%}
```python
def vulnerable_access_then_open(
    vfs: MiniVFS, path: str, caller_uid: int, payload: bytes, race_hook=None
) -> str:
    """脆弱的两步路径调用，access 检查与 open 打开之间存在竞态替换窗口。"""
    checked = vfs.lookup(path, follow_symlink=True)
    if checked is None or checked.owner_uid != caller_uid:
        return "DENIED_AT_CHECK"
    if race_hook is not None:
        race_hook()
    opened = vfs.lookup(path, follow_symlink=True)
    if opened is None:
        return "ENOENT"
    opened.data[:] = payload
    return f"WROTE_INODE_{opened.inode_id}"
```

```python
def atomic_open_nofollow(
    vfs: MiniVFS, path: str, caller_uid: int, payload: bytes, post_open_hook=None
) -> str:
    """单次 O_NOFOLLOW 打开将句柄直接绑定至底层索引节点，根治路径重解析竞态。"""
    bound_inode = vfs.lookup(path, follow_symlink=False)
    if bound_inode is None:
        return "REJECTED_SYMLINK_OR_MISSING"
    if post_open_hook is not None:
        post_open_hook()
    # fstat(fd) 与 write(fd) 直接作用于已绑定的 bound_inode 对象
    if bound_inode.owner_uid != caller_uid:
        return "DENIED_FSTAT_OWNER"
    bound_inode.data[:] = payload
    return f"WROTE_INODE_{bound_inode.inode_id}"
```
:::

借 `O_NOFOLLOW` 在单次查找末端拒止软链接并直接对已绑定的 `bound_inode` 校验属主与写入，即可彻底免疫目录项并发重命名干扰。

## 结构体填充残留与死存储清零失效防护

![](fig/dse_and_remanence.svg){width=48%}

跨信任边界外发结构体前须整块清零以消除对齐空洞历史残留，擦除局部密钥必须调用带编译屏障的 `explicit_bzero` 或 `memset_s` 防止被死存储消除删去。
