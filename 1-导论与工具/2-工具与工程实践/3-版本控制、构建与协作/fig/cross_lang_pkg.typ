// 语义化版本锁文件确定性解析与跨语言原生扩展混合打包流水线示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左半 依赖求解与锁文件固化
  rect((0, 0.62), (6.65, 5.95), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.32, 5.65), anchor: "center", text(fill: accent)[*语义化版本约束求解与密码学锁文件*])

  unit(draw, (0.26, 4.14), (6.39, 5.30),
    tiny[*声明式依赖清单（`pyproject.toml` / `Cargo.toml`）*\ 依语义化版本 `MAJOR.MINOR.PATCH` 声明兼容区间\ 如 `^1.26.0` 接纳兼容次版本但拒绝 `2.0.0` 破坏升级],
    bg: white, c: ink, w: 0.75pt)

  line((3.32, 4.14), (3.32, 3.70), stroke: 0.8pt + accent, mark: arrow(accent))
  content((3.48, 3.92), anchor: "west", tiny(text(fill: accent)[全图约束满足求解]))

  unit(draw, (0.26, 2.36), (6.39, 3.70),
    tiny[*精确锁文件（`uv.lock` / `Cargo.lock` 随源码入库）*\ 展平并固化全部直接与传递依赖的唯一精确版本号\ 记录每个下载发行包的 `SHA-256` 哈希摘要防篡改],
    new: true, w: 0.85pt)

  line((3.32, 2.36), (3.32, 1.90), stroke: 0.8pt + okc, mark: arrow(okc))
  content((3.48, 2.13), anchor: "west", tiny(text(fill: okc)[摘要核验离线还原]))

  unit(draw, (0.26, 0.86), (6.39, 1.90),
    tiny[*跨机器字节级可复现环境*\ 开发机、持续集成容器与集群节点装入一致依赖树],
    bg: okc.lighten(90%), c: okc, w: 0.8pt)

  // 右半 跨语言混合编译与轮子打包
  let rx = 7.00
  rect((rx, 0.62), (W, 5.95), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(40%))
  content((rx + 3.60, 5.65), anchor: "center", text(fill: ink)[*Python 前端与原生算子跨语言混合构建*])

  unit(draw, (rx + 0.26, 4.14), (rx + 3.40, 5.30),
    tiny[*Python 高层接口层*\ 模型图编排与自动微分\ 动态配置校验与易用封装],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (rx + 3.80, 4.14), (W - 0.26, 5.30),
    tiny[*C++ / CUDA / Rust 原生层*\ 多线程内存池与通信内核\ 高吞吐矩阵与注意力核函数],
    bg: warn.lighten(92%), c: warn, w: 0.75pt)

  line((rx + 1.83, 4.14), (rx + 2.60, 3.70), stroke: 0.8pt + accent, mark: arrow(accent))
  line((rx + 5.37, 4.14), (rx + 4.60, 3.70), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (rx + 0.26, 2.36), (W - 0.26, 3.70),
    tiny[*外部函数绑定与隔离元构建（`pybind11` + `CMake` / `Ninja`）*\ 导出零拷贝张量指针（DLPack / C ABI）与类型转换胶水\ 由 `scikit-build-core` 在隔离环境驱动编译生成 `.so`],
    new: true, w: 0.85pt)

  line((rx + 3.60, 2.36), (rx + 3.60, 1.90), stroke: 0.8pt + okc, mark: arrow(okc))
  content((rx + 3.75, 2.13), anchor: "west", tiny(text(fill: okc)[注入 `rpath` 并标记平台 ABI]))

  unit(draw, (rx + 0.26, 0.86), (W - 0.26, 1.90),
    tiny[*自包含二进制轮子包（`.whl`）*\ 封装 `.py` 源码与预编译动态库，用户免装编译器直接安装],
    bg: okc.lighten(90%), c: okc, w: 0.8pt)

  content((W / 2, 0.22), anchor: "center",
    small[锁文件消除时间推移带来的依赖漂移，隔离元构建与二进制轮子包打通高层快速迭代与底层极限性能的交付闭环])
})
