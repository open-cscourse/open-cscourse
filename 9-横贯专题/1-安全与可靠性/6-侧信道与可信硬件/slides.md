# 侧信道与可信硬件

## 共享缓存时序侧信道：Prime+Probe 与 Flush+Reload
<!-- 大纲 侧信道与瞬态执行攻击 -->

![](fig/cache_side_channel.svg){width=54%}

缓存命中（约 12 ns）与 DRAM 缺失（约 84 ns）存在逾一个数量级延迟差；Prime+Probe 无需共享页按缓存组冲突探测，Flush+Reload 借共享只读页与 `clflush` 达 64 B 单行精度。

## 乱序推测与瞬态执行攻击：Meltdown 与 Spectre

![](fig/transient_exec_leak.svg){width=54%}

重排序缓冲器（ROB）在异常或误预测时仅回滚架构寄存器而不回滚已加载的缓存行；Meltdown 利用特权异常检查竞态，Spectre 毒化分支预测器在合法权限内越界读密。

## 瞬态越界访存缓存足迹与无分支下标掩码模拟

::: {.并排 left=58%}
```python
def victim_bounds_bypass(
    cache: SetAssociativeCache, mem: bytes, idx: int, array_len: int,
    probe_base: int, mask_index: bool = False,
) -> int | None:
    """模拟分支预测错误下的瞬态越界访存，架构返回值回滚但缓存行状态保留。"""
    if idx < array_len:
        return mem[idx]
    spec_idx = (idx & (array_len - 1)) if mask_index else idx
    secret_byte = mem[spec_idx]
    cache.access(probe_base + secret_byte * 64)
    return None
```

- 架构层返回空值，缓存层却加载第 `secret_byte` 条探测行
- 启用 `mask_index=True` 借位掩码把推测偏移钳位在公开数组内
- 256 项探测区按 4096 B 步长扫描，约 5.12 ms 即可提取 32 B 私钥
:::

## 横跨软件、系统与微结构的三层时序防御
<!-- 大纲 微结构时序信道防御 -->

![](fig/defense_layers.svg){width=54%}

密码软件层落实常数时间三项准则，系统与编译层部署 KPTI、无分支下标掩码与 Retpoline，处理器微结构引入缓存路独占划分（CAT）与加密地址映射（CEASER）。

## 消除分支跳转与短路退出的常数时间编程原语

::: {.并排 left=58%}
```python
def ct_select_u32(cond_bit: int, a: int, b: int) -> int:
    """在不引入分支跳转的前提下，利用全 1 或全 0 位掩码恒定步数选择 32 位整数。"""
    mask = -(cond_bit & 1) & 0xFFFFFFFF
    return ((a & mask) | (b & (~mask & 0xFFFFFFFF))) & 0xFFFFFFFF


def ct_bytes_eq(x: bytes, y: bytes) -> bool:
    """按恒定指令步数异或累积全部字节差异，消除逐字节短路比对的前缀耗时侧信道。"""
    if len(x) != len(y):
        return False
    diff = 0
    for bx, by in zip(x, y):
        diff |= bx ^ by
    return diff == 0
```

- 补码取负生成全字宽位掩码，消除秘密相关的条件跳转
- 全长异或按位或累积差异，彻底阻断逐字节短路计时泄漏
- 配合硬件 `AES-NI` 或位切片淘汰秘密下标内存查表
:::

## 硬件信任根、度量启动与防重放远程证明
<!-- 大纲 信任根、远程证明与机密计算 -->

![](fig/trusted_boot_attest.svg){width=54%}

掩膜 Boot ROM 与 eFuse 构筑芯片硬件信任根，驱动安全启动逐级验签与 TPM 2.0 平台配置寄存器单向扩展；远端验证者发送新鲜随机数 Nonce 核验硬件签名并防重放。

## 度量启动单向哈希扩展与防重放远程证明实现

