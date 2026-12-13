// 沙箱的根据：不信任的代码算出来的每一个地址都要先过一道检查。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.42
  let w = 2.7
  let steps = (
    ([字节码给出\ #mono("段 + 下标")], false),
    ([算出\ #mono("ecx = 基址 + i")], false),
    ([#mono("and ecx, 0xffff")\ 折回内存之内], true),
    ([#mono("mov eax,[rdi+rcx*4]")\ 只能落在这块内存里], false),
  )
  for (k, s) in steps.enumerate() {
    let x = k * (w + 0.5)
    unit(draw, (x, 0), (x + w, h + 0.3), small(align(center, s.at(0))), new: s.at(1))
    if k + 1 < steps.len() {
      line((x + w, (h + 0.3) / 2), (x + w + 0.45, (h + 0.3) / 2),
        stroke: 0.8pt + ink, mark: arrow(ink))
    }
  }
  content((0, h + 0.45), anchor: "west",
    small[不信任的代码算出来的地址一律先过这一步])
})
