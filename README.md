# tablekit

用 MoonBit 写的表格工具库：CSV / TSV / Markdown 表格 / JSON 四种格式互转，
加上清洗、去重、转置、排序、筛选和列统计。
A small MoonBit library for converting, cleaning, sorting and
summarising CSV / TSV / Markdown / JSON tables, with zero dependencies.

**在线版**：https://lsh343999-arch.github.io/tablekit/web/ —— 浏览器
playground（逻辑为本库编译成的 JavaScript，见下方“浏览器在线版”），
粘贴表格即可互转、清洗、排序、统计。（仓库开启 GitHub Pages 后生效。）

日常处理表格时最常见的麻烦不是大数分析，而是格式对不上：Excel 里复制出来
是 TSV，写报告要 Markdown 表格，给程序喂数据要 JSON，导出的 CSV 还带着
BOM、空行和重复行。tablekit 把这些做成一组可测试的纯函数，表格就是
`Array[Array[String]]`（第一行通常是表头），不依赖任何第三方包，
native / JS / Wasm 后端都能跑。

## 功能

| 函数 | 作用 |
| --- | --- |
| `parse_csv` / `parse_tsv` / `parse_delimited(content, delimiter)` | 解析分隔文本，RFC 4180 引号规则（引号内可含分隔符、换行、`""` 转义），自动去 BOM、兼容 CRLF、跳过空行 |
| `to_csv` / `to_tsv` / `to_delimited(rows, delimiter)` | 渲染回分隔文本，只给需要的字段加引号；TSV 单元格内的制表符/换行替换为空格 |
| `detect_delimiter(content)` | 从首行猜分隔符（制表符/逗号/分号/竖线），欧洲 Excel 的分号 CSV 也认 |
| `sniff_format(content)` / `parse_any(content)` | 自动识别 CSV / TSV / Markdown / JSON 并解析 |
| `parse_markdown_table` / `to_markdown_table(rows, align_numeric~)` | Markdown 表格解析/渲染：`\|` 转义、`<br>` 换行、数字列可右对齐（`---:`） |
| `to_json(rows, header~, infer~)` | 转 JSON 对象数组：空单元格→`null`、数字/布尔自动推断、重名表头加 `_2` 后缀 |
| `parse_json_table(content)` | JSON 对象数组/数组的数组转回表格：键取并集、缺失填空、嵌套值保留为紧凑 JSON |
| `clean_table(rows)` | 一键清洗：去空格、删空行、删空列、补齐参差行 |
| `dedupe_rows` / `transpose` | 去重（保留首次出现）/ 转置 |
| `select_columns` / `drop_columns` / `column_index` | 按列号选列/删列、按表头名找列 |
| `sort_by_column(rows, col, numeric~, descending~)` | 按列稳定排序：数值排序 9 在 10 前，空单元格永远沉底 |
| `filter_contains` / `head_rows` / `tail_rows` / `add_row_numbers` | 关键词筛选、取头尾 N 行、加行号列 |
| `parse_number(text)` / `infer_cell_type(text)` | 解析人写的数字（千分位、`12.5%`、`¥99.9`、会计括号负数）/ 判断单元格类型（整数/数字/布尔/日期/文本） |
| `column_stats` / `all_column_stats` / `stats_report` | 每列统计：计数、空值、去重数、数值列的 min/max/平均/总和 |
| `validate_table(rows)` | 体检：参差行、空表头、重名表头，返回问题清单 |
| `format_number(value)` | 确定性数字格式化（`0.1 + 0.2` 显示为 `0.3`，不带浮点尾巴） |

## 安装

