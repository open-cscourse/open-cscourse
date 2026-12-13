/* 引用的一侧：调用另一个文件里的函数，并在数据里存一个指向另一个文件里变量的指针。 */
extern int scale(int x);
extern int factor;

int *pfactor = &factor;          /* .data 里的一个指针，要填入 factor 的绝对地址 */
int result;                      /* .bss 里的一个全局变量，文件里不占空间 */

void run(void) {
  result = scale(14);
}
