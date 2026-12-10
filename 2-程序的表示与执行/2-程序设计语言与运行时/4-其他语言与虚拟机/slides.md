# 其他语言与虚拟机

## 本小节要回答的问题

- C 之外，系统代码里还有哪些语言要能读懂？
    - Jack：极简的基于对象的语言
    - C++：在 C 上加抽象，不要运行时
    - Go：C 的骨架 + 垃圾回收 + 语言级并发
- 在语言和机器之间插一层虚拟机会怎样？
    - 栈式虚拟机、内存段、调用协议
    - 托管运行时：沙箱与即时编译

## 本小节的范围

- Jack 编译器、AOT 与 JIT 的一般区别：见“编译过程与编译前端”
- RAII、智能指针、垃圾回收：见“内存管理与堆分配器”
- C++ 名字修饰：见“汇编、目标文件、链接与装载”
- Go 并发模式：见“协程与 Go 并发模式”
- C++/Go 内存模型：见“语言内存模型与原子操作”
- 真实处理器的调用约定：见“程序的机器级表示”

## 基于对象的编程与 Jack 语言

## Jack：为编译器而设计的小语言

- 类、字段、三种子程序：`constructor` / `function` / `method`
- 五种语句：`let` `do` `if` `while` `return`
- 三种基本类型 `int` `char` `boolean` + 类类型
- 别扭的设计都为编译器服务
    - 每条语句首个记号决定类型 → 语法分析只看一个记号
    - 无运算符优先级：`2 + 3 * 4` 无定义，要加括号
    - 弱类型：整数可当地址，对象可当数组 → 能用 Jack 写 OS
- 语言极小，能力由标准类库（Jack OS 八个类）扩展

## 基于对象与交互式图形程序

- 有类和封装，**没有继承和多态**
    - 字段全私有；构造函数 `return this` 返回堆上基址
    - 无垃圾回收：`dispose` 里调 `Memory.deAlloc(this)`
- Square Dance：`Square` + `SquareGame` + `Main`
    - 事件循环：忙等 `Keyboard.keyPressed()`，等待时持续移动
- 精灵图：同一个 16×16 图形
    - 逐点 `Screen.drawPixel`：75 次
    - `Memory.poke` 直接写屏：16 次

## C++ 与 Go 语言要点

## 为什么是这两门

| | C++ | Go |
|---|---|---|
| 出发点 | C + 抽象，不用不付代价 | C 的骨架 + 安全 + 并发 |
| 内存 | 手工 / RAII | 垃圾回收 |
| 常见于 | 数据库、浏览器、LLVM、DL 框架底层 | 云基础设施、分布式系统 |

- 目标：读懂系统代码里最常见的写法
- 并知道它们在机器层面意味着什么

## 引用：自动解引用的别名

```cpp
void add_bonus(int &score) { score += 5; }

int s = 90;
add_bonus(s);       // s == 95，调用处不写 &
```

- 机器层面：传的就是地址，和指针参数几乎一样
- 语言规则：必须初始化、不能为空、不能改绑
- 大对象只读传参：`const std::string &s`
- 不想影响调用者 → 按值传

## 引用也会悬空

```cpp
int &bad() {
    int local = 42;
    return local;   // 返回后栈空间已失效
}
```

- “用引用就不会段错误”是错的
- vector 扩容后，指向元素的引用同样失效
- 引用只去掉了“未初始化”和“空”两类错误
- 生存期仍由程序员负责

## 类、作用域与 this

```cpp
class Rect {
    int w, h;                           // 默认 private
public:
    Rect(int w, int h) : w(w), h(h) {}
    int area() const;
};
int Rect::area() const { return w * h; }  // 漏了 Rect:: → out of scope
```

- `public` / `private` / `protected` / `friend`
- `this` = 隐藏的第一个参数（与 Jack 的方法相同）
- 成员函数不能直接当回调：要先绑定对象

## 初始化列表

