///|
/// Browser playground entry point. This package is compiled with
/// `moon build --target js` (see scripts/build-web.sh) and the
/// resulting script is loaded by web/index.html, which calls the
/// exported `process` function. All table logic is the real
/// tablekit library; the page itself contains no reimplementation.

///|
/// Run one playground operation on table text and return the result
/// as text. `op` is one of "to-md", "to-csv", "to-tsv", "to-json",
/// "clean", "dedupe", "transpose", "sort", "stats" or "check";
/// `param` is the 1-based column to sort by (numeric, descending)
/// and is ignored by the other operations. Input format (CSV, TSV,
/// Markdown or JSON) is auto-detected. Unparseable input returns a
/// short human-readable message instead of raising, so the page can
/// show it directly.
pub fn process(input : String, op : String, param : Int32) -> String {
  let rows = @lib.parse_any(input)
  if rows.length() == 0 {
    return "（没有识别到表格：请粘贴 CSV / TSV / Markdown / JSON 内容）"
  }
  match op {
    "to-md" => @lib.to_markdown_table(rows, align_numeric=true)
    "to-csv" => @lib.to_csv(rows)
    "to-tsv" => @lib.to_tsv(rows)
    "to-json" => @lib.to_json(rows)
    "clean" =>
      @lib.to_markdown_table(@lib.clean_table(rows), align_numeric=true)
    "dedupe" =>
      @lib.to_markdown_table(@lib.dedupe_rows(rows), align_numeric=true)
    "transpose" => @lib.to_markdown_table(@lib.transpose(rows))
    "sort" => {
      let col = if param >= 1 { param - 1 } else { 0 }
      @lib.to_markdown_table(
        @lib.sort_by_column(rows, col, numeric=true, descending=true),
        align_numeric=true,
      )
    }
    "stats" => @lib.stats_report(rows) + "\n"
    "check" => {
      let issues = @lib.validate_table(rows)
      if issues.length() == 0 {
        "check: ok, no problems found\n" + @lib.stats_report(rows) + "\n"
      } else {
        let buf = StringBuilder()
        for issue in issues {
          buf.write_string("problem: " + issue + "\n")
        }
        buf.to_string()
      }
    }
    _ => "（未知操作：" + op + "）"
  }
}

///|
fn main {
  // The page calls `process` directly; main only proves the package
  // links as an executable and stays silent in the browser console.
  ignore(process("", "check", 0))
}
