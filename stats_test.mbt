///|
test "parse_number reads plain decimals and exponents" {
  assert_eq(@tablekit.parse_number("90"), Some(90.0))
  assert_eq(@tablekit.parse_number("-3.5"), Some(-3.5))
  assert_eq(@tablekit.parse_number(".5"), Some(0.5))
  assert_eq(@tablekit.parse_number("1e3"), Some(1000.0))
  assert_eq(@tablekit.parse_number(" 42 "), Some(42.0))
}

///|
test "parse_number reads thousands percent currency accounting" {
  assert_eq(@tablekit.parse_number("1,234.5"), Some(1234.5))
  assert_eq(@tablekit.parse_number("12.5%"), Some(0.125))
  assert_eq(@tablekit.parse_number("¥99.9"), Some(99.9))
  assert_eq(@tablekit.parse_number("(1,200)"), Some(-1200.0))
}

///|
test "parse_number rejects non-numbers" {
  assert_eq(@tablekit.parse_number(""), None)
  assert_eq(@tablekit.parse_number("abc"), None)
  assert_eq(@tablekit.parse_number("12a"), None)
  assert_eq(@tablekit.parse_number("1.2.3"), None)
  assert_eq(@tablekit.parse_number("-"), None)
}

///|
test "infer_cell_type classifies cells" {
  assert_eq(@tablekit.infer_cell_type(""), "empty")
  assert_eq(@tablekit.infer_cell_type("90"), "integer")
  assert_eq(@tablekit.infer_cell_type("85.5"), "number")
  assert_eq(@tablekit.infer_cell_type("true"), "boolean")
  assert_eq(@tablekit.infer_cell_type("Yes"), "boolean")
  assert_eq(@tablekit.infer_cell_type("2026-12-31"), "date")
  assert_eq(@tablekit.infer_cell_type("2026/12/31"), "date")
  assert_eq(@tablekit.infer_cell_type("2026-13-01"), "text")
  assert_eq(@tablekit.infer_cell_type("小明"), "text")
}

///|
test "format_number is deterministic and trims zeros" {
  assert_eq(@tablekit.format_number(90.0), "90")
  assert_eq(@tablekit.format_number(0.1 + 0.2), "0.3")
  assert_eq(@tablekit.format_number(85.50), "85.5")
  assert_eq(@tablekit.format_number(-3.25), "-3.25")
  assert_eq(@tablekit.format_number(1.0 / 3.0), "0.3333")
}

///|
test "column_stats summarises numeric column with empties" {
  let stats = @tablekit.column_stats(
    [["分数"], ["80"], ["90"], [""], ["90"]],
    0,
  )
  assert_eq(stats.name, "分数")
  assert_eq(stats.count, 4)
  assert_eq(stats.empty_count, 1)
  assert_eq(stats.numeric_count, 3)
  assert_eq(stats.distinct_count, 2)
  assert_eq(stats.min_value, 80.0)
  assert_eq(stats.max_value, 90.0)
  assert_eq(stats.sum, 260.0)
  assert_eq(@tablekit.format_number(stats.average), "86.6667")
}

///|
test "column_stats on text column has no numeric summary" {
  let stats = @tablekit.column_stats([["姓名"], ["小明"], ["小红"]], 0)
  assert_eq(stats.has_numeric, false)
  assert_eq(stats.distinct_count, 2)
  assert_eq(stats.average, 0.0)
}

///|
test "all_column_stats covers every column" {
  let all = @tablekit.all_column_stats([
    ["姓名", "分数"],
    ["小明", "90"],
    ["小红", "85"],
  ])
  assert_eq(all.length(), 2)
  assert_eq(all[1].average, 87.5)
}

///|
test "stats_report mentions size and per-column lines" {
  let report = @tablekit.stats_report([
    ["姓名", "分数"],
    ["小明", "90"],
    ["小红", "85"],
  ])
  assert_eq(report.contains("rows: 2"), true)
  assert_eq(report.contains("columns: 2"), true)
  assert_eq(report.contains("分数:"), true)
  assert_eq(report.contains("avg=87.5"), true)
}

///|
test "validate_table accepts a clean table" {
  assert_eq(
    @tablekit.validate_table([["姓名", "分数"], ["小明", "90"]]).length(),
    0,
  )
}

///|
test "validate_table reports duplicate empty and ragged" {
  let issues = @tablekit.validate_table([["a", "a", ""], ["1", "2"]])
  assert_eq(issues.length(), 3)
  assert_eq(@tablekit.validate_table([]).length(), 1)
}

///|
test "end to end spreadsheet paste to markdown sorted" {
  let pasted = "姓名\t分数\t备注\n小明\t90\t好\n小红\t100\t\n阿强\t85\t继续努力\n"
  let rows = @tablekit.sort_by_column(
    @tablekit.clean_table(@tablekit.parse_any(pasted)),
    1,
    numeric=true,
    descending=true,
  )
  let md = @tablekit.to_markdown_table(rows, align_numeric=true)
  assert_eq(md.contains("| 小红 | 100 |  |"), true)
  assert_eq(@tablekit.validate_table(rows).length(), 0)
}