```cpp
class Bicycle {
    Tire front, back;   // Tire 只有 Tire(int)
public:
    // Bicycle(int n) { front = Tire(n); ... }  错：需先默认构造
    Bicycle(int n) : front(n), back(n) {}
};
```

- 初始化列表 = 诞生时构造；函数体赋值 = 先构造再覆盖
- 必须用的场合：`const` 成员、引用成员、无默认构造的成员
- 初始化顺序 = **声明顺序**，与列表书写顺序无关

## 拷贝构造与 `= delete`

- `Object b = a;` 调用拷贝构造函数
- 默认：逐成员复制
- 复制没有意义或很危险的类型把它删掉
    - 互斥锁：复制出两把独立的锁
    - `std::unique_ptr`：复制出两个所有者
- 报错“use of deleted function”
    - 改用引用 / 指针，或 `std::move` 转移所有权

## 模板：编译期生成代码

```cpp
template <typename T>
const T &max_of(const T &a, const T &b) { return a < b ? b : a; }

max_of(3, 7);       // 实例化 max_of<int>
max_of(2.5, 1.0);   // 实例化 max_of<double>
```

- 对比 `qsort` 的 `void *`：有类型检查、可内联
- 代价：每种类型一份代码（膨胀）、定义须在头文件、报错难读
- `vector<int>`、`map<int, string>` 都是类模板实例

## STL 容器

| 容器 | 底层 | 代价 |
|---|---|---|
| `vector` / `string` | 连续动态数组 | 尾插均摊 $O(1)$，下标 $O(1)$ |
| `map` / `set` | 红黑树 | $O(\log n)$，有序 |
| `unordered_map` / `unordered_set` | 哈希表 | 平均 $O(1)$ |
| `deque` / `list` | 分段数组 / 双向链表 | 两端插入 $O(1)$ |

- 先查标准库，再考虑自己写

## 迭代器与区间

```cpp
for (auto it = v.begin(); it != v.end(); ++it) cout << *it;
for (int x : v)  cout << x;     // 复制每个元素
for (int &x : v) x *= 2;        // 引用才能修改
std::sort(v.begin(), v.end());
```

- 迭代器 = 推广的指针：`*` 和 `++`，含义由容器决定
- 区间 $[begin, end)$：`end()` 指向末尾**之后**
- 算法只认区间 → 同一个 `sort` / `find` 通用于各容器
- 陷阱：vector 扩容使迭代器全部失效

## 从函数指针到 lambda

- 函数指针只能指向有名字的函数，看不到调用处的局部变量
- lambda：`[捕获](参数) { 函数体 }`

```cpp
void apply(vector<int> &v, function<int(int)> op) {
    for (int &x : v) x = op(x);
}
apply(v, [delta](int x) { return x + delta; });       // 按值
apply(v, [&calls](int x) { ++calls; return 2 * x; }); // 按引用
```

## 捕获方式

| 写法 | 含义 |
|---|---|
| `[x]` | 创建时复制一份 |
| `[&x]` | 用外面那个变量本身 |
| `[this]` | 可访问成员 |
| `[=]` / `[&]` | 全部按值 / 按引用 |

- 可混写：`[this, val, &result]`
- 只需捕获局部变量；全局、静态变量直接可用

## lambda 在机器层面：闭包对象

```cpp
// [delta](int x) { return x + delta; } 大致等价于
struct __lambda_1 {
    int delta;                                    // 捕获的值
    int operator()(int x) const { return x + delta; }
};
```

- 按值捕获发生在**创建**时；要修改副本须加 `mutable`
- 按引用捕获只存地址 → lambda 活得更久就悬空
- 多线程传任务的主要方式：想清楚复制还是共享

## 例：lower_bound + lambda

```cpp
// 偏移表按关键词字典序排列；base 是映射文件起址
const uint32_t *pos = std::lower_bound(offsets, offsets + n, word,
    [this](uint32_t off, const std::string &key) {
        return strcmp(base + off, key.c_str()) < 0;
    });
if (pos != offsets + n && word == base + *pos) { /* 找到 */ }
```

