///|
test "parse_markdown_table drops separator and trims cells" {
  let rows = @tablekit.parse_markdown_table(
    "| 姓名 | 分数 |\n| --- | ---: |\n| 小明 | 90 |\n| 小红 | 85 |\n",
  )
  assert_eq(rows, [["姓名", "分数"], ["小明", "90"], ["小红", "85"]])
}

///|
test "parse_markdown_table unescapes pipes and br" {
  let rows = @tablekit.parse_markdown_table(
    "| a | b |\n| :--- | ---: |\n| x\\|y | 第一行<br>第二行 |\n",
  )
  assert_eq(rows[1], ["x|y", "第一行\n第二行"])
}

///|
test "parse_markdown_table ignores prose around the table" {
  let rows = @tablekit.parse_markdown_table(
    "成绩如下：\n\n| 姓名 |\n| --- |\n| 小明 |\n\n以上。\n",
  )
  assert_eq(rows, [["姓名"], ["小明"]])
}

///|
test "to_markdown_table renders header separator and rows" {
  assert_eq(
    @tablekit.to_markdown_table([["姓名", "分数"], ["小明", "90"]]),
    "| 姓名 | 分数 |\n| --- | --- |\n| 小明 | 90 |\n",
  )
  assert_eq(@tablekit.to_markdown_table([]), "")
}

///|
test "to_markdown_table escapes pipes and newlines" {
  let text = @tablekit.to_markdown_table([["a"], ["x|y\nz"]])
  assert_eq(text, "| a |\n| --- |\n| x\\|y<br>z |\n")
}

///|
test "to_markdown_table can right-align numeric columns" {
  let text = @tablekit.to_markdown_table(
    [["姓名", "分数"], ["小明", "90"], ["小红", "85"]],
    align_numeric=true,
  )
  assert_eq(text.contains("| --- | ---: |"), true)
}

///|
test "markdown round-trips through render and parse" {
  let rows = [
    ["姓名", "备注"],
    ["小明", "a|b"],
    ["小红", "第一行\n第二行"],
  ]
  assert_eq(
    @tablekit.parse_markdown_table(@tablekit.to_markdown_table(rows)),
    rows,
  )
}

///|
test "to_json makes objects and infers number bool null" {
  let text = @tablekit.to_json([
    ["name", "score", "passed", "note"],
    ["小明", "90", "true", ""],
    ["小红", "85.5", "false", "好"],
  ])
  assert_eq(text.contains("\"name\": \"小明\""), true)
  assert_eq(text.contains("\"score\": 90"), true)
  assert_eq(text.contains("\"score\": 85.5"), true)
  assert_eq(text.contains("\"passed\": true"), true)
  assert_eq(text.contains("\"note\": null"), true)
}

///|
test "to_json with infer off keeps every cell a string" {
  let text = @tablekit.to_json([["score"], ["90"]], infer=false)
  assert_eq(text.contains("\"score\": \"90\""), true)
}

///|
test "to_json renames duplicate and empty headers" {
  let text = @tablekit.to_json([["a", "a", ""], ["1", "2", "3"]])
  assert_eq(text.contains("\"a\": 1"), true)
  assert_eq(text.contains("\"a_2\": 2"), true)
  assert_eq(text.contains("\"col3\": 3"), true)
}

///|
test "to_json without header makes array of arrays" {
  let text = @tablekit.to_json([["a", "1"], ["b", "2"]], header=false)
  assert_eq(text.contains("[\"a\", 1]"), true)
  assert_eq(@tablekit.to_json([]), "[]\n")
}

///|
test "to_json keeps leading-zero codes as strings" {
  let text = @tablekit.to_json([["code"], ["007"]])
  assert_eq(text.contains("\"code\": \"007\""), true)
}

///|
test "escape_json escapes quotes backslash and controls" {
  assert_eq(@tablekit.escape_json("a\"b\\c\nd"), "a\\\"b\\\\c\\nd")
  assert_eq(@tablekit.escape_json("中文"), "中文")
}

///|
test "parse_json_table reads array of objects" {
  let rows = @tablekit.parse_json_table(
    "[{\"name\": \"小明\", \"score\": 90}, {\"name\": \"小红\", \"score\": 85}]",
  )
  assert_eq(rows, [["name", "score"], ["小明", "90"], ["小红", "85"]])
}

///|
test "parse_json_table unions keys and fills missing with empty" {
  let rows = @tablekit.parse_json_table(
    "[{\"a\": 1}, {\"b\": true, \"a\": null}]",
  )
  assert_eq(rows, [["a", "b"], ["1", ""], ["", "true"]])
}

///|
test "parse_json_table reads array of arrays" {
  let rows = @tablekit.parse_json_table("[[\"a\", 1], [\"b\", 2]]")
  assert_eq(rows, [["a", "1"], ["b", "2"]])
}

///|
test "parse_json_table decodes unicode escapes and surrogates" {
  let rows = @tablekit.parse_json_table(
    "[{\"a\": \"\\u5c0f\\u660e\\ud83d\\ude00\"}]",
  )
  assert_eq(rows[1][0], "小明😀")
}

///|
test "parse_json_table keeps nested values as compact json" {
  let rows = @tablekit.parse_json_table("[{\"a\": [1, 2], \"b\": {\"x\": 1}}]")
  assert_eq(rows[1], ["[1,2]", "{\"x\":1}"])
}

///|
test "parse_json_table rejects malformed or non-table json" {
  assert_eq(@tablekit.parse_json_table("[{\"a\": }]").length(), 0)
  assert_eq(@tablekit.parse_json_table("{\"a\": 1}").length(), 0)
  assert_eq(@tablekit.parse_json_table("[1, 2]").length(), 0)
  assert_eq(@tablekit.parse_json_table("").length(), 0)
  assert_eq(@tablekit.parse_json_table("[]").length(), 0)
}

///|
test "json round-trips rows through objects" {
  let rows = [["name", "score"], ["小明", "90"], ["小红", "85"]]
  assert_eq(@tablekit.parse_json_table(@tablekit.to_json(rows)), rows)
}
