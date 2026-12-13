/* 从运行中的进程里看装载的结果：辅助向量里记着程序头表、入口和解释器的装入基址，
   /proc/self/maps 则列出每一段的地址与权限。 */
#include <stdio.h>
#include <sys/auxv.h>

int main(void) {
  printf("AT_PHDR=%#lx AT_PHNUM=%lu AT_ENTRY=%#lx AT_BASE=%#lx\n",
         getauxval(AT_PHDR), getauxval(AT_PHNUM), getauxval(AT_ENTRY), getauxval(AT_BASE));
  char line[512];
  FILE *f = fopen("/proc/self/maps", "r");
  while (fgets(line, sizeof line, f)) fputs(line, stdout);
  fclose(f);
  return 0;
}
