// x86 的打包 SIMD 每加宽一次，就多一组新的寄存器名字和一整套新的指令。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let s = 9.2 / 512.0                  // 每一位画多宽
  let bar(y, bits, regs, year, ext, insn, new: false) = {
    let w = bits * s
    rect((0, y), (w, y + 0.56), radius: 0.06,
      stroke: 0.9pt + if new { accent } else { ink },
      fill: if new { accent.lighten(88%) } else { grey })
    content((w / 2, y + 0.28), mono(regs))
    content((w + 0.2, y + 0.28), anchor: "west",
      text(size: 6.5pt, fill: if new { accent } else { ink })[#bits 位])
    content((-0.25, y + 0.28), anchor: "east", small[#year 年　#ext])
    content((0.05, y - 0.08), anchor: "north-west", mono(insn))
  }
  bar(0.0, 64, "MM0-MM7", [1997], [MMX], "paddd mm0, mm1")
  bar(1.1, 128, "XMM0-XMM15", [1999], [SSE], "addps xmm0, xmm1")
  bar(2.2, 256, "YMM0-YMM15", [2011], [AVX], "vaddps ymm0, ymm1, ymm2")
  bar(3.3, 512, "ZMM0-ZMM31", [2016], [AVX-512], "vaddps zmm0, zmm1, zmm2", new: true)
  line((-0.02, -0.2), (-0.02, 4.1), stroke: (paint: ink, thickness: 0.5pt, dash: "dotted"))
  content((-2.6, 4.35), anchor: "west",
    small[每加宽一倍，加、乘、比较、置换、归约都要重新定义一整套])
})
