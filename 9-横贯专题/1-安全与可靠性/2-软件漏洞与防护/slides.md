# 软件漏洞与防护

## 本节逻辑脉络与核心问题

<!-- 大纲 缓冲区溢出与代码注入 -->

![](fig/roadmap.svg){width=74%}

承接第 9.1.1 节信任边界与威胁模型，本节依次剖析内存破坏同源机理、多层内存防护与返回导向编程博弈，以及操作系统接口与残留数据漏洞。

## 调用栈帧排布、线性溢出注入与同源内存破坏家族

![](fig/stack_overflow_int.svg){width=74%}

调用栈向低地址生长而局部数组向高地址连续递增写入，未限长拷贝越过数组末尾覆写返回地址劫持控制流；堆释放后重用与格式化串共享混放病根。

## 有符号长度隐式提升与 32 位乘法截断溢出核验

::: {.并排 left=48%}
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

有符号负数 `-16` 绕过单侧上界判断后转为无符号巨数；`0x10000004 * 16` 模 $2^{32}$ 截断仅分 `64B` 小块却写入逾 `4 GiB`。

## 写异或执行防护与返回导向编程小配件链式接力

<!-- 大纲 内存攻击防护与返回导向编程 -->

![](fig/mitigation_rop_cfi.svg){width=74%}

页表 `NX` 位禁止在栈与堆页取指终结直接代码注入；返回导向编程以 `RSP` 充当虚拟程序计数器，串联既有 `R-X` 代码段小配件实现任意调用。

## 多层返回栈防护判定与小配件链式调度沙箱

::: {.并排 left=48%}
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

栈金丝雀拦截连续覆盖却怕信息泄露回填；硬件只读影子栈在 `ret` 时双栈独立核对返回地址，直接阻断伪造 ROP 栈链。

## 32 位与 64 位地址空间随机化位熵及泄露降熵核算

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

每秒 `500` 次探测下，32 位 `16 bit` 随机熵期望 `131` 秒即被撞破，64 位 `28 bit` 需 `6.21` 天；但单次指针泄露即令全局随机熵归零。

## 文件竞态窗口、跨通道注入与残留数据死存储陷阱

<!-- 大纲 路径、竞态与残留数据漏洞 -->

![](fig/toctou_path_remanence.svg){width=74%}

两步路径调用留出符号链接替换时间窗；SQL 与命令拼接混同数据与语法通道；末尾普通 `memset` 易被死存储消除删去，须调 `explicit_bzero`。

## 真实路径规范化前缀约束与无跟随句柄原子绑定

::: {.并排 left=50%}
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

```python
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

`realpath` 彻底展开回退与软链后核验根目录前缀；`O_NOFOLLOW` 单次打开将 `fstat` 与写入全程绑定至同一内核索引节点。

## 软件漏洞根源与纵深防御体系总览

| 漏洞与防护维度 | 底层脆弱根源 | 核心攻击与绕过手段 | 现代纵深根治与缓解准则 |
|---|---|---|---|
| 栈与堆内存边界 | 数据数组与控制指针同空间无边界混置 | 栈溢出代码注入、堆 UAF 劫持虚表 `vptr` | 栈金丝雀、页表 `NX` 位、Rust 编译期所有权与边界检查 |
| 整数与格式通道 | 补码模截断回绕与变参格式串控制混同 | 负数转无符号巨量拷贝、`%p` 泄露与 `%n` 定点写 | 双侧非负校验、除法前置防溢出守卫、固定常量格式串 |
| 代码复用与控制流 | 既有 `R-X` 代码片段可被篡改指针串联 | 信息泄露破除 ASLR 后发起 ROP 小配件链 | 64 位高熵 ASLR、前向细粒度 CFI、硬件影子栈与 PAC |
| 路径、竞态与残留 | 语法数据同道、重复路径解析与死存储消除 | `../` 逃逸、SQL 注入、TOCTOU 掉包、密钥残留 | `realpath` 约束、参数化预编译、`O_NOFOLLOW` 句柄、`explicit_bzero` |

单进程防护仍面临复杂逻辑缺陷，第 9.1.3 节将进一步引入身份认证、访问控制与最小权限沙箱隔离以限制失守后的爆炸半径。