::: {.并排 left=58%}
```python
def tpm_pcr_extend_chain(stages: list[bytes]) -> bytes:
    """从全零初始态出发，按顺序执行不可逆单向扩展 PCR_new = H(PCR_old || H(stage))。"""
    pcr = b"\x00" * 32
    for code in stages:
        stage_hash = hashlib.sha256(code).digest()
        pcr = hashlib.sha256(pcr + stage_hash).digest()
    return pcr
```

$$\text{PCR}_{k} = H\bigl(\text{PCR}_{k-1} \parallel H(\text{code}_{k})\bigr)$$

- 平台配置寄存器禁止直接覆写，镜像篡改或次序调换均致摘要彻底改变
- 芯片不可导出硬件私钥签署摘要与远端随机挑战数 Nonce，阻断历史报告重放
:::

## 可信执行环境三代架构演进与客观安全边界

![](fig/tee_tcb_evolution.svg){width=54%}

从进程级飞地（SGX）到机密虚拟机（SEV-SNP / TDX / CCA）再到机密 GPU，硬件隔离不断适配云原生与大模型推理；但 TEE 不消除内部代码漏洞，仍受缺页受控信道与断电拒服制约。

## 物理功耗侧信道与硅片内生安全原语
<!-- 大纲 物理原语与存储数据残留 -->

![](fig/power_puf_trng.svg){width=54%}

差分功耗分析（DPA）按猜测子密钥分组求电流均值差剥离密钥；SRAM PUF 借工艺失配与公开辅助数据实现断电零密钥存盘，硬件 TRNG 经健康自检持续播种 CSPRNG。

## 模糊提取器纠错还原芯片根密钥算法实现

::: {.并排 left=58%}
```python
def puf_fuzzy_reconstruct(noisy_bits: list[int], helper_bits: list[int], rep: int = 7) -> bytes:
    """结合公开纠错辅助数据消除 SRAM PUF 上电热噪声漂移，无持久化存盘还原芯片根密钥。"""
    codeword = [nb ^ hb for nb, hb in zip(noisy_bits, helper_bits)]
    secret_bits = [
        1 if sum(codeword[i : i + rep]) > rep // 2 else 0
        for i in range(0, len(codeword), rep)
    ]
    packed = bytes(
        sum(secret_bits[i + b] << b for b in range(8))
        for i in range(0, len(secret_bits), 8)
    )
    return hashlib.sha256(packed).digest()
```

- 单比特翻转率 4% 下直接取 128 位仅 0.54% 成功，7 重重复码即可跃升至 98.99%
- 级联 BCH 码可将重构失效率压至 $10^{-9}$ 以下，断电后硅片零静态密钥残留
:::

## DRAM 冷启动电荷残留与闪存密码学擦除

![](fig/remanence_crypto_erase.svg){width=54%}

DRAM 低温断电电荷可维持数分钟引发冷启动密钥窃取，需靠片上硬件全内存加密治本；NAND 闪存因 FTL 异地更新令单文件覆写留明文旧页，须靠自加密盘销毁 32 B 主钥实现毫秒级密码学擦除。

## 闪存转换层异地更新残留与密码学擦除模拟

::: {.并排 left=58%}
```python
class SimpleFTLDrive:
    """模拟闪存转换层异地更新物理页残留与销毁主加密密钥的密码学擦除。"""

    def __init__(self, encrypted: bool = False, mek: bytes = b"") -> None:
        self.encrypted = encrypted
        self.mek: bytes | None = mek if encrypted else None
        self.phys_pages: list[tuple[int, bytes]] = []
        self.l2p: dict[int, int] = {}

    def write_lba(self, lba: int, data: bytes) -> None:
        pid = len(self.phys_pages)
        stored = _xor_keystream(self.mek, pid, data) if self.encrypted and self.mek else data
        self.l2p[lba] = pid
        self.phys_pages.append((pid, stored))
```

- 逻辑覆写全零只分配新物理页并更新映射表，未加密旧明文页滞留待回收块
- 自加密盘写入即加密，销毁主加密密钥即可令全盘与超额配置区残留同步作废
:::
