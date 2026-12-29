# 新型存储器与内存计算

## 非易失存储单元阻态切换物理机理

<!-- 大纲 非易失存储与混合主存 -->

![](fig/nvm_cells.svg){width=64%}

相变、自旋磁阻与阻变存储单元分别依托硫系晶态相变、磁隧道结自旋极化翻转与氧化物导电细丝通断保存信息。它们在消除周期刷新功耗的同时实现百纳秒级字节寻址，但高密度相变与阻变介质伴随读写不对称与有限写耐久约束。

## 主流易失与非易失存储介质定量对比

| 存储介质类型 | 寻址擦写粒度 | 典型读延迟 | 典型写延迟 | 单元写耐久上限 | 数据保持与待机特征 |
|---|---|---|---|---|---|
| DRAM（1T1C） | 字节原地读写 | 30 至 60 ns | 30 至 60 ns | 逾 $10^{15}$ 次 | 易失，每 32 至 64 ms 刷新 |
| STT / SOT-MRAM | 字节原地覆写 | 3 至 25 ns | 3 至 35 ns | $10^{12}$ 至 $10^{15}$ 次 | 非易失，适合高速片上缓存 |
| PCM（相变） | 字节原地覆写 | 60 至 150 ns | 150 至 1000 ns | $10^7$ 至 $10^9$ 次 | 非易失，大容量伴阻值漂移 |
| ReRAM（阻变） | 字节原地覆写 | 20 至 100 ns | 50 至 500 ns | $10^6$ 至 $10^{10}$ 次 | 非易失，契合高密交叉阵列 |
| NAND 闪存 | 页读写块擦除 | 30 至 80 us | 300 至 1500 us | $10^3$ 至 $10^4$ 次 | 非易失，无内存总线字节寻址 |

新型非易失存储器填补了 DRAM 与 NAND 闪存之间跨越三个数量级的延迟与容量断层。SOT-MRAM 瞄准高漏电片上缓存替换，高密度 PCM 与 ReRAM 则定位为大容量主存扩展层。

## 读后差分比较与按需翻转写磨损抑制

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

内存控制器落盘前先读旧值比对差异，仅对实际发生变化的比特施加写脉冲。翻转位数超过字宽一半时整字取反并置反转标志位，将 64 位字单次物理写翻转封顶在 32 位以内。

## 异构混合主存硬件缓存与冷热页分层

![](fig/hybrid_memory.svg){width=64%}

硬件透明缓存模式将 DRAM 作为控制器托管写回缓存，实现应用零改动扩容与写磨损吸收，但隐去 DRAM 容量且未命中时串联查标签。统一编址模式将两层暴露为异构 NUMA 节点，保留总容量且直访无标签延迟，代价为冷热页迁移与快表刷新开销。

## 持久内存崩溃一致性与 CXL 内存池化

<!-- 大纲 持久内存与 CXL 内存池 -->

![](fig/pmem_cxl.svg){width=64%}

处理器片上易失 SRAM 缓存按替换热度乱序后台驱逐脏行，突发掉电易导致标志位先于有效数据落盘的静默损坏。在集群尺度，CXL.mem 互连允许主机以 64 字节缓存行粒度直访交换机后的共享内存池，消除单机核存绑定造成的搁浅内存。

## 显式写回栅栏原语与崩溃幂等恢复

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

软件依托 `clwb` 将脏缓存行异步写回电容保护的控制器 ADR 域并保留干净缓存副本，再借 `sfence` 栅栏严格保序。原地修改前先持久化预写撤销日志与激活标志，即便中途断电也可在重启后幂等回滚至一致旧态。

## 搬运能耗倒挂与存内近存计算分野

<!-- 大纲 存内位并行与模拟交叉阵 -->

![](fig/energy_pnm_pum.svg){width=64%}

片外搬运 64 位操作数耗能逾 6.4 纳焦，高出片上双精度浮点乘加百倍以上，迫使计算向数据驻留处下沉。存内计算直接借子阵列电容电荷或电阻电流效应原位并行运算，近存计算则在存储体旁集成数字核就地汇聚多倍内部带宽。

## DRAM 同子阵列克隆与三行电荷多数决

![](fig/dram_ambit.svg){width=64%}

RowClone 在同一 4 千字节子阵列内借灵敏放大器锁存值免预充覆写目标行，整页拷贝提速逾 11 倍、节能逾 74 倍。Ambit 同步激活三条字线共享电荷，在 32768 根位线上单步导出多数决门，配合控制行与双触点行构成完备位并行布尔算子。

## 三行电荷压差核算与位并行多数表决门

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

至少两行存 1 时位线稳态电压高于半电源参考端并被放大为 1，至多一行存 1 时低于参考端并被放大为 0。将控制行固定为全 0 或全 1 行即可在不经外部总线的前提下并行完成三万余位按位与或过滤。

## 阻变交叉阵列基尔霍夫模拟乘加与边界

![](fig/reram_crossbar.svg){width=64%}

差分阻变交叉阵列依靠欧姆定律产生支路电流并借基尔霍夫电流定律沿纵向位线自然汇流，单步完成模拟矩阵向量乘。外围模数与数模转换器占宏面积功耗六至八成，加之导线压降与电导漂移，主要适用于 4 至 8 位低比特容错推理。

## 三维堆叠与内存模块近存通道聚合架构

<!-- 大纲 近存加速架构与收益边界 -->

![](fig/pnm_hbm_dimm.svg){width=64%}

三维堆叠 HBM 基底晶圆与二维 DIMM 颗粒内近存核在跨出封装窄引脚前，就近并发获取高出外部通道 4 至 16 倍的存储体聚合带宽。高效卸载依赖大页或近存快表共享地址转换、批量或乐观签名一致性以及按私有存储体对齐的数据分块。

## 屋顶线视角下近存计算卸载收益边界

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

大模型解码等超出末级缓存的低算术强度流式核卸载后取得 3.84 倍提速与 4.64 倍能效增益。高算术强度稠密矩阵乘与常驻主机片上缓存的小工作集仍应留在主机执行。