在已有 MoonBit 模块中添加依赖（包发布在
[mooncakes.io](https://mooncakes.io)）：

```bash
moon add lsh343999-arch/tablekit
```

然后在 `moon.pkg` 的 `import` 中加入 `"lsh343999-arch/tablekit"`，
代码里以 `@tablekit` 引用（见下方示例）。

也可以从源码构建：

```bash
git clone https://github.com/lsh343999-arch/tablekit.git
cd tablekit
moon build
moon test
moon run cmd/main
```

需要 MoonBit 工具链（https://www.moonbitlang.com/download），
本项目在 moonc v1.0.0-rc3 上开发与测试。

## 快速开始

```moonbit
// 从 Excel 复制出来的 TSV，自动识别
let rows = @tablekit.parse_any("姓名\t分数\n小明\t90\n小红\t100\n")
// 按分数从高到低排，再渲染成报告里用的 Markdown 表格
let sorted = @tablekit.sort_by_column(rows, 1, numeric=true, descending=true)
println(@tablekit.to_markdown_table(sorted, align_numeric=true))
// | 姓名 | 分数 |
// | --- | ---: |
// | 小红 | 100 |
// | 小明 | 90 |
```

## 命令行工具

`cmd/tablekit` 是一个可直接用的 CLI（native 后端）：从文件或 stdin
读 CSV / TSV / Markdown / JSON（自动识别，`--from` 可指定），输出到
stdout 或 `-o` 指定的文件。退出码：0 正常、1 `check` 发现问题、
2 用法或输入错误。

```bash
moon run --target native cmd/tablekit -- --help
# 或先构建再直接运行：
moon build --target native --release cmd/tablekit
```

CSV 转 Markdown 表格（数字列自动右对齐）：

```bash
$ tablekit convert --to md examples/scores.csv
| 姓名 | 分数 | 备注 |
| --- | ---: | --- |
| 小明 | 90 | 稳定发挥 |
| 小红 | 100 | 满分 |
| 阿强 | 85 | 继续努力 |
| 小明 | 90 | 稳定发挥 |
```

去重后按分数降序（管道串联，格式自动识别）：

```bash
$ tablekit dedupe examples/scores.csv | tablekit sort --col 分数 --numeric --desc --to md
| 姓名 | 分数 | 备注 |
| --- | ---: | --- |
| 小红 | 100 | 满分 |
| 小明 | 90 | 稳定发挥 |
| 阿强 | 85 | 继续努力 |
```

转 JSON（数字自动推断，中文不转义）：

```bash
$ tablekit convert --to json examples/scores.tsv
[
  {"姓名": "小明", "分数": 90, "备注": "稳定发挥"},
  {"姓名": "小红", "分数": 100, "备注": "满分"},
  {"姓名": "阿强", "分数": 85, "备注": "继续努力"}
]
```

列统计与体检：

```bash
$ tablekit stats examples/scores.csv
rows: 4 (plus header)
columns: 3
姓名: count=4 empty=0 distinct=3
分数: count=4 empty=0 distinct=3 numeric=4 min=85 max=100 avg=91.25 sum=365
备注: count=4 empty=0 distinct=3

$ tablekit check examples/scores.csv
...
check: ok, no problems found
```

另外还有 `clean`（清洗）、`transpose`（转置）、`filter <关键词>`（筛选）、
`select --cols 姓名,分数`（选列）、`head`/`tail --n` 子命令，
`tablekit --help` 有完整说明。

## 运行演示与测试

需要先安装 MoonBit 工具链（https://www.moonbitlang.com/download）。

```bash
moon test              # 64 个黑盒测试（含边界与往返测试）
moon test --target all # native / JS / Wasm / Wasm-GC 全后端
moon run cmd/main      # 可运行演示：TSV 粘贴 → 清洗去重 → 排序 → Markdown/JSON/统计
```

演示的实际输出见 `examples/demo-output.txt`，示例数据见
`examples/scores.csv` 与 `examples/scores.tsv`。

## 浏览器在线版

`web/index.html` + `web/tablekit.js` 是一个零依赖的单页 playground：
粘贴 CSV / TSV / Markdown / JSON，选择互转、清洗、去重、转置、
排序、统计、校验，右侧实时出结果并可一键复制。全部逻辑在浏览器
本地运行，不上传内容。

`tablekit.js` 不是手写的 JS 复刻，而是 `cmd/web`（调用本库的
`process` 函数）经 `moon build --target js --release` 编译的产物，
由 `scripts/build-web.sh` 生成并导出为 `globalThis.tablekitProcess`。
重新生成：

```bash
bash scripts/build-web.sh
```

在线使用：https://lsh343999-arch.github.io/tablekit/web/
（GitHub Pages 托管，无需安装；仓库开启 Pages 后生效）。

本地打开（备选）：直接用浏览器打开 `web/index.html`，或在仓库根目录
`python3 -m http.server 8000` 后访问 `http://localhost:8000/web/`。

## 设计取舍

- **表格就是字符串矩阵**：不引入类型系统，数字只在排序/统计/JSON
  推断时按需解析，粘贴什么样就保留什么样，不丢前导零（`007` 不会变 7）。
- **解析容错、校验显式**：坏输入返回空表而不是抛错，问题清单交给
  `validate_table` 明确报告，不静默吞掉。
- **数字解析手写**：接受的语法写死在代码里（千分位、百分比、货币符号、
  会计括号），各后端行为一致；显示用 `format_number` 避免浮点尾巴。
- **零依赖**：只用 MoonBit 标准库，方便在 Wasm / JS / Native 各后端复用。

## 已知限制

- 只处理“小表”：整表读入内存，没有流式解析；超大 CSV 请用专门的流式库。
- JSON 只转一层：对象数组/数组的数组，嵌套值保留为紧凑 JSON 文本，
  不展开成列。
- TSV 没有引号标准，渲染时单元格内的制表符/换行会被替换为空格（有损）。
- 日期只识别 `YYYY-MM-DD` / `YYYY/MM/DD` 两种写法，不做日期运算。

## 许可证

MIT，见 `LICENSE`。本项目为原创实现，未移植或复制其他表格库代码；
开发过程中使用了 AI 编程工具辅助，代码与测试均经工具链实际运行验证。
