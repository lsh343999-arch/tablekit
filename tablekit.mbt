///|
/// tablekit: convert, clean, sort and summarise small tables.
///
/// A table is `Array[Array[String]]` — rows of cells, first row usually
/// the header. Everything is a pure function on strings, so the same
/// code runs on the native, JS and Wasm backends with no dependencies.
/// The formats covered are the ones people actually paste between
/// tools: CSV (exports), TSV (copying out of Excel / Sheets),
/// Markdown tables (reports and READMEs) and JSON (programs).

///|
fn chars_of(s : String) -> Array[Char] {
  let out : Array[Char] = []
  for c in s.iter() {
    out.push(c)
  }
  out
}

///|
fn trim_str(s : String) -> String {
  s.trim().to_owned()
}

///|
/// Lower-case ASCII letters only; other characters (Chinese included)
/// pass through unchanged. Used for case-insensitive matching where
/// full Unicode case folding would be overkill.
/// Example: `lower_ascii("AbC中文")` is `"abc中文"`.
pub fn lower_ascii(s : String) -> String {
  let buf = StringBuilder()
  for c in s.iter() {
    if c >= 'A' && c <= 'Z' {
      match (c.to_int() + 32).to_char() {
        Some(lower) => buf.write_char(lower)
        None => buf.write_char(c)
      }
    } else {
      buf.write_char(c)
    }
  }
  buf.to_string()
}

///|
/// The widest row length in the table (0 for an empty table).
/// Example: `table_width([["a", "b"], ["c"]])` is `2`.
pub fn table_width(rows : Array[Array[String]]) -> Int32 {
  let mut width = 0
  for row in rows {
    if row.length() > width {
      width = row.length()
    }
  }
  width
}

///|
/// Pad every row with empty cells up to the widest row, so later code
/// can index any column safely. Rows are copied, never mutated.
/// Example: `pad_rows([["a"], ["b", "c"]])` is `[["a", ""], ["b", "c"]]`.
pub fn pad_rows(rows : Array[Array[String]]) -> Array[Array[String]] {
  let width = table_width(rows)
  let out : Array[Array[String]] = []
  for row in rows {
    let copy : Array[String] = []
    for i in 0..<width {
      copy.push(if i < row.length() { row[i] } else { "" })
    }
    out.push(copy)
  }
  out
}

///|
/// Parse delimited text (CSV with `','`, TSV with `'\t'`, or any other
/// single-character delimiter) following RFC 4180 quoting: a field may
/// be wrapped in double quotes, inside which the delimiter, newlines
/// and `""` (an escaped quote) are literal. A leading UTF-8 BOM (as
/// written by Excel) is stripped, CRLF and LF line endings both work,
/// and completely blank lines are skipped.
/// Example: `parse_delimited("a,\"b,c\"\n1,2", ',')` is
/// `[["a", "b,c"], ["1", "2"]]`.
pub fn parse_delimited(
  content : String,
  delimiter : Char,
) -> Array[Array[String]] {
  let chars = chars_of(content)
  let rows : Array[Array[String]] = []
  let mut row : Array[String] = []
  let mut field = StringBuilder()
  let mut field_len = 0
  let mut field_quoted = false
  let mut in_quotes = false
  let mut line_has_content = false
  let mut i = 0
  // Strip a UTF-8 BOM so Excel exports do not pollute the first header.
  if chars.length() > 0 && chars[0].to_int() == 0xFEFF {
    i = 1
  }
  while i < chars.length() {
    let c = chars[i]
    if in_quotes {
      if c == '"' {
        if i + 1 < chars.length() && chars[i + 1] == '"' {
          field.write_char('"')
          field_len = field_len + 1
          i = i + 2
        } else {
          in_quotes = false
          i = i + 1
        }
      } else {
        field.write_char(c)
        field_len = field_len + 1
        i = i + 1
      }
    } else if c == '"' && field_len == 0 && !field_quoted {
      in_quotes = true
      field_quoted = true
      line_has_content = true
      i = i + 1
    } else if c == delimiter {
      row.push(field.to_string())
      field = StringBuilder()
      field_len = 0
      field_quoted = false
      line_has_content = true
      i = i + 1
    } else if c == '\n' {
      if line_has_content || row.length() > 0 || field_quoted {
        row.push(field.to_string())
        rows.push(row)
      }
      row = []
      field = StringBuilder()
      field_len = 0
      field_quoted = false
      line_has_content = false
      i = i + 1
    } else if c == '\r' {
      // Part of a CRLF ending (or a lone CR): never cell content here.
      i = i + 1
    } else {
      field.write_char(c)
      field_len = field_len + 1
      line_has_content = true
      i = i + 1
    }
  }
  if line_has_content || row.length() > 0 || field_quoted {
    row.push(field.to_string())
    rows.push(row)
  }
  rows
}

///|
/// Parse CSV text. See `parse_delimited` for the quoting rules.
/// Example: `parse_csv("name,score\n小明,90")` is
/// `[["name", "score"], ["小明", "90"]]`.
pub fn parse_csv(content : String) -> Array[Array[String]] {
  parse_delimited(content, ',')
}

///|
/// Parse TSV text, as produced by copying cells out of Excel or
/// Google Sheets. Quoted fields (which Sheets uses for cells holding
/// tabs or newlines) are honoured the same way as in CSV.
/// Example: `parse_tsv("a\tb\n1\t2")` is `[["a", "b"], ["1", "2"]]`.
pub fn parse_tsv(content : String) -> Array[Array[String]] {
  parse_delimited(content, '\t')
}

