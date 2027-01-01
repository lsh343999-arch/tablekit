///|
/// Cell typing, number parsing, per-column statistics and table
/// validation. Numbers are parsed by hand (not via a float parser)
/// so the accepted syntax is explicit and identical on every
/// backend: thousands separators, a trailing `%`, a leading currency
/// symbol and accounting parentheses for negatives are understood.

///|
/// Parse a human-written number, returning None for non-numbers.
/// Accepted: optional sign, digits with an optional decimal part and
/// exponent, thousands separators (`1,234.5`), a trailing percent
/// (`12.5%` is 0.125), a leading `¥`/`$`/`€`, and accounting
/// parentheses (`(1,200)` is -1200).
/// Example: `parse_number("1,234.5")` is `Some(1234.5)`.
pub fn parse_number(text : String) -> Double? {
  let mut s = trim_str(text)
  if s.length() == 0 {
    return None
  }
  let mut negative = false
  if s.has_prefix("(") && s.has_suffix(")") && s.length() >= 3 {
    negative = true
    let chars = chars_of(s)
    let inner = StringBuilder()
    for i in 1..<(chars.length() - 1) {
      inner.write_char(chars[i])
    }
    s = trim_str(inner.to_string())
  }
  for symbol in ["¥", "$", "€", "￥"] {
    if s.has_prefix(symbol) {
      s = trim_str(s[symbol.length():].to_owned())
      break
    }
  }
  let mut percent = false
  if s.has_suffix("%") {
    percent = true
    let chars = chars_of(s)
    let inner = StringBuilder()
    for i in 0..<(chars.length() - 1) {
      inner.write_char(chars[i])
    }
    s = trim_str(inner.to_string())
  }
  s = s.replace_all(old=",", new="")
  let chars = chars_of(s)
  let mut i = 0
  if i < chars.length() && (chars[i] == '-' || chars[i] == '+') {
    if chars[i] == '-' {
      negative = !negative
    }
    i = i + 1
  }
  let mut value = 0.0
  let mut digits = 0
  while i < chars.length() && chars[i] >= '0' && chars[i] <= '9' {
    value = value * 10.0 + (chars[i].to_int() - '0'.to_int()).to_double()
    digits = digits + 1
    i = i + 1
  }
  if i < chars.length() && chars[i] == '.' {
    i = i + 1
    let mut place = 0.1
    while i < chars.length() && chars[i] >= '0' && chars[i] <= '9' {
      value = value + (chars[i].to_int() - '0'.to_int()).to_double() * place
      place = place / 10.0
      digits = digits + 1
      i = i + 1
    }
  }
  if digits == 0 {
    return None
  }
  if i < chars.length() && (chars[i] == 'e' || chars[i] == 'E') {
    i = i + 1
    let mut exp_negative = false
    if i < chars.length() && (chars[i] == '-' || chars[i] == '+') {
      exp_negative = chars[i] == '-'
      i = i + 1
    }
    let mut exponent = 0
    let mut exp_digits = 0
    while i < chars.length() && chars[i] >= '0' && chars[i] <= '9' {
      exponent = exponent * 10 + (chars[i].to_int() - '0'.to_int())
      exp_digits = exp_digits + 1
      i = i + 1
    }
    if exp_digits == 0 || exponent > 300 {
      return None
    }
    for _ in 0..<exponent {
      value = if exp_negative { value / 10.0 } else { value * 10.0 }
    }
  }
  if i != chars.length() {
    return None
  }
  if percent {
    value = value / 100.0
  }
  Some(if negative { -value } else { value })
}

///|
fn is_date_text(s : String) -> Bool {
  // YYYY-MM-DD or YYYY/MM/DD with sane month/day ranges.
  let chars = chars_of(s)
  if chars.length() != 10 {
    return false
  }
  let sep = chars[4]
  if (sep != '-' && sep != '/') || chars[7] != sep {
    return false
  }
  for i in 0..<10 {
    if i == 4 || i == 7 {
      continue
    }
    if chars[i] < '0' || chars[i] > '9' {
      return false
    }
  }
  let month = (chars[5].to_int() - '0'.to_int()) * 10 +
    (chars[6].to_int() - '0'.to_int())
  let day = (chars[8].to_int() - '0'.to_int()) * 10 +
    (chars[9].to_int() - '0'.to_int())
  month >= 1 && month <= 12 && day >= 1 && day <= 31
}

