// C++：虚函数是怎样实现的。同样的两个字段，一旦有了虚函数，对象里就多出一个指针，
// 调用点也从直接调用变成间接调用。编译：g++ -std=c++20 -O2 vtab.cpp
#include <cstdio>
#include <cstring>

struct Plain {                                 // 没有虚函数：对象里只有字段
  int w, h;
  int area() const { return w * h; }
};

struct Shape {                                 // 有虚函数：对象里多出一个指向方法表的指针
  int w, h;
  virtual int area() const { return 0; }
  virtual ~Shape() = default;                  // 要经基类指针 delete，析构函数必须是虚的
};

struct Rect : Shape {
  int area() const override { return w * h; }
};

struct Tri : Shape {
  int area() const override { return w * h / 2; }
};

// 编译器不知道 s[i] 到底是哪个类，只能从对象里取出方法表再跳过去。
__attribute__((noinline)) int total_virtual(Shape *const *s, int n) {
  int t = 0;
  for (int i = 0; i < n; i++) t += s[i]->area();
  return t;
}

__attribute__((noinline)) int total_plain(const Plain *s, int n) {
  int t = 0;
  for (int i = 0; i < n; i++) t += s[i].area();
  return t;
}

// 对象开头的那个字被称作虚表指针。同一个类的对象共用一张表，所以这个字相等。
static const void *vptr_of(const void *obj) {
  const void *p;
  std::memcpy(&p, obj, sizeof p);
  return p;
}

int main() {
  Plain p[2] = { { 3, 4 }, { 5, 6 } };
  Rect r1, r2;
  Tri t1;
  r1.w = 3; r1.h = 4;
  r2.w = 5; r2.h = 6;
  t1.w = 3; t1.h = 4;
  Shape *v[3] = { &r1, &r2, &t1 };
  std::printf("vtab sizeof_plain=%zu sizeof_shape=%zu sizeof_rect=%zu delta=%zu\n",
              sizeof(Plain), sizeof(Shape), sizeof(Rect), sizeof(Shape) - sizeof(Plain));
  std::printf("vtab plain=%d virtual=%d same_class=%d diff_class=%d\n",
              total_plain(p, 2), total_virtual(v, 3),
              vptr_of(&r1) == vptr_of(&r2), vptr_of(&r1) == vptr_of(&t1));
  return 0;
}