///|
fn needs_quotes(cell : String, delimiter : Char) -> Bool {
  if cell.length() == 0 {
    return false
  }
  let chars = chars_of(cell)
  if chars[0] == ' ' || chars[chars.length() - 1] == ' ' {
    return true
  }
  for c in chars {
    if c == delimiter || c == '"' || c == '\n' || c == '\r' {
      return true
    }
  }
  false
}

///|
/// Render rows as delimited text, quoting exactly the fields that
/// need it (delimiter, quote, newline or edge spaces inside).
/// The output ends with a newline; an empty table renders as `""`.
/// Example: `to_delimited([["a", "b,c"]], ',')` is `"a,\"b,c\"\n"`.
pub fn to_delimited(rows : Array[Array[String]], delimiter : Char) -> String {
  let buf = StringBuilder()
  for row in rows {
    for i in 0..<row.length() {
      if i > 0 {
        buf.write_char(delimiter)
      }
      let cell = row[i]
      if needs_quotes(cell, delimiter) {
        buf.write_char('"')
        buf.write_string(cell.replace_all(old="\"", new="\"\""))
        buf.write_char('"')
      } else {
        buf.write_string(cell)
      }
    }
    buf.write_string("\n")
  }
  buf.to_string()
}

///|
/// Render rows as CSV text (RFC 4180 quoting, LF line endings).
/// Example: `to_csv([["name", "score"], ["小明", "90"]])` is
/// `"name,score\n小明,90\n"`.
pub fn to_csv(rows : Array[Array[String]]) -> String {
  to_delimited(rows, ',')
}

///|
/// Render rows as TSV text for pasting back into a spreadsheet.
/// TSV has no quoting standard, so tabs and newlines inside cells are
/// replaced with a single space each (documented lossy step).
/// Example: `to_tsv([["a", "b"], ["1", "2"]])` is `"a\tb\n1\t2\n"`.
pub fn to_tsv(rows : Array[Array[String]]) -> String {
  let cleaned : Array[Array[String]] = []
  for row in rows {
    let copy : Array[String] = []
    for cell in row {
      copy.push(
        cell
        .replace_all(old="\t", new=" ")
        .replace_all(old="\r\n", new=" ")
        .replace_all(old="\n", new=" ")
        .replace_all(old="\r", new=" "),
      )
    }
    cleaned.push(copy)
  }
  // No quoting in TSV: join directly instead of to_delimited.
  let buf = StringBuilder()
  for row in cleaned {
    for i in 0..<row.length() {
      if i > 0 {
        buf.write_char('\t')
      }
      buf.write_string(row[i])
    }
    buf.write_string("\n")
  }
  buf.to_string()
}

///|
/// Guess the delimiter of delimited text from its first non-blank
/// line, counting tabs, commas, semicolons and pipes outside quotes.
/// Ties prefer tab, then comma, then semicolon. Defaults to `','`.
/// Example: `detect_delimiter("a\tb\tc")` is `'\t'` and
/// `detect_delimiter("a;b;c")` (European Excel CSV) is `';'`.
pub fn detect_delimiter(content : String) -> Char {
  let mut tabs = 0
  let mut commas = 0
  let mut semicolons = 0
  let mut pipes = 0
  let mut in_quotes = false
  let mut seen_any = false
  for c in content.iter() {
    if c == '\n' && seen_any {
      break
    }
    if c == '"' {
      in_quotes = !in_quotes
    } else if !in_quotes {
      match c {
        '\t' => tabs = tabs + 1
        ',' => commas = commas + 1
        ';' => semicolons = semicolons + 1
        '|' => pipes = pipes + 1
        _ => ()
      }
    }
    if c != '\n' && c != '\r' {
      seen_any = true
    }
  }
  let mut best = ','
  let mut best_count = commas
  if tabs > best_count {
    best = '\t'
    best_count = tabs
  }
  if semicolons > best_count {
    best = ';'
    best_count = semicolons
  }
  if pipes > best_count {
    best = '|'
  }
  best
}

///|
/// Sniff which supported format `content` looks like, returning
/// `"json"`, `"markdown"`, `"tsv"` or `"csv"`. JSON starts with `[`,
/// a Markdown table contains a `| --- |` separator row, TSV is
/// tab-delimited, and everything else is treated as CSV.
/// Example: `sniff_format("[{\"a\": 1}]")` is `"json"`.
pub fn sniff_format(content : String) -> String {
  let trimmed = trim_str(content)
  if trimmed.has_prefix("[") {
    return "json"
  }
  if content.contains("---") && content.contains("|") {
    return "markdown"
  }
  if detect_delimiter(content) == '\t' {
    return "tsv"
  }
  "csv"
}

///|
/// Parse any supported table text (CSV, TSV, Markdown or JSON),
/// choosing the parser with `sniff_format`. Unrecognised or empty
/// input yields an empty table instead of raising.
/// Example: `parse_any("a\tb\n1\t2")` is `[["a", "b"], ["1", "2"]]`.
pub fn parse_any(content : String) -> Array[Array[String]] {
  match sniff_format(content) {
    "json" => parse_json_table(content)
    "markdown" => parse_markdown_table(content)
    "tsv" => parse_tsv(content)
    _ => parse_delimited(content, detect_delimiter(content))
  }
}
