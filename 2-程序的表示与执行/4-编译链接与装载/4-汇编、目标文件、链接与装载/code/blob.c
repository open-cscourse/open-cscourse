/* 一个 8 MiB 的只读大数组，编成共享库用来观察多个进程之间的共享。
   touch 把每一页都读一遍，逼内核把整个库的页面都真正调进物理内存。 */
const char blob[8 * 1024 * 1024] = { 1 };

int touch(void) {
  int s = 0;
  for (long i = 0; i < (long)sizeof blob; i += 4096) s += blob[i];
  return s;
}
