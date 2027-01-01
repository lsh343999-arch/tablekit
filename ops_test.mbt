///|
test "trim_cells and drop_empty_rows clean pasted data" {
  assert_eq(@tablekit.trim_cells([[" a ", " b"]]), [["a", "b"]])
  assert_eq(@tablekit.drop_empty_rows([["a"], [""], ["  "], ["b"]]), [
    ["a"],
    ["b"],
  ])
}

///|
test "drop_empty_columns removes blank spacer columns" {
  assert_eq(
    @tablekit.drop_empty_columns([
      ["姓名", "", "分数"],
      ["小明", "", "90"],
    ]),
    [["姓名", "分数"], ["小明", "90"]],
  )
}

///|
test "clean_table trims drops empties and pads" {
  assert_eq(
    @tablekit.clean_table([[" 姓名 ", ""], ["小明", ""], ["", ""]]),
    [["姓名"], ["小明"]],
  )
}

///|
test "dedupe_rows keeps first occurrence and header" {
  let rows = @tablekit.dedupe_rows([
    ["姓名", "分数"],
    ["小明", "90"],
    ["小红", "85"],
    ["小明", "90"],
  ])
  assert_eq(rows.length(), 3)
  assert_eq(rows[2], ["小红", "85"])
}

///|
test "dedupe_rows without header dedupes everything" {
  assert_eq(
    @tablekit.dedupe_rows([["1"], ["1"], ["2"]], header=false).length(),
    2,
  )
}

///|
test "transpose swaps rows and columns" {
  assert_eq(@tablekit.transpose([["a", "b"], ["1", "2"]]), [
    ["a", "1"],
    ["b", "2"],
  ])
  assert_eq(@tablekit.transpose([["a"], ["1", "2"]]), [["a", "1"], ["", "2"]])
}

///|
test "select_columns reorders and ignores bad indices" {
  assert_eq(@tablekit.select_columns([["a", "b", "c"]], [2, 0, 9]), [["c", "a"]])
}

///|
test "drop_columns removes named positions" {
  assert_eq(@tablekit.drop_columns([["a", "b", "c"], ["1", "2", "3"]], [1]), [
    ["a", "c"],
    ["1", "3"],
  ])
}

///|
test "column_index finds header case-insensitively" {
  assert_eq(@tablekit.column_index([["Name", "分数"]], "分数"), Some(1))
  assert_eq(@tablekit.column_index([["Name", "分数"]], "name"), Some(0))
  assert_eq(@tablekit.column_index([["Name"]], "missing"), None)
}

///|
test "sort_by_column numeric puts 9 before 10" {
  let rows = @tablekit.sort_by_column(
    [["姓名", "分数"], ["小明", "10"], ["小红", "9"], ["阿强", "100"]],
    1,
    numeric=true,
  )
  assert_eq(rows[1][0], "小红")
  assert_eq(rows[2][0], "小明")
  assert_eq(rows[3][0], "阿强")
}

///|
test "sort_by_column descending keeps header and sinks empties" {
  let rows = @tablekit.sort_by_column(
    [["姓名", "分数"], ["小明", "90"], ["小红", ""], ["阿强", "85"]],
    1,
    numeric=true,
    descending=true,
  )
  assert_eq(rows[0], ["姓名", "分数"])
  assert_eq(rows[1][0], "小明")
  assert_eq(rows[2][0], "阿强")
  assert_eq(rows[3][0], "小红")
}

///|
test "sort_by_column text is stable for equal keys" {
  let rows = @tablekit.sort_by_column(
    [["组", "姓名"], ["B", "甲"], ["A", "乙"], ["B", "丙"]],
    0,
  )
  assert_eq(rows[1][1], "乙")
  assert_eq(rows[2][1], "甲")
  assert_eq(rows[3][1], "丙")
}

///|
test "filter_contains matches any cell case-insensitively" {
  let rows = @tablekit.filter_contains(
    [
      ["姓名", "备注"],
      ["小明", "Good"],
      ["小红", "ok"],
      ["阿强", "good job"],
    ],
    "GOOD",
  )
  assert_eq(rows.length(), 3)
  assert_eq(
    @tablekit.filter_contains([["姓名"], ["小明"], ["小红"]], "小明").length(),
    2,
  )
}

///|
test "head_rows and tail_rows slice data keeping header" {
  let rows = [["n"], ["1"], ["2"], ["3"]]
  assert_eq(@tablekit.head_rows(rows, 2), [["n"], ["1"], ["2"]])
  assert_eq(@tablekit.tail_rows(rows, 2), [["n"], ["2"], ["3"]])
  assert_eq(@tablekit.head_rows(rows, 0).length(), 1)
}

///|
test "add_row_numbers prepends a numbering column" {
  assert_eq(@tablekit.add_row_numbers([["姓名"], ["小明"], ["小红"]]), [
    ["#", "姓名"],
    ["1", "小明"],
    ["2", "小红"],
  ])
}
