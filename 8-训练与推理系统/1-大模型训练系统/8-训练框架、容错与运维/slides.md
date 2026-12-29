# 训练框架、容错与运维

## 万卡同步训练的故障乘法现实
<!-- 大纲 规模故障与异步检查点 -->

| 中断根因分类（16384 张 H100 连续 54 天） | 次数 | 典型触发机制 |
|---|---|---|
| GPU 核心与 HBM3 显存故障 | 220 | 供电掉卡、总线异常或显存双比特错误 |
| 系统与框架软件缺陷 | 54 | 驱动死锁、存储客户端或调度脚本异常 |
| 交换网络、网卡与看门狗超时 | 49 | 光模块衰减、链路重传超时或网卡挂死 |
| 片上缓存、静默损坏与外围维护 | 96 | 片上校验错误、宿主机维护或比特翻转 |

单卡无故障间隔虽达数万小时，$N$ 卡锁步同步作业的集群平均无故障间隔却会按 $\text{MTBF}_N = \text{MTBF}_1 / N$ 衰减至约 3.1 小时，54 天累计发生 419 次非计划中断。由于集合通信不具备单点容错能力，生产容错依靠自动化流程消解 99% 以上的中断并将有效训练时间比维持在 90% 以上。

## 检查点体积账本与 Young-Daly 最优周期

![集群无故障间隔衰减与 Young-Daly 最优间隔权衡](fig/mtbf_young_daly.svg){width=54%}

混合精度 BF16 配合 AdamW 需持久化权重、FP32 主权重及一阶与二阶动量共 14 字节每参数（梯度不落盘），千亿模型单份快照达 1.4 TB，且须同步保存调度器、数据游标与随机态。平衡保存停顿损耗 $C/\tau$ 与半周期回滚损耗 $\tau/(2\text{MTBF})$ 可得最优间隔 $\tau^* \approx \sqrt{2 C \cdot \text{MTBF}}$。

## 两阶段异步分片检查点与分层存储

![同步阻塞落盘对比两阶段异步分片检查点](fig/async_sharded_ckpt.svg){width=56%}

分片并行保存让各分片持有进程免通信并发直写并行文件系统并写出切片索引，将 1.4 TB 快照的阻塞时间从单机串行的 700 秒压至 40 秒。两阶段异步快照进一步利用 PCIe 在 3 秒内将显存分片快拷至主机固定内存并立即放行训练，由后台进程刷入本地 NVMe 与远端存储。

## 弹性会合、热备替换与有效训练时间比

::: {.并排 left=55%}
```python
def young_daly_interval(ckpt_cost_s: float, mtbf_s: float) -> float:
    """Return Young-Daly optimal checkpoint interval tau* = sqrt(2 * C * MTBF)."""
    if ckpt_cost_s <= 0 or mtbf_s <= 0:
        raise ValueError("ckpt_cost_s and mtbf_s must be positive")
    return math.sqrt(2.0 * ckpt_cost_s * mtbf_s)
```

弹性启动器 `torchrun` 借助本地守护代理与 `c10d` 会合后端提供成员屏障与自动重会合，配合已预热体检的热备节点池在 35 秒内秒级替换单台坏机而不重启全集群。在 3 小时无故障间隔下，从串行写盘演进到固定内存异步快拷加终止开关优雅退出，可将有效训练时间比从 64.2% 提升至 97.3%。
:::

## 运行期三类异常分诊与可观测性信号
<!-- 大纲 灰色故障与静默损坏监控 -->

![三类训练异常的监控定位信号与自动处置](fig/anomaly_triage.svg){width=55%}

显式崩溃需按高精度时钟对齐应用日志、调度记录与内核 `dmesg` 中的 `Xid` 错误码以锁定首发故障节点，准确核算作业平均中断间隔 MTBI。面对降频或重传引发的灰色慢节点，`DCGM_FI_DEV_GPU_UTIL` 在通信忙等下仍显 100%，须改看张量管线活跃度 OFU 结合通信 p99 与成对探测隔离慢卡。

## 裁剪前梯度范数监控与尖峰自动回滚

