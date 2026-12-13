# 其他语言与虚拟机

## 一个栈和十二条指令

<!-- 大纲 栈式虚拟机与内存段 -->

::: 上下
![](fig/vm0.svg){width=78%}

```c
    case OP_PUSH: push(p->seg == S_CONST ? p->i : rd(addr(p->seg, p->i))); break;
    case OP_POP: wr(addr(p->seg, p->i), pop()); break;
    case OP_ADD: y = pop(); x = pop(); push(x + y); break;
    case OP_SUB: y = pop(); x = pop(); push(x - y); break;
    case OP_NEG: push(-pop()); break;
    case OP_EQ: y = pop(); x = pop(); push(x == y ? -1 : 0); break;
    case OP_LT: y = pop(); x = pop(); push(x < y ? -1 : 0); break;
    case OP_GT: y = pop(); x = pop(); push(x > y ? -1 : 0); break;
    case OP_AND: y = pop(); x = pop(); push(x & y); break;
    case OP_OR: y = pop(); x = pop(); push(x | y); break;
    case OP_NOT: push(~pop()); break;
    case OP_HALT: return;
```
:::

操作数的位置由栈顶约定好了，所以指令里不必出现寄存器名。比较的结果用 $-1$ 表示真，这样按位运算可以同时当逻辑运算用。

## 内存段与统一的 push 和 pop

::: {.并排 left=52%}
![](fig/seg.svg){width=100%}

```c
static int32_t addr(int seg, int32_t i) {
  switch (seg) {
  case S_LOCAL: return rd(R_LCL) + i;
  case S_ARG: return rd(R_ARG) + i;
  case S_THIS: return rd(R_THIS) + i;
  default: return STATIC_BASE + i;
  }
}
```
:::

编译器把变量映射到段加下标，虚拟机实现把段映射到真实地址。实测 13 条指令读了内存 40 次、写了 32 次，这就是不用寄存器换来的代价。

## 调用帧里放返回地址和各段基址

<!-- 大纲 控制流、函数调用与对象 -->

::: {.并排 left=36%}
![](fig/frame.svg){width=100%}

```c
static int32_t ret_seq(int32_t rv) {
  int32_t end = rd(R_LCL);
  int32_t ret = rd(end - 4);
  int32_t a = rd(R_ARG);
  wr(a, rv);
  wr(R_SP, a + 1);
  wr(R_THIS, rd(end - 1));
  wr(R_ARG, rd(end - 2));
  wr(R_LCL, rd(end - 3));
  return ret;
}
```
:::

返回值盖住第 0 个参数，于是调用者看到的是参数被换成了返回值。这套协议与 2.3.3 讲的真实机器栈帧是同一种设计，只是这里没有寄存器可用，连返回地址也压栈。

## 递归在这台机器上的伸缩

::: {.并排 left=44%}
![](fig/fib.svg){width=100%}

```c
    case OP_CALL:
      calls++;
      push(pc + 1);
      push(rd(R_LCL)); push(rd(R_ARG)); push(rd(R_THIS));
      wr(R_ARG, rd(R_SP) - 4 - p->i);
      wr(R_LCL, rd(R_SP));
      pc = label[p->seg];
      continue;
```
:::

实测 `fib(20)` 发生 21891 次调用、执行 251747 条字节码，栈最深到 103 个字：二十层各 5 个字，再加上搁在栈上的几个中间值。

## 堆上的对象与一张方法表

::: {.并排 left=48%}
![](fig/object.svg){width=100%}

```c
    case OP_CALLV: {
      int32_t self = rd(rd(R_SP) - p->i);
      int32_t mt = rd(self - 1);
      pc = do_call(rd(mt + p->seg), pc, p->i);
      continue;
    }
```
:::

实测一次方法调用比一次普通函数调用多 3 条指令、14 次读和 6 次写，其中真正花在查表分派上的只有 2 次读，其余都花在把接收者送进去。

## 基于对象的小语言与直接写屏

::: {.并排 left=38%}
![](fig/jack.svg){width=92%}

```c
    case OP_NEW:
      x = heap_top;
      heap_top += 1 + p->i;
      wr(x, p->seg);
      for (int32_t k = 0; k < p->i; k++) wr(x + 1 + k, 0);
      push(x + 1);
      break;
```
:::

Jack 有类和封装却没有继承与多态，不用的对象要自己释放。弱类型让整数可以当地址用，于是能用它写出自己的操作系统。

## 虚函数让对象多出一个指针

<!-- 大纲 C++ 的抽象与它的代价 -->

::: {.并排 left=52%}
![](fig/vtable.svg){width=100%}

