# 新型存储器与内存计算

## 本节逻辑脉络与双重核心问题

<!-- 大纲 新型非易失存储器与混合内存 -->

![](fig/roadmap.svg){width=74%}

围绕如何弥合主存与外存容量鸿沟并打破片外数据搬运墙，本节依次探讨新型非易失内存、持久编址与 CXL 池化、原位存内计算及数字近存加速。

## 新型非易失存储物理机理与混合内存分层

![](fig/nvm_hybrid.svg){width=73%}

PCM、MRAM 与 ReRAM 凭阻态切换实现字节编址非易失存储，但伴随读写不对称与写耐久限制；与 DRAM 混合可取硬件透明缓存或冷热页迁移分层。

## 读后差分比较与 Flip-N-Write 磨损抑制

```python
def diff_flip_n_write(old_word, new_word, old_inv=0, width_bits=64):
    """结合读后差分比较与 Flip-N-Write 编码，将单次 NVM 写入的物理翻转比特数压至宽度的一半以内。"""
    mask = (1 << width_bits) - 1
    actual_old_raw = (old_word ^ mask) if old_inv else old_word
    diff_direct = bin((actual_old_raw ^ new_word) & mask).count("1") + (old_inv ^ 0)
    inv_candidate = (~new_word) & mask
    diff_invert = bin((actual_old_raw ^ inv_candidate) & mask).count("1") + (old_inv ^ 1)
    if diff_invert < diff_direct:
        return inv_candidate, 1, diff_invert
    return new_word & mask, 0, diff_direct
```

控制器先读出旧值仅对变化位施写脉冲，变更超半数时按位取反并置反转标志位，将 `64` 位字单次物理写翻转封顶在 `32` 位以内。

## 持久内存崩溃一致性与 CXL 内存池化解聚

<!-- 大纲 持久内存与内存池化解聚 -->

![](fig/pmem_cxl.svg){width=73%}

易失处理器缓存后台乱序驱逐会造成断电数据结构损坏，需显式刷回配栅栏保序；`CXL.mem` 跨交换机共享内存池以消除单机内存搁浅。

## 易失缓存显式刷回栅栏与崩溃幂等恢复

::: {.并排 left=52%}
```python
    def clwb(self, key):
        """模拟 clwb 指令，将脏缓存行排入写回队列且不失效本地缓存副本，需配合 sfence 保证持久化顺序。"""
        if key in self.dirty_keys:
            self.pending_wb.append((key, self.volatile_cache[key]))
            self.dirty_keys.remove(key)

    def sfence(self):
        """模拟 sfence 存储栅栏，排空此前已发起的写回队列，确保数据抵达 ADR 持久化域后再放行后续写入。"""
        for key, val in self.pending_wb:
            self.pm_media[key] = val
        self.pending_wb.clear()
```

```python
def pm_recover_record(pm):
    """崩溃重启后检查预写日志活跃标志，幂等回滚半途中断的原地更新以恢复崩溃一致性。"""
    if pm.pm_media.get("log_active", 0) == 1:
        pm.pm_media["payload"] = pm.pm_media["undo_payload"]
        pm.pm_media["valid"] = pm.pm_media["undo_valid"]
        pm.pm_media["log_active"] = 0
    return pm.pm_media["payload"], pm.pm_media["valid"]
```
:::

借助 `clwb` 加 `sfence` 先持久化预写撤销日志与激活位，即使原地更新中途断电亦可幂等回滚至一致旧态。

## DRAM 子阵列原位运算与模拟阻变交叉阵列

<!-- 大纲 存内计算与模拟交叉阵列 -->

![](fig/pum_dram_crossbar.svg){width=73%}

RowClone 同子阵列免预充整行覆写跳过片外通道，Ambit 三行电荷共享原生计算多数表决门；阻变交叉阵列凭欧姆与基尔霍夫定律原位乘累加。

## 三行电荷共享多数表决与模拟阵列量化

::: {.并排 left=49%}
```python
    @staticmethod
    def tra_delta_v_ratio(num_ones, cs_ff=25.0, cbl_ff=200.0):
        """计算三行同时激活（TRA）电荷共享后位线相对 Vdd/2 的归一化压差偏移比例。"""
        if num_ones not in (0, 1, 2, 3):
            raise ValueError("num_ones must be in {0, 1, 2, 3}")
        return round(((2 * num_ones - 3) * cs_ff) / (3.0 * cs_ff + cbl_ff), 4)

    def ambit_maj3(self, val_a, val_b, val_c):
        """三行电荷共享原生实现全行并行多数表决门 MAJ(A, B, C) = AB + BC + CA。"""
        self.subarray_activations += 1
        self.saved_bus_bytes += (self.row_bits // 8) * 4
        return ((val_a & val_b) | (val_b & val_c) | (val_c & val_a)) & self.mask
```

```python
def analog_crossbar_mvm(v_in, g_pos, g_neg, adc_bits=8, i_max=32.0):
    """基于欧姆定律与基尔霍夫电流定律模拟差分阻变交叉阵列的矩阵向量乘及有限位宽 ADC 量化输出。"""
    cols = len(g_pos[0])
    levels = (1 << (adc_bits - 1)) - 1
    step = i_max / levels
    out = []
    for j in range(cols):
        i_col = sum(v_in[i] * (g_pos[i][j] - g_neg[i][j]) for i in range(len(v_in)))
        clipped = max(-i_max, min(i_max, i_col))
        q_code = round(clipped / step)
        out.append(round(q_code * step, 4))
    return out
```
:::

控制行置 `0` 或 `1` 导出整行并行按位与或；模拟交叉阵列受制于高面积功耗 ADC 与电导漂移，聚焦低比特容错推理。

## 近存计算系统架构支撑与卸载收益象限

<!-- 大纲 近存计算架构与收益边界 -->

![](fig/pnm_arch_apps.svg){width=73%}

三维堆栈逻辑层或内存条芯片紧邻存储体集成数字核解锁高聚合内部带宽，依赖本地地址转换、轻量一致性与存储体对齐数据分块三大系统支撑。

## 访存算术强度与主机缓存近存卸载判定

```python
def evaluate_pnm_offload(
    data_bytes, ops_per_byte, llc_hit_rate=0.05, host_bw_gbs=100.0, pnm_bw_gbs=800.0,
    host_gflops=4000.0, pnm_gflops=512.0, flush_dirty_ratio=0.05, reduce_ratio=0.01,
):
    """基于缓存命中率、算术强度与一致性通信开销，核算近存计算相对主机执行的加速比与能效比。"""
    total_ops = data_bytes * ops_per_byte
    host_offchip_bytes = data_bytes * (1.0 - llc_hit_rate)
    t_host = max(host_offchip_bytes / (host_bw_gbs * 1e9), total_ops / (host_gflops * 1e9))
    e_host = host_offchip_bytes * 8 * 120e-12 + total_ops * 2.0e-12
    pnm_offchip_bytes = data_bytes * (flush_dirty_ratio + reduce_ratio)
    t_pnm = pnm_offchip_bytes / (host_bw_gbs * 1e9) + max(data_bytes / (pnm_bw_gbs * 1e9), total_ops / (pnm_gflops * 1e9))
    e_pnm = pnm_offchip_bytes * 8 * 120e-12 + data_bytes * 8 * 18e-12 + total_ops * 1.5e-12
    return round(t_host / t_pnm, 2), round(e_host / e_pnm, 2)
```

大模型解码等超缓存低算术强度流式核测得 `3.84` 倍提速与 `4.64` 倍能效增益，而稠密 GEMM 与高缓存命中热数据仍宜留在主机执行。
