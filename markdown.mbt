///|
/// Markdown (GitHub-flavoured) table parsing and rendering — the
/// format reports, READMEs and chat answers are written in.

///|
fn split_markdown_row(line : String) -> Array[String] {
  let trimmed = trim_str(line)
  let chars = chars_of(trimmed)
  let cells : Array[String] = []
  let mut cell = StringBuilder()
  let mut i = 0
  // Drop the optional outer pipes.
  if chars.length() > 0 && chars[0] == '|' {
    i = 1
  }
  let mut end = chars.length()
  if end > i && chars[end - 1] == '|' && !(end >= 2 && chars[end - 2] == '\\') {
    end = end - 1
  }
  while i < end {
    let c = chars[i]
    if c == '\\' && i + 1 < end && chars[i + 1] == '|' {
      cell.write_char('|')
      i = i + 2
    } else if c == '|' {
      cells.push(trim_str(cell.to_string()))
      cell = StringBuilder()
      i = i + 1
    } else {
      cell.write_char(c)
      i = i + 1
    }
  }
  cells.push(trim_str(cell.to_string()))
  // `<br>` is how a newline survives inside a Markdown cell.
  let out : Array[String] = []
  for value in cells {
    out.push(
      value
      .replace_all(old="<br>", new="\n")
      .replace_all(old="<br/>", new="\n")
      .replace_all(old="<br />", new="\n"),
    )
  }
  out
}

///|
fn is_separator_row(cells : Array[String]) -> Bool {
  if cells.length() == 0 {
    return false
  }
  for cell in cells {
    let mut dashes = 0
    for c in cell.iter() {
      match c {
        '-' => dashes = dashes + 1
        ':' | ' ' => ()
        _ => return false
      }
    }
    if dashes == 0 {
      return false
    }
  }
  true
}

///|
/// Parse a Markdown table into rows (header first). The `| --- |`
/// separator row is recognised and dropped, alignment colons are
/// accepted, `\|` unescapes to a literal pipe and `<br>` becomes a
/// newline. Lines without a pipe are ignored, so a table can be
/// lifted out of a longer document.
/// Example: parsing `"| 姓名 | 分数 |\n| --- | ---: |\n| 小明 | 90 |"`
/// gives `[["姓名", "分数"], ["小明", "90"]]`.
pub fn parse_markdown_table(content : String) -> Array[Array[String]] {
  let rows : Array[Array[String]] = []
  let normalized = content
    .replace_all(old="\r\n", new="\n")
    .replace_all(old="\r", new="\n")
  for line in normalized.split("\n") {
    let text = line.to_owned()
    if !text.contains("|") {
      continue
    }
    let cells = split_markdown_row(text)
    if is_separator_row(cells) {
      continue
    }
    rows.push(cells)
  }
  rows
}

///|
fn escape_markdown_cell(cell : String) -> String {
  cell
  .replace_all(old="|", new="\\|")
  .replace_all(old="\r\n", new="<br>")
  .replace_all(old="\n", new="<br>")
  .replace_all(old="\r", new="<br>")
}

///|
/// Render rows as a Markdown table; the first row is the header.
/// Pipes inside cells are escaped and newlines become `<br>`, so the
/// output round-trips through `parse_markdown_table`. With
/// `align_numeric=true` a column whose non-empty data cells are all
/// numbers gets a right-aligned `---:` separator.
/// Example: `to_markdown_table([["姓名", "分数"], ["小明", "90"]])` is
/// `"| 姓名 | 分数 |\n| --- | --- |\n| 小明 | 90 |\n"`.
pub fn to_markdown_table(
  rows : Array[Array[String]],
  align_numeric~ : Bool = false,
) -> String {
  if rows.length() == 0 {
    return ""
  }
  let padded = pad_rows(rows)
  let width = table_width(padded)
  let buf = StringBuilder()
  for r in 0..<padded.length() {
    buf.write_string("|")
    for c in 0..<width {
      buf.write_string(" " + escape_markdown_cell(padded[r][c]) + " |")
    }
    buf.write_string("\n")
    if r == 0 {
      buf.write_string("|")
      for c in 0..<width {
        let numeric = align_numeric && column_is_numeric(padded, c)
        buf.write_string(if numeric { " ---: |" } else { " --- |" })
      }
      buf.write_string("\n")
    }
  }
  buf.to_string()
}

///|
fn column_is_numeric(rows : Array[Array[String]], col : Int32) -> Bool {
  let mut seen = false
  for r in 1..<rows.length() {
    let cell = trim_str(rows[r][col])
    if cell.length() == 0 {
      continue
    }
    if parse_number(cell) is None {
      return false
    }
    seen = true
  }
  seen
}
