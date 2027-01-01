///|
/// Runnable demo: take a spreadsheet paste (TSV), clean it, sort by
/// score, then render it as a Markdown table for a report, as JSON
/// for a program, and print column statistics.
/// Run with `moon run cmd/main` from the project root.
fn main {
  let pasted = "姓名\t分数\t备注\n" +
    "小明\t90\t稳定发挥\n" +
    "小红\t100\t满分\n" +
    "阿强\t85\t继续努力\n" +
    "小明\t90\t稳定发挥\n"
  let rows = @tablekit.dedupe_rows(
    @tablekit.clean_table(@tablekit.parse_any(pasted)),
  )
  println("input sniffed as: " + @tablekit.sniff_format(pasted))
  println("after cleaning and de-duplicating, sorted by score:")
  let sorted = @tablekit.sort_by_column(rows, 1, numeric=true, descending=true)
  println(@tablekit.to_markdown_table(sorted, align_numeric=true))
  println("the same table as JSON:")
  println(@tablekit.to_json(sorted))
  println("column statistics:")
  println(@tablekit.stats_report(sorted))
  let issues = @tablekit.validate_table(sorted)
  println("validation issues: " + issues.length().to_string())
}
