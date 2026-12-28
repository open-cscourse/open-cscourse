# 版本控制、构建与协作

## 本节逻辑脉络与核心问题

<!-- 大纲 内容寻址对象图与历史拓扑 -->

![](fig/roadmap.svg){width=74%}

多人并发演进跨语言大工程须兼顾历史可逆、主干稳定与秒级重编。本节依次剖析 Git 内容寻址对象图、持续集成评审门禁、构建有向无环图与跨语言依赖打包。

## Git 内容寻址对象图与分支历史拓扑变换

![](fig/git_dag.svg){width=73%}

Git 按密码学散列寻址 `blob`、`tree` 与 `commit` 三类不可变对象，分支仅为 40 字节提交哈希引用；三路合并保留双亲分叉轨迹，变基则在新基底后重放单线历史。

## 三路合并冲突判定与二分历史缺陷定位

::: {.并排 left=50%}
```python
def three_way_merge(base_tree, ours_tree, theirs_tree):
    """对比最近公共祖先与两侧快照，自动合并单侧改动并标记双侧异向冲突。"""
    merged, conflicts = {}, []
    paths = sorted(set(base_tree) | set(ours_tree) | set(theirs_tree))
    for p in paths:
        b, o, t = base_tree.get(p), ours_tree.get(p), theirs_tree.get(p)
        if o == t:
            if o is not None:
                merged[p] = o
        elif o == b:
            if t is not None:
                merged[p] = t
        elif t == b:
            if o is not None:
                merged[p] = o
        else:
            conflicts.append(p)
    return merged, conflicts
```

```python
def git_bisect_first_bad(commits, is_good_fn):
    """在已知首提交正常且末提交故障的线性历史中二分定位首个引入缺陷的提交。"""
    lo, hi = 0, len(commits) - 1
    probed = []
    while lo + 1 < hi:
        mid = (lo + hi) // 2
        probed.append(commits[mid])
        if is_good_fn(commits[mid]):
            lo = mid
        else:
            hi = mid
    return commits[hi], probed
```
:::

三路合并对照最近公共祖先自动采纳单侧改动并拦截双侧异向冲突；二分搜索在千次提交间仅需十步即可锁定引入回归缺陷的首笔提交。

## 代码评审、静态分析与持续集成容器门禁

<!-- 大纲 代码评审、静态检查与持续集成 -->

![](fig/ci_pipeline.svg){width=74%}

短周期分支推送拉取请求后，隔离容器自动执行格式化与语法树静态分析、跨平台确定性构建及回归测试；机器全绿后人工评审聚焦模块契约与并发异常安全。

## 构建有向无环图与局部改动增量传播

<!-- 大纲 构建有向无环图与增量缓存 -->

![](fig/build_dag.svg){width=74%}

多源文件编译链接建模为无环依赖图，仅重编受改动波及的下游子图；经典 Make 比对文件时间戳与 `-MMD` 头文件依赖，现代系统升级为动作内容哈希判定。

## 基于拓扑排序与动作摘要的确定性增量构建

```python
def incremental_build(rules, source_files, action_cache):
    """按拓扑序遍历构建有向无环图，比对命令参数与输入内容摘要执行最小增量构建。"""
    digests = {k: hashlib.sha256(v.encode()).hexdigest() for k, v in source_files.items()}
    rebuilt, skipped = [], []
    for target in topological_order(rules):
        spec = rules[target]
        dep_sig = "|".join(f"{d}={digests[d]}" for d in spec["deps"])
        act_digest = hashlib.sha256(f"{spec['cmd']}||{dep_sig}".encode()).hexdigest()
        if action_cache.get(target) == act_digest:
            skipped.append(target)
        else:
            action_cache[target] = act_digest
            rebuilt.append(target)
        digests[target] = act_digest
    return rebuilt, skipped
```

调度器将命令行标志与全部声明输入的内容哈希合算为动作摘要，既杜绝仅改编译宏时的漏编与切分支假重编，又支持全团队共享远程构建缓存。

## 语义化版本、锁文件与跨语言混合构建

<!-- 大纲 依赖锁定与跨语言混合构建 -->

![](fig/cross_lang_pkg.svg){width=74%}

密码学锁文件固化整棵传递依赖树的精确版本与 `SHA-256` 摘要；跨语言混合工程经 `pybind11` 与隔离元构建将 Python 前端同原生 `.so` 封装进自包含二进制轮子包。

## 语义化版本兼容判定与锁文件摘要核验

::: {.并排 left=50%}
```python
def caret_compatible(version, req_min):
    """校验候选版本号 (major, minor, patch) 是否满足语义化版本插入符契约 ^req_min。"""
    if version < req_min:
        return False
    if req_min[0] > 0:
        return version[0] == req_min[0]
    if req_min[1] > 0:
        return version[0] == 0 and version[1] == req_min[1]
    return version == req_min
```

```python
def verify_lockfile(lock_entries, artifact_blobs):
    """逐项核对下载发行包的精确版本号与 SHA-256 摘要是否同入库锁文件完全吻合。"""
    mismatches = []
    for pkg, expected in sorted(lock_entries.items()):
        actual = artifact_blobs.get(pkg)
        if actual is None or actual["version"] != expected["version"]:
            mismatches.append((pkg, "version_mismatch"))
            continue
        digest = hashlib.sha256(actual["payload"].encode("utf-8")).hexdigest()
        if digest != expected["sha256"]:
            mismatches.append((pkg, "hash_mismatch"))
    return len(mismatches) == 0, mismatches
```
:::

插入符契约接纳向后兼容的次版本升级并拦截破坏性主版本跃迁；随库提交的锁文件通过字节级散列核验消除依赖时间漂移与篡改隐患。

## 三代构建体系对比与协同工程闭环

| 构建体系代表 | 抽象粒度 | 增量过期判据 | 跨平台与头文件管理 | 跨机器远程缓存 |
|---|---|---|---|---|
| 经典 Make | 文件目标与命令 | 文件修改时间戳 `mtime` | `-MMD` 扫描加手写分支 | 需外挂 `ccache` |
| CMake + Ninja | 模块化目标属性 | `mtime` 加极速命令日志 | 自动探测异构工具链 | 配 `sccache` 共享目标块 |
| Bazel / Buck2 | 密封沙箱构建动作 | 命令参数与输入内容哈希 | 强制显式边界与沙箱隔离 | 原生支持全图分布式缓存 |

内容寻址历史图、容器持续集成评审门禁、动作哈希增量构建与锁文件跨语言打包协同联动，共同奠定大型系统可复现研发的工程基石。
