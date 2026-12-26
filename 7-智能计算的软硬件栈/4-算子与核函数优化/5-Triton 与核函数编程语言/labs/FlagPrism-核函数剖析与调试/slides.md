# FlagPrism 核函数剖析与调试

## 实验定位与 FlagPrism 双工具机制

<!-- 大纲 实验目标与双工具机制 -->

![](fig/workflow.svg){width=76%}

本实验基于国产加速卡 Triton 发行版 FlagTree，在天数智芯 BI-V150 上对 `vector_add` 与 `rmsnorm` 两个核函数完成端到端性能剖析（Profiler）与核内语句级排错（Debugger），掌握真实异构工具链的使用方法与能力边界。

## 环境基线与 FlagTree 安装核验

```bash
cd /root/flagprism-lab
python3 -m pip uninstall -y triton
RES="--index-url=https://resource.flagos.net/repository/flagos-pypi-hosted/simple"
python3.12 -m pip install flagtree===0.7.1a1+iluvatar3.6 $RES

python3.12 -c "import flagtree.profiler._native; print('native OK')"
python3.12 -c "import flagtree.debugger as d; print('available =', d.is_available())"
```

实验运行于 CoreX 4.5.0 与 Python 3.12 容器，上游代码取自 `flagos-ai/OpenCourse`。安装时必须携带 FlagOS 软件源参数 `$RES`，并确认原生剖析扩展就绪且 `debugger.is_available()` 返回 `True`。

## Profiler 重放采集与三项高频实测陷阱

<!-- 大纲 Profiler 性能剖析与双树解读 -->

```bash
# 先直跑一遍验证即时编译并备份单次发射基准（首次编译静默约 75 秒）
python3.12 exp_profiler_tianshu.py
cp prof_tianshu.hatchet prof_tianshu_direct.hatchet

# 挂载厂商 ixKN 探针执行 20 轮受控核函数重放（约 81 秒）
flagtree-profiler --ixkn -b iluvatar -c shadow -k triton -n prof_tianshu \
  --ixkn-devices 0 --ixkn-section all --ixkn-launch-skip 2 --ixkn-launch-count 20 \
  --ixkn-export-profile prof_tianshu.ixkn exp_profiler_tianshu.py
```

实操须避开三处陷阱。其一，P-2 基础脚本生成的空树不能用查看器打开；其二，`--ixkn` 成功跑完退出码仍固定为 `245`，须以 `.hatchet` 文件落盘为准；其三，导出底层文件名实际带 `.ixkn-rep` 后缀。

## Hatchet 指标查询与双子树 nan 成因

![](fig/profiler_trees.svg){width=78%}

查询前永远先用 `--list` 核对当前平台支持的 20 项指标名称。同一个 `.hatchet` 内并存脚本语义标签树与底层核函数采集树且互不合并，因此查询任意指标时另一棵子树必然显示为 `nan`。

## 单次发射耗时与重放累加耗时的对比判读

```bash
# 20 轮 ixKN 重放累加耗时（151.92 ms / 123.51 ms）
flagtree-profiler-viewer -m flagtree.ir.host_launch_duration_ns,cpu_time/ns prof_tianshu.hatchet --print-sorted

# 无 ixKN 直跑真实单次发射耗时（0.32 ms / 0.38 ms）与核内指令级访存字节分解
flagtree-profiler-viewer -m flagtree.ir.host_launch_duration_ns prof_tianshu_direct.hatchet --print-sorted
flagtree-profiler-viewer -m flagtree.ir.memory_read_bytes,flagtree.ir.memory_write_bytes prof_tianshu.hatchet
```

`ixKN` 通过反复重放核函数搜集计数器，报告中的百毫秒级数值是重放累加值，真实单次主机发射仅约 0.3 至 0.4 毫秒。展开核函数子节点可进一步获得 `tt.load` 等指令级精确读写字节分解。

## Debugger 编译期插桩与两级采集粒度

<!-- 大纲 Debugger 核内语句与通道排错 -->

```bash
cd /root/flagprism-lab/flagtree_debugger
# 默认一级统计与一级地址摘要（低开销，适合日常逐语句排错）
python3.12 exp_debugger_tianshu.py

# 二级全量转储（将每条语句在每个通道的数值与地址保存为 .npy 文件）
FLAGTREE_DEBUGGER_RECORD_LEVEL=2 FLAGTREE_DEBUGGER_ADDR_LEVEL=2 python3.12 exp_debugger_tianshu.py
```

Debugger 在 Triton 编译期直接织入核函数，无需外部包裹器。在 `vector_add` 中一级报告可完整输出 4 字节步长的连续合并访存摘要；而在 `rmsnorm` 中二维行指针无法静态证明连续性，工具保守标记为 `not captured`。

## 一级报告逐语句锁定异常起源（D-5）

![](fig/nan_chain.svg){width=82%}

面对主机端输出的 8 个 `NaN`，一级报告仅用 6 秒便理清核内因果链，即 `tl.load` 读入 1 个零分母，`x / d` 首次产生 1 个无穷大，`tl.sqrt(ratio)` 将负数与负无穷大一并开方产生全部 8 个 `NaN`。

## 二级转储精确定位异常通道与访存地址（D-6）

```bash
python3 -I - <<'EOF'
import glob, numpy as np
art = sorted(glob.glob("/tmp/flagtree_debugger_nan_lv2/*_artifacts"))[-1] + "/"
root = np.load(glob.glob(art + "op8_inst0_*_value.npy")[0])
ratio = np.load(glob.glob(art + "op7_inst0_*_value.npy")[0])
print("bad lane indices:", np.where(np.isnan(root))[0].tolist())
print("ratio[:8]:", np.round(ratio[:8], 3).tolist())
EOF
```

开启二级转储后用 NumPy 读取对应算子 `.npy` 数组，可直接定位出错通道下标为 `0` 至 `7`，其中第 `3` 号通道为除零产生的 `-inf`，其余 `7` 个通道为负有限数开方所致，同时可核验每通道十六进制地址。

## 跨平台核函数工具链的能力边界与实验总结

<!-- 大纲 平台能力边界与实验总结 -->

![](fig/boundaries.svg){width=78%}

在异构加速卡软件栈演进过程中，剖析与调试工具遵循“可证则报、不可证则留空”的原则。分清重放累加与单次耗时、采用“一级锁语句、二级锁通道”的分层排错法，即可高效解决绝大多数核函数性能与数值故障。
