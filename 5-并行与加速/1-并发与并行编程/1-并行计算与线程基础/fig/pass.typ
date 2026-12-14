// 第 5 步：怎样把“你是第几条”告诉一条新线程。
// 左边是会错的做法，四条线程拿到的是同一个格子的地址，而那个格子还在被循环改写；
// 右边三种做法让每条线程要么拿到值本身，要么拿到一块只属于它的内存。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：错误做法
  content((2.0, 3.95), anchor: "south", small[把循环变量的地址交出去])
  unit(draw, (1.45, 3.1), (2.55, 3.65), small[`i`：4], bg: warn.lighten(85%), w: 1pt)
  content((2.65, 3.375), anchor: "west", tiny[main 的栈上只有这一个格子])
  for (k, x) in ((0, 0.1), (1, 1.4), (2, 2.7), (3, 4.0)) {
    unit(draw, (x, 1.3), (x + 1.0, 1.85), tiny[线程 #k])
    line((x + 0.5, 1.85), (2.0, 3.08), stroke: 0.7pt + warn, mark: arrow(warn))
    content((x + 0.5, 1.2), anchor: "north", tiny(text(fill: warn)[读到 4]))
  }
  content((2.5, 0.72), anchor: "north", box(width: 6.2cm, small[
    创建循环跑完之后那个格子里是 4，四条线程读到的都是 4，一条也没拿到自己的编号。]))
  // 右：三种正确做法
  let bx = 6.6
  content((bx + 2.4, 3.95), anchor: "south", small[三种正确做法])
  let row(y, title, body) = {
    unit(draw, (bx, y), (bx + 1.85, y + 0.62), small(title), new: true)
    content((bx + 2.0, y + 0.31), anchor: "west", box(width: 4.9cm, tiny(body)))
  }
  row(3.15, [传值], [把整数本身装进那个 `void *`，线程不必解引用任何东西])
  row(2.3, [一线程一块], [`malloc` 一块只给这条线程用的内存，由它自己释放])
  row(1.45, [调用者的数组], [每条线程拿数组里自己那一个元素的地址，数组在汇合之前不会消失])
  content((bx, 1.2), anchor: "north-west", box(width: 6.8cm, small[
    三者的共同点是每条线程拿到的东西在它读取的那一刻仍然有效，而且不与别人共用。
    第三种是本小节各步一直在用的写法。]))
})
