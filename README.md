# 3 · 排版样式试排（2026-12-10）

三套书和幻灯片配套的样式，内容都用 3.3.1「存储层次与缓存基础」的前半部分。这里只比较样式；内容还是压缩前的长版本。

每套有两张截图和两个 PDF：
- `X-书.png`：封面、篇章页和正文页；
- `X-PPT.png`：6 张幻灯片；
- `X-书.pdf`、`X-PPT.pdf`：完整的试排文件。

三套样式共用两样东西：
- **图**：存储层次金字塔，用 typst 的 cetz 按文本源画出，书和 PPT 用的是同一张；
- **提示框**：「要点」「前沿」「参见」三种（截图里有前两种）。

| 方案 | 书 | PPT | 风格 |
|---|---|---|---|
| A 橙 | 现成模板 orange-book，仿 LaTeX 的 Legrand Orange Book | touying metropolis 主题，主色调成同一种橙 | 教材感强，篇首页醒目；书的版式比较传统 |
| B 简 | 现成模板 ilm，极简 | touying simple 主题，蓝色 | 最朴素，留白多 |
| C 青 | 自己写的模板，约 60 行 | touying metropolis 主题，主色调成同一种青色 | 书和 PPT 的配色、字体、提示框完全一致，以后想怎么改都行 |

## 截图

### A 橙

书（[PDF](A-书.pdf)）

![A 书](A-书.png)

PPT（[PDF](A-PPT.pdf)）

![A PPT](A-PPT.png)

### B 简

书（[PDF](B-书.pdf)）

![B 书](B-书.png)

PPT（[PDF](B-PPT.pdf)）

![B PPT](B-PPT.png)

### C 青

书（[PDF](C-书.pdf)）

![C 书](C-书.png)

PPT（[PDF](C-PPT.pdf)）

![C PPT](C-PPT.png)

## 技术说明
- 书和 PPT 都改用 typst 排版。PPT 出的是 PDF，不能在 PowerPoint 里编辑。slides.md 的写法不变：pandoc 先把它转成 typst，再交给 touying，`##` 照旧是一张幻灯片。
- 用到的现成组件：touying（幻灯片）、cetz（画图）。另外两个模板 orange-book、ilm 只是试排用的。
- 字体：西文 Fira Sans 和 JetBrains Mono，中文 Noto CJK。CI 里需要下载这几个字体，typst 要升到 0.15。
