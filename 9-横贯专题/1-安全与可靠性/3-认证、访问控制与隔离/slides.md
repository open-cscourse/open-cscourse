# 认证、访问控制与隔离

## 口令加盐内存困难哈希与带宽屋顶线
<!-- 大纲 身份认证与访问控制 -->

![](fig/argon2_roofline.svg){width=54%}

每户独立随机盐废除预计算彩虹表，Argon2id 动态工作矩阵依靠大容量随机访存打满片外显存带宽上限，将单卡并行离线爆破吞吐压低逾三百万倍。

## 显存带宽约束下的口令离线破解速率核算

::: {.并排 left=58%}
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

$$R_{\text{eff}} = \min\!\left(R_{\text{compute}},\, \frac{B_{\text{HBM}}}{2 \times t \times M}\right)$$

在 3200 GiB/s 显存带宽下，每实例 64 MiB 工作内存扫描 4 轮消耗 0.5 GiB 读写流量，将单卡离线猜测吞吐从每秒 200 亿次压低至 6400 次。
:::

内存困难函数把攻击者的瓶颈从廉价堆叠的算术逻辑单元转移到昂贵的片外高带宽内存，大幅抬高口令库泄露后的暴力破解成本。

## 源域名硬件绑定与抗钓鱼通行密钥

![](fig/webauthn_origin.svg){width=54%}

浏览器可信内核提取底层真实传输层安全源域名交由硬件安全芯片做非对称私钥签名，使经钓鱼中继站转发的认证断言在真实站点验签时确定性失败。

## 访问控制列表对偶与困惑代理人漏洞

![](fig/acl_cap_deputy.svg){width=54%}

访问控制矩阵按列形成附着于客体的访问控制列表（ACL）并因环境权限诱发困惑代理人越权覆盖，按行形成能力凭证（Capability）将对象指代与权限合一。

## 能力凭证显式句柄传递根治困惑代理人

::: {.并排 left=58%}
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

服务废除按全局路径字符串隐式鉴权，强制输出产物仅写入调用者显式传入且消息认证码合法的 `out_cap` 句柄，确保私有计费句柄 `billing_cap` 绝不被挪用。
:::

在文件描述符、微内核端点与云对象预签名句柄中贯彻能力凭证传递，能够在接口契约层面彻底消除特权服务代人越权。

## 特权分离架构与最小可信监控核
<!-- 大纲 特权分离与多层沙箱 -->

![](fig/privsep_arch.svg){width=54%}

特权分离架构将复杂易损的外部字节流解析器剥离至无特权沙箱工作池，仅经窄类型化进程间通信管道向极小特权监控核请求受控原子服务。

## 从进程内位掩码到微虚拟机的沙箱谱系

![](fig/sandbox_spectrum.svg){width=54%}

从进程内软件故障隔离（SFI）、内核系统调用过滤、容器命名空间到硬件虚拟化轻量微虚拟机，跨界上下文开销递增而共享宿主机内核攻击面逐级收缩。

## 软件故障隔离位掩码寻址与系统调用白名单

::: {.并排 left=58%}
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

WebAssembly 类软件故障隔离借按位与掩码在纳秒级开销内将越界偏移折叠进自有线性内存，内核 `seccomp-bpf` 白名单则在系统调用入口当场终结失陷进程。
:::

## 强制访问控制与保密完整性对偶安全格
<!-- 大纲 强制访问控制与信息流 -->

![](fig/mac_dual_lattice.svg){width=54%}

贝尔-拉帕杜拉保密格强制信息自低密流向高密以阻断木马降级泄密，对偶的比巴完整性格强制数据自高完整流向低完整以防不可信输入污染核心。

## 语言级信息流控制与隐式分支流视角

![](fig/ifc_noninterference.svg){width=54%}

静态安全类型系统同时追踪变量安全标签与条件分支程序计数器标签，拦截高密级条件块向公开变量赋常量的隐式侧漏以保证全局无干扰性。

## 追踪程序计数器标签的静态信息流检查器

::: {.并排 left=58%}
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

进入高密级条件分支时程序计数器标签 `pc_label` 自动抬升，任何向低密级目标变量的赋值都会在编译期被确定性拒绝。
:::
