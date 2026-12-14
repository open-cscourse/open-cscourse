/* 第 5 步：线程看得见什么。share 模式逐项测哪些对象整个进程一份、哪些每线程一份；
   arg 模式对照一种会错的传参做法和三种正确做法；escape 模式演示把一个栈上变量的地址
   交给别的线程、而那个栈帧随后被盖掉会怎样。
   用法：./p5 share|arg|escape  */
#include "par.h"
#include <unistd.h>

#define NT 4

static long gvar = 100;                        /* 全局变量：整个进程一份 */
static long *heap;                             /* 堆上的对象：整个进程一份 */
static _Thread_local long tvar = 7;            /* 线程存储期：每线程一份 */

typedef struct {
  int id;
  long local_addr, gvar_addr, heap_addr, tvar_addr, tp, seen;
} Rec;

static Rec rec[NT];

static void *probe(void *a) {
  int id = (int)(long)a;
  long local = id;                             /* 栈上的局部变量，每线程一份 */
  tvar += id;                                  /* 改的是自己那一份 */
  gvar += id;                                  /* 四条线程改的是同一个 gvar */
  rec[id] = (Rec){ id, (long)&local, (long)&gvar, (long)heap, (long)&tvar,
                   (long)__builtin_thread_pointer(), tvar };
  return NULL;
}

/* 会错的传参：四条线程拿到的是同一个循环变量的地址，而循环还在往前走 */
static void *show(void *a) {
  usleep(20000);
  return (void *)(long)*(int *)a;
}

static void *by_value(void *a) { return a; }   /* 做法一：把值本身装进那个 void * */

static void *by_malloc(void *a) {              /* 做法二：每条线程一块自己的内存，由它自己释放 */
  long v = *(long *)a;
  free(a);
  return (void *)v;
}

/* 做法三：调用者栈上的一个数组，每条线程拿自己那一个元素的地址 */
static void *by_slot(void *a) { return (void *)(long)((Rec *)a)->id; }

static long escaped;
static volatile int go;
static volatile long sink;

static void *reader(void *a) {
  while (!go) sched_yield();                   /* 等 leak 的栈帧被别人盖掉 */
  escaped = *(long *)a;
  return NULL;
}

static pthread_t leak(int v) {
  pthread_t t;
  long local = v;                              /* 这个变量随 leak 返回就不复存在 */
  pthread_create(&t, NULL, reader, &local);
  return t;
}

static void clobber(void) {                    /* 另一次调用占用同一片栈，把旧内容盖掉 */
  volatile long junk[32];                      /* volatile 才能挡住编译器把这几行优化掉 */
  for (int i = 0; i < 32; i++) junk[i] = -1;
  sink = junk[0];
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "share";
  pthread_t th[NT];
  void *got[NT];
  heap = malloc(sizeof *heap);
  *heap = 1;
  if (!strcmp(mode, "share")) {
    for (long i = 0; i < NT; i++) pthread_create(&th[i], NULL, probe, (void *)i);
    for (int i = 0; i < NT; i++) pthread_join(th[i], NULL);
    printf("gvar=%ld tvar_main=%ld\n", gvar, tvar);
    for (int i = 0; i < NT; i++)
      printf("id=%d gvar_same=%d heap_same=%d local_off=%ld tvar_off=%ld tvar=%ld\n", i,
             rec[i].gvar_addr == rec[0].gvar_addr, rec[i].heap_addr == rec[0].heap_addr,
             rec[i].local_addr - rec[0].local_addr, rec[i].tvar_addr - rec[i].tp, rec[i].seen);
  } else if (!strcmp(mode, "arg")) {
    int same = 1, correct = 0;
    for (int i = 0; i < NT; i++) pthread_create(&th[i], NULL, show, &i);
    for (int i = 0; i < NT; i++) pthread_join(th[i], &got[i]);
    printf("wrong:");
    for (int i = 0; i < NT; i++) {
      printf(" %ld", (long)got[i]);
      correct += (long)got[i] == i;
      same &= got[i] == got[0];
    }
    printf(" correct=%d same=%d\n", correct, same);
    for (long i = 0; i < NT; i++) pthread_create(&th[i], NULL, by_value, (void *)i);
    printf("by_value:");
    for (int i = 0; i < NT; i++) pthread_join(th[i], &got[i]), printf(" %ld", (long)got[i]);
    printf("\n");
    for (long i = 0; i < NT; i++) {
      long *p = malloc(sizeof *p);
      *p = i;
      pthread_create(&th[i], NULL, by_malloc, p);
    }
    printf("by_malloc:");
    for (int i = 0; i < NT; i++) pthread_join(th[i], &got[i]), printf(" %ld", (long)got[i]);
    printf("\n");
    Rec slot[NT];                              /* 数组在 main 的栈上，汇合完之前它不会消失 */
    for (int i = 0; i < NT; i++) {
      slot[i].id = i;
      pthread_create(&th[i], NULL, by_slot, &slot[i]);
    }
    printf("by_slot:");
    for (int i = 0; i < NT; i++) pthread_join(th[i], &got[i]), printf(" %ld", (long)got[i]);
    printf("\n");
  } else {
    pthread_t t = leak(42);
    clobber();
    go = 1;
    pthread_join(t, NULL);
    printf("escape want=42 got=%ld\n", escaped);
  }
  return 0;
}