///|
/// Classify one cell as `"empty"`, `"integer"`, `"number"`,
/// `"boolean"`, `"date"` or `"text"`. Booleans accept
/// true/false/yes/no (any ASCII case); dates are `YYYY-MM-DD` or
/// `YYYY/MM/DD`.
/// Example: `infer_cell_type("2026-12-31")` is `"date"` and
/// `infer_cell_type("90")` is `"integer"`.
pub fn infer_cell_type(text : String) -> String {
  let s = trim_str(text)
  if s.length() == 0 {
    return "empty"
  }
  let lower = lower_ascii(s)
  if lower == "true" || lower == "false" || lower == "yes" || lower == "no" {
    return "boolean"
  }
  if is_date_text(s) {
    return "date"
  }
  match parse_number(s) {
    None => "text"
    Some(value) =>
      if value == value.to_int().to_double() &&
        !s.contains(".") &&
        !s.contains("e") &&
        !s.contains("E") &&
        !s.has_suffix("%") {
        "integer"
      } else {
        "number"
      }
  }
}

///|
/// Format a number for display: integers without a decimal point,
/// other values rounded to at most 4 decimal places with trailing
/// zeros trimmed. Deterministic across backends (no float-to-string
/// surprises like `0.30000000000000004`).
/// Example: `format_number(0.1 + 0.2)` is `"0.3"`.
pub fn format_number(value : Double) -> String {
  if value != value {
    return "NaN"
  }
  let rounded = if value >= 0.0 {
    (value * 10000.0 + 0.5).to_int()
  } else {
    (value * 10000.0 - 0.5).to_int()
  }
  if rounded % 10000 == 0 {
    return (rounded / 10000).to_string()
  }
  let sign = if rounded < 0 { "-" } else { "" }
  let magnitude = if rounded < 0 { -rounded } else { rounded }
  let whole = magnitude / 10000
  let mut fraction = (magnitude % 10000).to_string()
  while fraction.length() < 4 {
    fraction = "0" + fraction
  }
  while fraction.has_suffix("0") {
    let chars = chars_of(fraction)
    let inner = StringBuilder()
    for i in 0..<(chars.length() - 1) {
      inner.write_char(chars[i])
    }
    fraction = inner.to_string()
  }
  sign + whole.to_string() + "." + fraction
}

///|
/// Statistics for one column. `min_value`/`max_value`/`sum`/`average`
/// cover the numeric cells only and are 0 when `has_numeric` is
/// false. `distinct_count` counts distinct non-empty values.
#derive(Eq, Debug)
pub(all) struct ColumnStats {
  name : String
  count : Int32
  empty_count : Int32
  numeric_count : Int32
  distinct_count : Int32
  has_numeric : Bool
  min_value : Double
  max_value : Double
  sum : Double
  average : Double
}

///|
/// Compute statistics for column `col` (0-based). With `header=true`
/// (the default) the first row supplies the name and is not counted
/// as data. An out-of-range column yields zeroed stats.
/// Example: for `[["分数"], ["80"], ["90"], [""]]` column 0 has
/// average 85 and one empty cell.
pub fn column_stats(
  rows : Array[Array[String]],
  col : Int32,
  header~ : Bool = true,
) -> ColumnStats {
  let padded = pad_rows(rows)
  let name = if header &&
    padded.length() > 0 &&
    col >= 0 &&
    col < table_width(padded) {
    padded[0][col]
  } else {
    ""
  }
  let start = if header { 1 } else { 0 }
  let mut count = 0
  let mut empty = 0
  let mut numeric = 0
  let mut sum = 0.0
  let mut min_value = 0.0
  let mut max_value = 0.0
  let distinct : Array[String] = []
  for r in start..<padded.length() {
    if col < 0 || col >= padded[r].length() {
      continue
    }
    let cell = trim_str(padded[r][col])
    count = count + 1
    if cell.length() == 0 {
      empty = empty + 1
      continue
    }
    let mut seen = false
    for value in distinct {
      if value == cell {
        seen = true
        break
      }
    }
    if !seen {
      distinct.push(cell)
    }
    match parse_number(cell) {
      Some(value) => {
        if numeric == 0 || value < min_value {
          min_value = value
        }
        if numeric == 0 || value > max_value {
          max_value = value
        }
        numeric = numeric + 1
        sum = sum + value
      }
      None => ()
    }
  }
  {
    name,
    count,
    empty_count: empty,
    numeric_count: numeric,
    distinct_count: distinct.length(),
    has_numeric: numeric > 0,
    min_value,
    max_value,
    sum,
    average: if numeric == 0 {
      0.0
    } else {
      sum / numeric.to_double()
    },
  }
}

