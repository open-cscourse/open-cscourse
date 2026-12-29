// 语义化版本锁文件确定性解析与跨语言原生扩展轮子打包
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左半 依赖求解与锁文件固化
  rect((0.0, 0.25), (7.9, 5.85), radius: 0.14, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.95, 5.48), anchor: "center", small(text(fill: accent)[*语义化版本求解与密码学锁文件*]))

  unit(draw, (0.35, 3.85), (7.55, 5.05),
    tiny[*依赖清单（`pyproject.toml` / `Cargo.toml`）*\ 声明兼容区间如 `^1.26.0` 拦截主版本破坏升级], bg: white, c: ink)

  line((3.95, 3.85), (3.95, 3.30), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (0.35, 2.05), (7.55, 3.30),
    tiny[*入库锁文件（`uv.lock` / `Cargo.lock`）*\ 钉死全树精确版本与发行包 SHA-256 摘要], new: true)

  line((3.95, 2.05), (3.95, 1.50), stroke: 0.85pt + okc, mark: arrow(okc))

  unit(draw, (0.35, 0.50), (7.55, 1.50),
    tiny[*跨开发机、容器与集群字节级一致还原*], bg: okc.lighten(90%), c: okc)

  // 右半 跨语言混合编译与轮子打包
  rect((8.3, 0.25), (16.6, 5.85), radius: 0.14, stroke: 0.85pt + ink, fill: grey.lighten(45%))
  content((12.45, 5.48), anchor: "center", small(text(fill: ink)[*跨语言隔离编译与二进制轮子打包*]))

  unit(draw, (8.65, 3.85), (12.25, 5.05),
    tiny[*Python 前端层*\ 图编排与高层接口], bg: white, c: accent)

  unit(draw, (12.65, 3.85), (16.25, 5.05),
    tiny[*C++ / CUDA / Rust*\ 高吞吐原生算子], bg: bad.lighten(92%), c: bad)

  line((10.45, 3.85), (11.4, 3.30), stroke: 0.8pt + accent, mark: arrow(accent))
  line((14.45, 3.85), (13.5, 3.30), stroke: 0.8pt + bad, mark: arrow(bad))

  unit(draw, (8.65, 2.05), (16.25, 3.30),
    tiny[*`pybind11` / DLPack 零拷贝绑定 + CMake / Ninja*\ 隔离环境编译 `.so` 并修正 `rpath`], new: true)

  line((12.45, 2.05), (12.45, 1.50), stroke: 0.85pt + okc, mark: arrow(okc))

  unit(draw, (8.65, 0.50), (16.25, 1.50),
    tiny[*自包含二进制轮子包（`.whl`）免编译器安装*], bg: okc.lighten(90%), c: okc)
})
