/* 这里把 a 声明成 double，而定义它的文件写的是 int。链接器不比较类型，
   所以这条写入会按 8 个字节落下去，压掉紧邻的那个变量。 */
extern double a;

void bump(void) {
  a = 1.0;
}
