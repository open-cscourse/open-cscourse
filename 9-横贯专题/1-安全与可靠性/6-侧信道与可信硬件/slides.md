# 侧信道与可信硬件

## 打破指令集架构抽象幻觉与硬件信任脉络

<!-- 大纲 计时缓存与瞬态侧信道 -->

![](fig/roadmap.svg){width=74%}

共享缓存与乱序推测把执行耗时转化为跨隔离域泄密信道，云端不可信宿主机则迫使硬件自底向上建立芯片信任根、内存加密隔离与物理安全原语。

## 共享缓存时序探测与瞬态执行四步泄密机理

![](fig/cache_transient.svg){width=73%}

Prime+Probe 借同组冲突跨虚拟机探测，Flush+Reload 借共享页与 `clflush` 达单缓存行精度；Meltdown 与 Spectre 在寄存器回滚后由残留缓存行外泄秘密。

## 瞬态越界访存缓存足迹与刷出重载还原模拟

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

越界推测路径在架构层返回空值，却将第 `secret_byte` 条探测缓存行拉入缓存；启用无分支位掩码裁剪即可把推测偏移钳位在公开数组边界之内。

## 横跨密码软件、系统与微结构的三层防御体系

<!-- 大纲 微结构时序信道的三层防御 -->

![](fig/defense_layers.svg){width=73%}

密码库落实常数时间三铁律消除秘密时序差，操作系统与编译器部署 KPTI、下标掩码与 Retpoline，处理器微结构引入缓存路独占划分与加密地址散列。

## 消除分支跳转与短路退出的常数时间编程原语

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

利用补码取负生成全字宽位掩码实现无分支数值二选一，并通过全长异或按位或累积彻底阻断逐字节提前返回造成的前缀命中计时泄漏。

## 芯片硬件信任根、度量启动远程证明与机密计算

<!-- 大纲 可信硬件与存储物理安全 -->

![](fig/trusted_boot_tee.svg){width=72%}

从 Boot ROM 与 eFuse 信任根延伸安全启动与 TPM PCR 度量链，借硬件证明私钥向远端证实代码完整性，并通过飞地、机密虚拟机与机密 GPU 收缩 TCB。

## 度量启动单向哈希扩展与防重放远程证明校验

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

平台配置寄存器仅允许单向链式哈希扩展，任何组件二进制篡改或加载次序调换均会彻底改变摘要，配合验证者随机挑战数 `Nonce` 签名即可阻断历史重放。

## 硅片物理不可克隆函数与存储介质数据残留

![](fig/puf_remanence.svg){width=73%}

SRAM PUF 利用纳米掺杂涨落与纠错辅助数据实现断电零密钥存盘；面对 DRAM 冷启动电荷残留与闪存 FTL 异地更新明文滞留，须靠总线加密与密码学擦除治本。

## 模糊提取器纠错还原芯片根密钥算法实现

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

上电采样带环境漂移的物理响应并与外部公开辅助数据异或，经分组纠错剥离位翻转噪声后哈希导出确定性根密钥，断电后硅片内部不留任何静态密钥痕迹。
