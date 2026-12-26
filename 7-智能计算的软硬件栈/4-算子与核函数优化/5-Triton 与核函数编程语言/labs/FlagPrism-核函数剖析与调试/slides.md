# FlagPrism 核函数剖析与调试

## 编译期源码映射与运行期双端解耦架构

<!-- 大纲 跨芯片观测架构与双工具分工 -->

![](fig/architecture.svg){width=68%}

加速卡核函数并发通道多且经历多层编译变换，传统断点难以介入。FlagPrism 编译期把携带整数编号的静态源码映射表留在主机，仅向核函数织入紧凑缓冲写指令，事后解码还原源码级报告。

## FlagPrism Profiler 与 Debugger 的路径分工

![](fig/workflow.svg){width=76%}

两个工具打包于同一联合构建 FlagTree 轮子中。Profiler 借助外部 CLI 在进程启动时挂载厂商 `ixKN` 硬件重放探针并输出 Hatchet 性能树；Debugger 直接在编译期织入核函数二进制，用普通 `python3.12` 即可按两级粒度排错。

## 待测双核函数精读与指针访存特征对比

<!-- 大纲 待测 Triton 核函数与标注精读 -->

![](fig/kernels_mem.svg){width=76%}

实验选取 `vector_add`（算术强度约 $0.083$ FLOP/B，一维仿射连续指针编译期可静态证明）与 `rmsnorm`（整行驻留片上做块内归约，算术强度约 $0.33$ FLOP/B，采用二维运行期跨步指针）构成鲜明对照。

## 核函数源码与理论指标钩子标注

::: {.并排 left=52%}
```python
@triton.jit(launch_metadata=rmsnorm_metadata)
def rmsnorm_kernel(x_ptr, w_ptr, out_ptr,
                   n_rows, n_cols, eps,
                   BLOCK_SIZE: tl.constexpr):
    row = tl.program_id(axis=0)
    cols = tl.arange(0, BLOCK_SIZE)
    mask = cols < n_cols
    x = tl.load(x_ptr + row * n_cols + cols,
                mask=mask, other=0.0)
    xf = x.to(tl.float32)
    mean_sq = tl.sum(xf * xf, axis=0) / n_cols
    rstd = 1.0 / tl.sqrt(mean_sq + eps)
    w = tl.load(w_ptr + cols, mask=mask, other=0.0)
    tl.store(out_ptr + row * n_cols + cols,
             (xf * rstd).to(x.dtype) * w, mask=mask)
```

```python
def rmsnorm_metadata(grid, metadata, args):
    rows = args["n_rows"]
    cols = args["n_cols"]
    return {
        "name": "rmsnorm",
        "flops32": float(rows * cols * 4),
        "bytes": int(rows * cols * 4 * 3),
    }

# 在 shadow 模式下按业务模块手工划分作用域
with profiler.scope("elementwise",
                    {"bytes": n * 4 * 3}):
    for _ in range(20):
        out_add = vector_add(x, y)
```
:::

`rmsnorm` 用单实例驻留整行做平方和归约；配合 `launch_metadata` 与 `profiler.scope` 可将理论指标与调用层次一并写入报告。

## Profiler 单次直跑与受控硬件重放采集

<!-- 大纲 Profiler 性能采集与双树报告解读 -->

```bash
cd /root/flagprism-lab/flagtree_profiler
# 第一步直跑完成首次即时编译（静默约 75 秒），并留存无重放单次发射基准
python3.12 exp_profiler_tianshu.py
cp prof_tianshu.hatchet prof_tianshu_direct.hatchet

# 第二步挂载 ixKN 探针跳过 2 次预热并精确采集 20 次核函数发射
flagtree-profiler --ixkn -b iluvatar -c shadow -k triton -n prof_tianshu \
  --ixkn-devices 0 --ixkn-section all --ixkn-launch-skip 2 --ixkn-launch-count 20 \
  --ixkn-export-profile prof_tianshu.ixkn exp_profiler_tianshu.py
```

实操时需注意 `--ixkn` 成功完成后进程退出码仍固定为 `245`，应以 `.hatchet` 文件落盘作为成功标志；导出的底层原始重放文件自动带有 `.ixkn-rep` 后缀。

## Hatchet 指标查询与双子树并存机制

![](fig/profiler_trees.svg){width=76%}

查询前先执行 `flagtree-profiler-viewer --list` 核对当前文件支持的 20 项指标。脚本侧语义标签树与底层核函数采集树并存于 `ROOT` 下且互不合并，各自只填充本路径指标，另一半节点显示 `nan` 属于正常结构。

## 重放累加耗时、单次发射耗时与指令访存分解