///|
/// Statistics for every column, in column order.
pub fn all_column_stats(
  rows : Array[Array[String]],
  header~ : Bool = true,
) -> Array[ColumnStats] {
  let out : Array[ColumnStats] = []
  for col in 0..<table_width(rows) {
    out.push(column_stats(rows, col, header~))
  }
  out
}

///|
/// A short human-readable report: table size, then one line per
/// column with counts and, for numeric columns, min/max/average/sum.
/// Suitable for a CLI `stats` command or a review note.
pub fn stats_report(
  rows : Array[Array[String]],
  header~ : Bool = true,
) -> String {
  let data_rows = if header && rows.length() > 0 {
    rows.length() - 1
  } else {
    rows.length()
  }
  let buf = StringBuilder()
  buf.write_string("rows: " + data_rows.to_string() + " (plus header)\n")
  buf.write_string("columns: " + table_width(rows).to_string() + "\n")
  for stats in all_column_stats(rows, header~) {
    buf.write_string(stats.name + ": ")
    buf.write_string("count=" + stats.count.to_string())
    buf.write_string(" empty=" + stats.empty_count.to_string())
    buf.write_string(" distinct=" + stats.distinct_count.to_string())
    if stats.has_numeric {
      buf.write_string(" numeric=" + stats.numeric_count.to_string())
      buf.write_string(" min=" + format_number(stats.min_value))
      buf.write_string(" max=" + format_number(stats.max_value))
      buf.write_string(" avg=" + format_number(stats.average))
      buf.write_string(" sum=" + format_number(stats.sum))
    }
    buf.write_string("\n")
  }
  // Drop the trailing newline; callers add their own.
  let text = buf.to_string()
  if text.has_suffix("\n") {
    let chars = chars_of(text)
    let inner = StringBuilder()
    for i in 0..<(chars.length() - 1) {
      inner.write_char(chars[i])
    }
    inner.to_string()
  } else {
    text
  }
}

///|
/// Check a table for the problems that break downstream imports:
/// ragged rows (width differs from the header), empty header names
/// and duplicate header names. Returns one message per problem;
/// an empty array means the table is clean. Row numbers in messages
/// are 1-based and count the header as row 1.
/// Example: `validate_table([["a", "a"], ["1"]])` reports the
/// duplicate header and the ragged second row.
pub fn validate_table(
  rows : Array[Array[String]],
  header~ : Bool = true,
) -> Array[String] {
  let issues : Array[String] = []
  if rows.length() == 0 {
    issues.push("table is empty")
    return issues
  }
  let width = rows[0].length()
  if header {
    for c in 0..<width {
      let name = trim_str(rows[0][c])
      if name.length() == 0 {
        issues.push("header column " + (c + 1).to_string() + " is empty")
      }
      for earlier in 0..<c {
        if trim_str(rows[0][earlier]) == name && name.length() > 0 {
          issues.push("duplicate header \"" + name + "\"")
          break
        }
      }
    }
  }
  for r in 0..<rows.length() {
    if rows[r].length() != width {
      issues.push(
        "row " +
        (r + 1).to_string() +
        " has " +
        rows[r].length().to_string() +
        " cells, expected " +
        width.to_string(),
      )
    }
  }
  issues
}