- 原始指针就是迭代器
- `comp(元素, 值)`：元素应排在值之前时为真
- `lower_bound` 只给位置，还要判断是否相等

## Go：带垃圾回收的 C

- 2007 年 Google，Griesemer / Pike / Thompson；1.0 于 2012 年 3 月
- 相对 C 的变化
    - 垃圾回收；有指针，无指针算术
    - 切片带长度，越界在运行时报错
    - 内建 `map`、`chan`；多返回值、闭包
    - 接口：实现了方法就自动满足，无继承
    - 错误作为最后一个返回值
- 编译器严格：未用的变量、未用的包都是**错误**

## Go 代码的样子

```go
func parsePort(s string) (int, error) {
    n, err := strconv.Atoi(s)
    if err != nil {
        return 0, fmt.Errorf("bad port %q: %w", s, err)
    }
    return n, nil
}

f, err := os.Open("config.txt")
if err != nil { log.Fatal(err) }
defer f.Close()     // 函数返回时执行
```

## goroutine：廉价的线程

- `go f(x)`：新开一个执行流，当前流不等待
- 语义上就是共享地址空间的线程
- 实现上是多对多
    - 运行时预建若干 OS 线程（约每核一个），自己调度 goroutine
    - 初始栈只有几 KB，按需增长；切换在用户态
- 为 I/O 并发：尽管多开（每连接、每网页一个）
- 为计算并行：不超过核数
- `main` 返回整个程序就结束 → 用 `WaitGroup` 或通道等待

## 闭包与循环变量

```go
for i := 0; i < 3; i++ {
    go func() { fmt.Println(i) }()   // Go 1.22 前：共享同一个 i
}
// 旧代码的修正写法
for i := 0; i < 3; i++ {
    go func(i int) { fmt.Println(i) }(i)
}
```

- 闭包捕获变量本身，不是值
- Go 1.22 起每次迭代一个新变量，但旧代码仍常见

## 通道与通信顺序进程

- CSP（Hoare，1978）：顺序执行流 + 只靠消息通信
- “不要通过共享内存来通信，而要通过通信来共享内存”
- 就是 Unix 管道：`cat *.txt | wc -l`

```go
c := make(chan int)       // 无缓冲：收发双方会合
b := make(chan Job, 100)  // 有缓冲：有界队列
c <- 42; v := <-c
close(b); for j := range b { ... }
```

## 通道也规定了内存顺序

```go
go setup()             // setup: msg = "hello"; done = true
for !done { }          // 数据竞争：可能死循环或读到空 msg
```

- 编译器、处理器可重排单线程看不出的读写
- 规则：发送**先行发生于**对应接收完成

```go
done := make(chan struct{})
go func() { msg = "hello"; close(done) }()
<-done; fmt.Println(msg)   // 一定看到 "hello"
```

- 推论：发前写、收后读 → 所有权转移，无需加锁

## 例：用通道并行求和

```go
results := make(chan int)
n := 0
for lo := 0; lo < len(a); lo += chunk {
    hi := min(lo+chunk, len(a)); n++
    go func(part []int) {
        s := 0
        for _, x := range part { s += x }
        results <- s          // 传值 + 宣告完成
    }(a[lo:hi])
}
total := 0
for i := 0; i < n; i++ { total += <-results }
```

- 同一模式：6.5840 爬虫的协调者用计数判断结束

## select

```go
select {
case job := <-jobs:
    handle(job)
case <-time.After(time.Second):
    fmt.Println("timeout")
default:
    // 都没就绪时立即执行
}
```

- 有就绪分支就执行；多个就绪时随机选
- 无 `default` 则阻塞；有 `default` = 非阻塞收发

## 锁还是通道

- 两种风格几乎都能解决问题
    - 核心是一份共享状态 → `sync.Mutex` / `sync.Cond`
    - 核心是数据流或事件 → 通道
- 通道的坑：没人接收、互相等待 → 死锁
    - `all goroutines are asleep - deadlock!`
    - 不适合“踢醒”可能没在等的 goroutine