::: {.并排 left=56%}
```python
def is_grad_norm_spike(
    loss: float, grad_norm: float, norm_history: list[float], sigma_limit: float = 7.0
) -> bool:
    """Detect NaN/Inf or >7-sigma pre-clipping gradient norm excursion."""
    if not (math.isfinite(loss) and math.isfinite(grad_norm)):
        return True
    if len(norm_history) < 10:
        return False
    mean = statistics.fmean(norm_history)
    std = statistics.pstdev(norm_history)
    return (grad_norm - mean) > sigma_limit * max(std, 1e-6)
```

裁剪前逐层梯度范数常比损失发散早数百步抬升，偏离滚动均值超 $7\sigma$ 时状态机立即回滚快照并在确定性加载器中跳过毒化数据批次。若跳批后连续复发尖峰，系统随即运行固定输入确定性矩阵乘自检以隔离静默数据损坏劣质卡，或停机修复低精度归约失稳。
:::

## 端到端词元产出分解与四级算力漏斗

![从物理总卡数到有效模型算力产出的四级漏斗](fig/goodput_funnel.svg){width=50%}

每日训练词元产出满足 $\text{tokens/day} \approx G \cdot \text{ETTR} \cdot (\text{MFU} \cdot C_{\text{peak}} / F_{\text{tok}}) \cdot 86400$，由占用健康卡数 $G$、开机有效比例 ETTR 与单步算力效率 MFU 正交相乘决定。配合预留独立评测算力池的运行手册，日常巡检可沿漏斗迅速区分慢节点退化、重启拥塞与语料混比偏离。

## 虚拟元设备延迟构建与就地分片初始化
<!-- 大纲 框架工程、验收与异构训练 -->

![朴素主机内存溢出对比虚拟元设备就地分片初始化](fig/meta_device_init.svg){width=53%}

八卡节点若由 8 个进程在主机内存中各自创建千亿参数 FP32 全量权重，瞬时 3.2 TB 内存峰值会直接引发宿主机内存溢出崩溃。框架改在零字节 `meta` 虚拟元设备上建图并挂载分片与绑定元数据，再调用 `to_empty` 在各卡 HBM 就地分配 25 GB 分片并完成副本组与绑定组两步同步。

## 元设备内存账本核算与流水线层号对齐

::: {.并排 left=56%}
```python
def compare_init_host_memory(
    specs: list[ShardedParamSpec], ranks_per_node: int
) -> dict[str, int]:
    """Compare naive per-rank CPU FP32 instantiation vs meta-device sharded init."""
    fp32_full_bytes = sum(s.global_numel() * 4 for s in specs)
    naive_host_peak_bytes = ranks_per_node * fp32_full_bytes
    meta_host_peak_bytes = 0
    per_gpu_shard_bytes = sum(s.local_shard_bytes() for s in specs)
    return {
        "naive_host_peak_bytes": naive_host_peak_bytes,
        "meta_host_peak_bytes": meta_host_peak_bytes,
        "per_gpu_shard_bytes": per_gpu_shard_bytes,
    }
```

词嵌入与输出头可同时在张量并行维分片、在首末流水线阶段间绑定共享，保存热路径绑定当前拓扑免通信并发直写，变拓扑时再按索引重分片。为免转换直接读写开源检查点，模型须用 `nn.ModuleDict` 替代按阶段从零重编号的 `nn.ModuleList` 以固定全局层号。
:::

## 上线前四级正确性与性能验收流水线

![大模型训练系统上线前四级验收流水线](fig/four_level_validation.svg){width=54%}

浮点加法不满足结合律决定了跨并行度无法苛求二进制逐位相等，上线前须依次通过单算子容差核对、小模型混合并行加保存恢复连续性演练、目标规模扩展率与杀进程演练以及黄金集数千步收敛重合四道门禁。第四级长跑验收可精准拦截跨卡 BF16 归约吞没微弱梯度等累积漂移。

## 分布式矩阵正交化优化器与多模态异构训练

![分布式矩阵正交化优化器逐层属主分片数据流](fig/distributed_muon_sharding.svg){width=55%}

Muon 的牛顿-舒尔茨迭代耦合矩阵整行整列，用背包装箱将完整二维矩阵指派给唯一属主卡在卡内完成对称迭代，可将端到端额外开销压至约 2%；Shampoo 则靠百步刷新或主机 CPU 卸载摊薄分解代价。多模态变长训练通过分离重计算、第 0 步最坏长度显存预分配与动态上下文均衡提升逾 150% 吞吐，自然引出多角色协同的强化学习训练系统。
