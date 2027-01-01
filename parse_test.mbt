///|
test "parse_csv parses header and rows" {
  let rows = @tablekit.parse_csv("name,score\n小明,90\n小红,85\n")
  assert_eq(rows.length(), 3)
  assert_eq(rows[0], ["name", "score"])
  assert_eq(rows[1], ["小明", "90"])
  assert_eq(rows[2][1], "85")
}

///|
test "parse_csv honours quoted commas quotes and newlines" {
  let rows = @tablekit.parse_csv(
    "name,note\n\"小明\",\"你好, 世界\"\n\"小红\",\"他说\"\"好\"\"\"\n\"阿强\",\"第一行\n第二行\"\n",
  )
  assert_eq(rows.length(), 4)
  assert_eq(rows[1][1], "你好, 世界")
  assert_eq(rows[2][1], "他说\"好\"")
  assert_eq(rows[3][1], "第一行\n第二行")
}

///|
test "parse_csv strips BOM and handles CRLF" {
  let rows = @tablekit.parse_csv("\u{FEFF}name,score\r\n小明,90\r\n")
  assert_eq(rows, [["name", "score"], ["小明", "90"]])
}

///|
test "parse_csv skips blank lines and tolerates no trailing newline" {
  let rows = @tablekit.parse_csv("a,b\n\n1,2\n\n3,4")
  assert_eq(rows.length(), 3)
  assert_eq(rows[2], ["3", "4"])
}

///|
test "parse_csv of empty input is an empty table" {
  assert_eq(@tablekit.parse_csv("").length(), 0)
  assert_eq(@tablekit.parse_csv("\n\n").length(), 0)
}

///|
test "parse_csv keeps empty and trailing fields" {
  let rows = @tablekit.parse_csv("a,b,c\n1,,3\n4,5,\n")
  assert_eq(rows[1], ["1", "", "3"])
  assert_eq(rows[2], ["4", "5", ""])
}

///|
test "parse_tsv reads spreadsheet paste" {
  let rows = @tablekit.parse_tsv("姓名\t分数\n小明\t90\n")
  assert_eq(rows, [["姓名", "分数"], ["小明", "90"]])
}

///|
test "parse_delimited supports semicolon European CSV" {
  let rows = @tablekit.parse_delimited("name;score\n小明;90", ';')
  assert_eq(rows[1], ["小明", "90"])
}

///|
test "detect_delimiter picks tab semicolon pipe and comma" {
  assert_eq(@tablekit.detect_delimiter("a\tb\tc\n1\t2\t3"), '\t')
  assert_eq(@tablekit.detect_delimiter("a;b;c"), ';')
  assert_eq(@tablekit.detect_delimiter("a|b|c"), '|')
  assert_eq(@tablekit.detect_delimiter("a,b,c"), ',')
  assert_eq(@tablekit.detect_delimiter("onlyone"), ',')
}

///|
test "detect_delimiter ignores delimiters inside quotes" {
  assert_eq(@tablekit.detect_delimiter("\"a,b,c\"\td"), '\t')
}

///|
test "sniff_format recognises json markdown tsv csv" {
  assert_eq(@tablekit.sniff_format("[{\"a\": 1}]"), "json")
  assert_eq(@tablekit.sniff_format("| a |\n| --- |\n| 1 |"), "markdown")
  assert_eq(@tablekit.sniff_format("a\tb\n1\t2"), "tsv")
  assert_eq(@tablekit.sniff_format("a,b\n1,2"), "csv")
}

///|
test "parse_any dispatches on sniffed format" {
  assert_eq(@tablekit.parse_any("a\tb\n1\t2")[1], ["1", "2"])
  assert_eq(@tablekit.parse_any("| a |\n| --- |\n| 1 |")[1], ["1"])
  assert_eq(@tablekit.parse_any("[{\"a\": 1}]")[1], ["1"])
  assert_eq(@tablekit.parse_any("a;b\n1;2")[1], ["1", "2"])
}

///|
test "to_csv quotes only fields that need it" {
  let text = @tablekit.to_csv([
    ["name", "note"],
    ["小明", "你好, 世界"],
    ["小红", "他说\"好\""],
    ["阿强", " plain "],
  ])
  assert_eq(
    text, "name,note\n小明,\"你好, 世界\"\n小红,\"他说\"\"好\"\"\"\n阿强,\" plain \"\n",
  )
}

///|
test "csv round-trips through parse and render" {
  let rows = [["a", "b,c"], ["d\"e", "f\ng"], ["", "h"]]
  assert_eq(@tablekit.parse_csv(@tablekit.to_csv(rows)), rows)
}

///|
test "to_tsv replaces tabs and newlines inside cells" {
  assert_eq(
    @tablekit.to_tsv([["a", "b"], ["1\t2", "3\n4"]]),
    "a\tb\n1 2\t3 4\n",
  )
}

///|
test "table_width and pad_rows rectangularise ragged rows" {
  assert_eq(@tablekit.table_width([["a", "b"], ["c"]]), 2)
  assert_eq(@tablekit.table_width([]), 0)
  assert_eq(@tablekit.pad_rows([["a"], ["b", "c"]]), [["a", ""], ["b", "c"]])
}

///|
test "lower_ascii folds ASCII and keeps Chinese" {
  assert_eq(@tablekit.lower_ascii("AbC中文XyZ"), "abc中文xyz")
}
