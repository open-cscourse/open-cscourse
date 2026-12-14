// 同一次访问在两种模型下的判定路径。右边那条混淆代理的例子说明问题出在哪里。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：访问控制列表
  content((0, 4.1), anchor: "west", small(strong[访问控制列表：权限挂在对象上，身份随进程走]))
  unit(draw, (0, 2.9), (2.2, 3.6), small[进程\ #tiny[带着一个身份]])
  unit(draw, (3.0, 2.9), (5.2, 3.6), small[对象\ #tiny[一张“谁能做什么”的表]])
  line((2.2, 3.25), (3.0, 3.25), stroke: 0.9pt + ink, mark: arrow(ink))
  content((2.6, 3.72), anchor: "south", tiny[按名字请求])
  content((0, 2.55), anchor: "north-west", box(width: 5.6cm, tiny[
    判定要回答“这个身份在这张表里有没有这一项”。身份是环境给的，
    进程自己做的每一次访问都用同一个身份，包括它替别人做的那些。]))
  // 右：能力
  content((7.2, 4.1), anchor: "west", small(strong[能力：权限本身就是不可伪造的凭据]))
  unit(draw, (7.2, 2.9), (9.4, 3.6), small[进程\ #tiny[手里有若干张凭据]], new: true)
  unit(draw, (10.2, 2.9), (12.4, 3.6), small[对象\ #tiny[不认识任何身份]], new: true)
  line((9.4, 3.25), (10.2, 3.25), stroke: 0.9pt + accent, mark: arrow(accent))
  content((9.8, 3.72), anchor: "south", tiny(text(fill: accent)[出示凭据]))
  content((7.2, 2.55), anchor: "north-west", box(width: 5.6cm, tiny[
    判定只是“这张凭据是不是真的、许不许这个操作”。凭据可以复制、可以降权传给别人，
    于是“用谁的权限做这件事”在每一次操作上分别说清，而不是跟着进程。]))
  // 混淆代理
  unit(draw, (0, 0.0), (12.4, 1.7), align(left, box(width: 11.9cm, small[
    *混淆代理（confused deputy）*：一个编译器被授予写某个系统目录的权限，用来记统计数据。
    用户让它把输出文件写到那个目录里的另一个名字上，它照做了，把账单文件覆盖掉。
    每个部件单独看都没做错，错在那份额外的权限一旦给了进程，就对它此后的每一次访问都生效。
    #tiny[能力模型下，写统计文件用的是那张凭据，写输出文件用的是用户自己交来的凭据，两者分得开。]
  ])), col: warn, bg: warn.lighten(94%))
})
