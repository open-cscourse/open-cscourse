/* 运行时才决定要装入哪个共享库：可执行文件里没有它的任何痕迹。 */
#include <dlfcn.h>
#include <stdio.h>

int main(int argc, char **argv) {
  void *h = dlopen(argc > 1 ? argv[1] : "./libvec.so", RTLD_NOW);
  if (!h) { fprintf(stderr, "dlopen: %s\n", dlerror()); return 1; }
  int (*f)(int) = (int (*)(int))dlsym(h, "scale");
  if (!f) { fprintf(stderr, "dlsym: %s\n", dlerror()); return 1; }
  printf("scale(14) = %d\n", f(14));
  dlclose(h);
  return 0;
}
