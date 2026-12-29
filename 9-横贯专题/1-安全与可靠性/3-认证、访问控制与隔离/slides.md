# 认证、访问控制与隔离

## 信任边界身份核验、最小权限隔离与信息流脉络

<!-- 大纲 身份认证与访问控制 -->

![](fig/roadmap.svg){width=74%}

解析外部输入的模块随时可能发生内存破坏。安全架构须依次核验主体真实身份、消除环境权限滥用、将高危解析器关入多层沙箱并约束全局信息流向。

## 加盐内存困难口令哈希与抗钓鱼通行密钥

![](fig/auth_passkey.svg){width=74%}

每户独立 128 位随机盐废除预计算彩虹表，Argon2id 工作内存借片外显存带宽压制 GPU 并行爆破；WebAuthn 将公钥签名绑定底层 TLS 源域名以根除实时网络钓鱼。

## 显存带宽约束下的口令离线破解速率核算

$$R_{\text{eff}} = \min\!\left(R_{\text{compute}},\, \frac{B_{\text{HBM}}}{2 \times t \times M}\right)$$

```python
def password_crack_roofline(
    compute_hashes_s: float, mem_bw_gib_s: float, mem_mib: float, passes: int, rw_factor: float = 2.0
) -> float:
    """核算单卡 GPU 在算力上限与显存带宽屋顶线双重约束下的口令离线猜测吞吐率（次每秒）。"""
    if mem_mib <= 0.0 or passes <= 0:
        return compute_hashes_s
    gib_per_hash = (rw_factor * passes * mem_mib) / 1024.0
    bw_bound_hashes_s = mem_bw_gib_s / gib_per_hash
    return min(compute_hashes_s, bw_bound_hashes_s)
```

在 `3200 GiB/s` 显存带宽下，每实例 `64 MiB` 工作内存扫描 4 轮消耗 `0.5 GiB` 读写流量，将单卡离线试探吞吐从每秒 200 亿次压低至 6400 次。

## 访问控制列表困惑的代理人为鉴与能力凭证

![](fig/acl_vs_capability.svg){width=74%}

按列附着于客体的访问控制列表（ACL）便于集中审计与撤权，却因环境权限易诱发困惑的代理人；按行持有于主体的能力凭证（Capability）强制显式持证调用。

## 能力凭证显式句柄传递消除困惑的代理人

```python
def cap_compile_service(
    kernel_key: bytes, fs: dict[str, str], src_cap: Cap, out_cap: Cap, billing_cap: Cap
) -> bool:
    """基于能力凭证的编译服务要求调用者显式传入输出句柄，从架构根源消除困惑的代理人。"""
    for path, perms, tag in (src_cap, out_cap, billing_cap):
        if mint_capability(kernel_key, path, perms)[2] != tag:
            return False
    if "r" not in src_cap[1] or "w" not in out_cap[1] or "w" not in billing_cap[1]:
        return False
    fs[out_cap[0]] = "ELF_BINARY_FROM_" + fs[src_cap[0]]
    fs[billing_cap[0]] = fs.get(billing_cap[0], "") + "charge:1\n"
    return True
```

服务废除按全局路径隐式鉴权，强制编译产物仅写入调用者显式传入且验签合法的 `out_cap` 句柄，确保私有计费句柄 `billing_cap` 绝不被越权挪用。

## 特权分离架构与多层级纵深沙箱谱系

<!-- 大纲 特权分离与沙箱 -->

![](fig/privsep_sandbox.svg){width=74%}

OpenSSH 与多进程浏览器将复杂解析器剥离至 TCB 之外的受限沙箱，仅留极小特权监控核；进程内 SFI、系统调用过滤、容器与微虚拟机递进收缩宿主机攻击面。

## 进程内软件故障隔离掩码寻址与系统调用过滤

```python
def sfi_masked_store_u32(linear_mem: bytearray, guest_addr: int, value_u32: int) -> int:
    """通过位掩码将不可信插件访存偏移强制折叠进 2 的幂次线性沙箱内存，实现零分支越界隔离。"""
    size = len(linear_mem)
    if size < 4 or (size & (size - 1)) != 0:
        raise ValueError("linear_mem size must be a power of two >= 4")
    safe_off = guest_addr & (size - 4)
    linear_mem[safe_off : safe_off + 4] = (value_u32 & 0xFFFFFFFF).to_bytes(4, "little")
    return safe_off


def seccomp_filter_syscall(allowlist: set[str], syscall_name: str) -> str:
    """模拟内核 seccomp-bpf 系统调用白名单过滤器对受限沙箱工作进程的实时裁决。"""
    return "ALLOW" if syscall_name in allowlist else "KILL_PROCESS"
```

WebAssembly 类 SFI 借按位与掩码将任意越界偏移折叠进自有线性内存并保持纳秒级调用开销；内核 `seccomp-bpf` 白名单则在系统调用入口拦截失陷进程。

## 强制访问控制对偶安全格与语言级信息流

<!-- 大纲 强制访问控制与信息流 -->

![](fig/mac_ifc_lattice.svg){width=74%}

强制访问控制超越属主自主裁量，Bell-LaPadula 保密格（不上读不下写）阻断木马降级泄密，对偶 Biba 完整性格（不下读不上写）阻断脏输入污染高完整核心。

## 追踪程序计数器安全标签阻断分支隐式信息流

```python
def ifc_check_program(stmts: list[tuple], var_labels: dict[str, int], pc_label: int = 0) -> bool:
    """静态安全类型信息流检查器，同时拦截高密级向低密级的显式赋值流与条件分支隐式信息流。"""
    for item in stmts:
        kind = item[0]
        if kind == "assign":
            _, dst, src_vars = item
            rhs_label = max([pc_label] + [var_labels[v] for v in src_vars])
            if rhs_label > var_labels[dst]:
                return False
        elif kind == "if":
            _, cond_vars, body = item
            branch_pc = max([pc_label] + [var_labels[v] for v in cond_vars])
            if not ifc_check_program(body, var_labels, branch_pc):
                return False
    return True
```

进入高密级条件分支时程序计数器标签 `pc_label` 随之抬升，静态阻断向低密级变量赋常量的控制依赖隐式泄露，确保高密输入对低密输出满足无干扰性。