- 调试：`go test -race`（没报 ≠ 没有竞争）
- `SIGQUIT`（Ctrl+\\）打印所有 goroutine 的栈

## 栈式虚拟机与内存段

## 两级编译与栈运算

- $n$ 种语言 × $m$ 种机器：$n \times m$ → $n + m$
- P-code（Pascal，70 年代）→ Java 字节码 → .NET IL
- 代价：生成的机器码更长更慢
- 栈机：`push` / `pop` + `add sub neg eq gt lt and or not`
    - 真 = $-1$（全 1），假 = $0$
    - 任意表达式按后序遍历即可翻译
- 栈不是必需的：Android Dalvik/ART 是寄存器式

## 八个内存段与标准映射

| 段 | 用途 | Hack 上的位置 |
|---|---|---|
| `local` / `argument` | 局部变量 / 参数 | 基址在 `LCL` / `ARG` |
| `this` / `that` | 对象字段 / 数组元素 | 基址在 `THIS` / `THAT` |
| `pointer` | 存 `THIS`、`THAT` | `RAM[3..4]` |
| `temp` | 8 个临时单元 | `RAM[5..12]` |
| `static` | 静态变量 | 符号 `Foo.i`，汇编器从 16 分配 |
| `constant` | 只能 push | 无存储 |

- `SP` 在 `RAM[0]`；栈从 256 开始；堆从 2048 开始

## 虚拟机的控制流、函数调用与实现

## 分支与调用协议

- 分支：`label` / `goto` / `if-goto`（弹栈顶，非 0 就跳）
- 函数：`function f k` / `call f n` / `return`
- `call`：压返回地址与 `LCL ARG THIS THAT`；`ARG = SP-5-n`；`LCL = SP`
- `function f k`：压 k 个 0
- `return`：返回值写入 `ARG[0]`，`SP = ARG+1`，恢复四个指针，跳回
- 递归自然成立；标号改写为 `f$L`
- 启动：`SP = 256`，`call Sys.init 0`

## 三种实现方式

- 原生：硬件直接支持栈和 VM 命令
- 仿真：高级语言写解释器
    - VM 仿真器：显示栈与段，测试脚本设定基址做单元测试
- 翻译：每条命令译成一段机器指令
    - VM 翻译器 = `Parser` + `CodeWriter`
    - 一个目录的所有 `.vm` → 一个 `.asm`，开头加启动代码

## 解释器无处不在：仙剑的脚本

- 游戏逻辑写成脚本指令 `{操作码, 三个操作数}`
- `PAL_InterpretInstruction`：大 `switch` 译码，返回下一条的位置
    - 改变游戏状态；也有条件跳转
- 引擎 = 处理器，脚本 = 程序，脚本入口 = 函数指针
- 触发脚本：事件发生时运行到结束
- 自动脚本：每帧执行一条，像时钟中断
- 只改脚本和资源就能做出“民间版本”

## 托管运行时：沙箱与即时编译

## 托管代码与沙箱

- 托管代码：C# → IL → CLR；对应非托管的 C++
- 运行时能检查：字节码易于验证
- 沙箱：程序碰不到宿主内存
- 类型安全 + GC：消灭内存踩踏、栈破坏、悬空指针
- 消灭不了：死循环、耗尽资源、运行时自身的漏洞
    - 更强的隔离 → 进程 / 机器 + 消息（客户端/服务）
- 同一思想进了内核：eBPF 验证器 + JIT

## 解释、JIT 与 AOT

| 方式 | 做法 | 代价 |
|---|---|---|
| 解释 | 逐条取指、译码、分派 | 慢一个数量级以上 |
| JIT（HotSpot） | 统计热点，C1 先编、C2 再深度优化 | 预热期慢，占 CPU 和内存 |
| AOT（Native Image） | 构建时编成本地可执行文件 | 失去可移植和部分动态特性 |

- GraalVM：一个虚拟机跑多种语言
- WebAssembly：为沙箱设计的可移植字节码，从浏览器走向服务端