```bash
# 查看 20 轮 ixKN 重放累加发射耗时（rmsnorm 151.92 ms，vector_add 123.51 ms）
flagtree-profiler-viewer -m flagtree.ir.host_launch_duration_ns,cpu_time/ns prof_tianshu.hatchet --print-sorted

# 对照无重放直跑单次发射耗时（0.321 ms / 0.382 ms）与核内指令级读写字节分解
flagtree-profiler-viewer -m flagtree.ir.host_launch_duration_ns prof_tianshu_direct.hatchet --print-sorted
flagtree-profiler-viewer -m flagtree.ir.memory_read_bytes,flagtree.ir.memory_write_bytes prof_tianshu.hatchet
```

`ixKN` 通过多轮重放搜集硬件事件，百毫秒级数字是重放累加值，仅用于比较核间相对轻重，真实单次主机发射仅约 0.3 至 0.4 毫秒；展开核函数子节点还可直接读取 `11:tt.load` 等指令级精确访存字节。

## Debugger 核内定向插桩与静态指针可证性

<!-- 大纲 Debugger 核内语句追踪与通道定位 -->

::: {.并排 left=52%}
```python
debugger.configure(
    output_dir=Path("/tmp/flagtree_debugger_tianshu"),
    record_capacity=4096,
)
# 必须在目标核函数首次编译前激活管线
debugger.activate(level=1, addr_level=1)

@triton.jit
def vector_add_kernel(x_ptr, y_ptr, out_ptr,
                      n_elements, BLOCK: tl.constexpr):
    offs = tl.program_id(0) * BLOCK + tl.arange(0, BLOCK)
    mask = offs < n_elements
    ftl.debug_collect_start(level=1, addr_level=1)
    x = tl.load(x_ptr + offs, mask=mask, other=0.0)
    y = tl.load(y_ptr + offs, mask=mask, other=0.0)
    tl.store(out_ptr + offs, x + y, mask=mask)
    ftl.debug_collect_end()
```

```text
statement: x = tl.load(x_ptr + offsets, ...)
  [result x]:
    summary:
      element_count: [256 (U64), ...]
      nan_count    : [0 (U64), ...]
      mean         : [127.5 (F32), ...]
    address_summary(load from):
      status              : [complete, ...]
      active_lane_count   : [256, ...]
      address_span_bytes  : [1024, ...]
      address_stride_bytes: [4, ...]
      address_pattern     : [contiguous, ...]
```
:::

调试器仅采集圈定区间。一维仿射指针可输出完整连续摘要；`rmsnorm` 的二维跨步指针超出静态可证集，保守标为 `not captured`。

## 一级摘要逐语句追踪 NaN 演化链

![](fig/nan_chain.svg){width=80%}

在 `exp_catch_nan.py` 中，主机端仅能看到前 8 个输出变成 `NaN`。一级报告逐句还原出完整因果链，`d = tl.load` 潜伏 1 个零分母，`ratio = x / d` 首现 1 个无穷大且最小值为 `-4`，`tl.sqrt` 将负数与负无穷大一并开方产生 8 个 `NaN`。

## 二级张量转储精确定位出错通道与修复方案

::: {.并排 left=48%}
```python
# 1. 修复 buggy_kernel 的两处数值隐患
d_safe = tl.where(d == 0, 1.0, d)
ratio = x / d_safe
root = tl.sqrt(tl.maximum(ratio, 0.0))

# 2. 开启二级转储后用 inspect_lanes.py 检索
root = np.load(f"{art}/op8_inst0_rec33_value.npy")
ratio = np.load(f"{art}/op7_inst0_rec30_value.npy")
print(np.where(np.isnan(root))[0].tolist())
```

```text
异常通道下标:
  [0, 1, 2, 3, 4, 5, 6, 7]

前 8 个通道的 ratio 值:
  [-4.0, -3.4667, -2.9333, -inf,
   -1.8667, -1.3333, -0.8, -0.2667]

前 8 个通道读取 x 的十六进制地址:
  ['0x7df2c4200000', '0x7df2c4200004',
   '0x7df2c4200008', ...]
```
:::

升至二级采集读取 `.npy` 转储文件，可证实通道 `3` 除零得 `-inf`、其余 7 通道为负数，再用 `tl.where` 与 `tl.maximum` 修复。

## 异构核函数工具链的能力版图与方法总结

<!-- 大纲 平台能力版图与排错方法总结 -->

![](fig/boundaries.svg){width=76%}

跨芯片工具链普遍遵循“可证则报、不可证则明示留空”的设计准则。掌握“先直跑建基准、再受控重放看相对瓶颈”的剖析流程，配合“一级摘要锁语句、二级转储锁通道”的分层调试法，即可系统解决核函数性能与数值难题。
