// C++：构造与析构、RAII、引用与指针。两个函数做同一件事，一个把释放交给析构函数，
// 一个手写 free；都在中途抛出异常，看谁漏了。编译：g++ -std=c++20 -O2 raii.cpp
#include <cstdio>
#include <cstdlib>
#include <stdexcept>

static int live_raii = 0;                      // 还没归还的 Buffer 个数
static int live_manual = 0;                    // 还没归还的手工分配块数

// 资源在构造函数里取得，在析构函数里归还，对象的生存期就是资源的生存期。
class Buffer {
 public:
  explicit Buffer(std::size_t n) : n_(n), p_(static_cast<char *>(std::malloc(n))) {
    if (p_ == nullptr) throw std::bad_alloc();
    ++live_raii;
  }
  ~Buffer() { std::free(p_); --live_raii; }    // 析构函数不抛异常
  Buffer(const Buffer &) = delete;             // 资源独占，拷贝一份会导致释放两次
  Buffer &operator=(const Buffer &) = delete;
  char *data() const { return p_; }
  std::size_t size() const { return n_; }

 private:
  std::size_t n_;
  char *p_;
};

static void with_raii(bool fail) {
  Buffer b(1024);
  b.data()[0] = 'x';
  if (fail) throw std::runtime_error("boom");  // 栈展开时 b 的析构函数照样被调用
}

static void by_hand(bool fail) {
  char *p = static_cast<char *>(std::malloc(1024));
  ++live_manual;
  p[0] = 'x';
  if (fail) throw std::runtime_error("boom");  // 这条路径上的 free 永远执行不到
  std::free(p);
  --live_manual;
}

// 引用是已有对象的别名，必须初始化、不能改指别处；指针是一个可以为空、可以改指的对象。
__attribute__((noinline)) void inc_ref(int &x) { x += 1; }
__attribute__((noinline)) void inc_ptr(int *x) { *x += 1; }

int main() {
  for (bool fail : { false, true }) {
    try { with_raii(fail); } catch (const std::exception &) { }
    try { by_hand(fail); } catch (const std::exception &) { }
  }
  int v = 10;
  int &r = v;
  int *q = &v;
  inc_ref(r);
  inc_ptr(q);
  r = 100;                                     // 这是给 v 赋值，不是让 r 改指别处
  std::printf("raii live_raii=%d live_manual=%d v=%d sizeof_ptr=%zu\n",
              live_raii, live_manual, v, sizeof q);
  return 0;
}
