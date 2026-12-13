/* 被引用的一侧：scale 乘上一个全局变量，所以它自己也要引用 factor。 */
int factor = 3;

int scale(int x) {
  return x * factor;
}