```cpp
struct Shape {                                 // 有虚函数：对象里多出一个指向方法表的指针
  int w, h;
  virtual int area() const { return 0; }
  virtual ~Shape() = default;                  // 要经基类指针 delete，析构函数必须是虚的
};
```
:::

实测 `sizeof` 从 8 涨到 16，多的正好是一个指针。虚调用在反汇编里留下 `mov (%rdi),%rax` 与 `call *(%rax)`，而非虚的同一个计算被内联成一条 `imul`。

## RAII 让释放不再依赖记性

::: {.并排 left=40%}
![](fig/raii.svg){width=100%}

```cpp
class Buffer {
 public:
  explicit Buffer(std::size_t n) : n_(n), p_(static_cast<char *>(std::malloc(n))) {
    if (p_ == nullptr) throw std::bad_alloc();
    ++live_raii;
  }
  ~Buffer() { std::free(p_); --live_raii; }
  Buffer(const Buffer &) = delete;
  Buffer &operator=(const Buffer &) = delete;
  char *data() const { return p_; }
  std::size_t size() const { return n_; }

 private:
  std::size_t n_;
  char *p_;
};
```
:::

抛出异常时栈要展开，展开经过的每个局部对象都会被调用析构函数。实测同样中途抛异常，RAII 这一路一块不漏，手写 `free` 那一路漏掉一块。

## 模板是编译期的代码生成

::: 上下
![](fig/tmpl.svg){width=66%}

```cpp
template <typename T>
__attribute__((noinline)) T sum_sorted(std::vector<T> v) {
  std::sort(v.begin(), v.end());
  T t = T();
  for (const T &x : v) t = t + x;
  return t;
}
```
:::

泛型的代价不在运行时而在编译期。同一份源码按一个类型和六个类型各编一遍，实测目标文件的代码段从 2804 字节涨到 16324 字节。

## goroutine 与通道

<!-- 大纲 Go 把抽象交给运行时 -->

::: 上下
![](fig/chan.svg){width=82%}

```go
func worker(jobs <-chan int, out chan<- int, wg *sync.WaitGroup) {
	defer wg.Done() // 无论从哪条路径返回，这一句都会在返回前执行
	for j := range jobs {
		out <- j * j
	}
}
```
:::

一条 `go` 语句启动一个协程，调用方不等它。无缓冲通道上的一次收发是一次会合，同时完成了传数据和定次序两件事。

## 接口值是类型和数据两个字

::: {.并排 left=58%}
![](fig/iface.svg){width=100%}

```go
type ifaceRepr struct{ tab, data unsafe.Pointer }
```
:::

接口值要能回答动态类型是什么和值是什么，所以不可能只是一个指针。实测它占 16 字节，类型断言问的正是前一个字。这两个字的布局是 gc 这个实现的做法。

## 逃逸分析决定谁上堆

::: {.并排 left=36%}
![](fig/esc.svg){width=100%}

```go
//go:noinline
func stays(n int) int { // 局部数组用完就扔，编译器把它留在栈帧上
	var a [8]int
	for i := range a {
		a[i] = n + i
	}
	return a[n%8]
}

//go:noinline
func escapes(n int) *int { // 取了地址又返回出去，这个变量只能放到堆上
	v := n * 2
	return &v
}
```
:::

各调用一百万次，实测 `stays` 在堆上一个对象也没留下，`escapes` 留下一百万个。`go build -gcflags=-m` 把这个判断逐条打印出来。

## 把热点字节码翻译成 x86-64

<!-- 大纲 托管运行时的沙箱与即时编译 -->

::: 上下
![](fig/jit.svg){width=76%}

```c
static void emit_addr(int seg, int32_t i) {
  emit1(0x89); emit1(seg == S_ARG ? 0xD1 : 0xF1);
  emit1(0x81); emit1(0xC1); emit_imm32(i);
  if (bounds_check) { emit1(0x81); emit1(0xE1); emit_imm32(RAM_MASK); }
}
```
:::

页先以可读可写映射出来，填完机器码再 `mprotect` 成可读可执行，然后当成函数指针跳进去。十五条字节码编出 145 字节机器码，实测比解释执行快 7 倍上下。

## 每次访存都过一道边界检查

::: 上下
![](fig/bound.svg){width=92%}

```c
static int32_t rd(int32_t a) {
  reads++;
  return ram[a & RAM_MASK];                    // 掩码就是沙箱的边界检查，写在这一处
}
```
:::

不信任的代码碰不到宿主的其他内存，能力只能由宿主显式交给它。WebAssembly 的线性内存是这个思路的代表，不过规范要求越界时陷入，而不是像这里一样折回去。
