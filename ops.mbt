///|
/// Table-shaping operations: cleaning, de-duplicating, transposing,
/// selecting / dropping columns, sorting, filtering and slicing.
/// Every operation copies rows instead of mutating its input, and
/// keeps the header row in place unless told otherwise.

///|
/// Trim surrounding whitespace from every cell.
/// Example: `trim_cells([[" a ", " b"]])` is `[["a", "b"]]`.
pub fn trim_cells(rows : Array[Array[String]]) -> Array[Array[String]] {
  let out : Array[Array[String]] = []
  for row in rows {
    let copy : Array[String] = []
    for cell in row {
      copy.push(trim_str(cell))
    }
    out.push(copy)
  }
  out
}

///|
fn row_is_empty(row : Array[String]) -> Bool {
  for cell in row {
    if trim_str(cell).length() > 0 {
      return false
    }
  }
  true
}

///|
/// Drop rows whose cells are all empty (or whitespace).
/// Example: `drop_empty_rows([["a"], [""], ["b"]])` keeps two rows.
pub fn drop_empty_rows(rows : Array[Array[String]]) -> Array[Array[String]] {
  let out : Array[Array[String]] = []
  for row in rows {
    if !row_is_empty(row) {
      out.push(row)
    }
  }
  out
}

///|
/// Drop columns whose cells are all empty (or whitespace), header
/// included. Useful after pasting a spreadsheet range with a blank
/// spacer column in the middle.
pub fn drop_empty_columns(rows : Array[Array[String]]) -> Array[Array[String]] {
  let padded = pad_rows(rows)
  let keep : Array[Int32] = []
  for c in 0..<table_width(padded) {
    let mut empty = true
    for r in 0..<padded.length() {
      if trim_str(padded[r][c]).length() > 0 {
        empty = false
        break
      }
    }
    if !empty {
      keep.push(c)
    }
  }
  select_columns(padded, keep)
}

///|
/// One-call tidy-up for pasted data: trim cells, drop empty rows,
/// drop empty columns and pad ragged rows to a rectangle.
/// Example: `clean_table([[" 姓名 ", ""], ["小明", ""], ["", ""]])`
/// is `[["姓名"], ["小明"]]`.
pub fn clean_table(rows : Array[Array[String]]) -> Array[Array[String]] {
  pad_rows(drop_empty_columns(drop_empty_rows(trim_cells(rows))))
}

///|
fn rows_equal(a : Array[String], b : Array[String]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i in 0..<a.length() {
    if a[i] != b[i] {
      return false
    }
  }
  true
}

///|
/// Remove duplicate data rows, keeping the first occurrence and the
/// original order. With `header=true` (default) the header row is
/// always kept and never treated as a duplicate.
/// Example: `dedupe_rows([["a"], ["1"], ["1"], ["2"]])` has 3 rows.
pub fn dedupe_rows(
  rows : Array[Array[String]],
  header~ : Bool = true,
) -> Array[Array[String]] {
  let out : Array[Array[String]] = []
  let start = if header && rows.length() > 0 {
    out.push(rows[0])
    1
  } else {
    0
  }
  for r in start..<rows.length() {
    // Compare only against kept data rows: a data row that happens
    // to equal the header is not a duplicate of it.
    let first_data = if header && rows.length() > 0 { 1 } else { 0 }
    let mut duplicate = false
    for i in first_data..<out.length() {
      if rows_equal(out[i], rows[r]) {
        duplicate = true
        break
      }
    }
    if !duplicate {
      out.push(rows[r])
    }
  }
  out
}

///|
/// Transpose the table (rows become columns). Ragged input is padded
/// with empty cells first.
/// Example: `transpose([["a", "b"], ["1", "2"]])` is
/// `[["a", "1"], ["b", "2"]]`.
pub fn transpose(rows : Array[Array[String]]) -> Array[Array[String]] {
  let padded = pad_rows(rows)
  let out : Array[Array[String]] = []
  for c in 0..<table_width(padded) {
    let row : Array[String] = []
    for r in 0..<padded.length() {
      row.push(padded[r][c])
    }
    out.push(row)
  }
  out
}

///|
/// Keep only the given 0-based columns, in the given order (a column
/// may be repeated). Out-of-range indices are ignored.
/// Example: `select_columns([["a", "b", "c"]], [2, 0])` is
/// `[["c", "a"]]`.
pub fn select_columns(
  rows : Array[Array[String]],
  indices : Array[Int32],
) -> Array[Array[String]] {
  let padded = pad_rows(rows)
  let width = table_width(padded)
  let out : Array[Array[String]] = []
  for row in padded {
    let copy : Array[String] = []
    for index in indices {
      if index >= 0 && index < width {
        copy.push(row[index])
      }
    }
    out.push(copy)
  }
  out
}

///|
/// Drop the given 0-based columns, keeping the rest in order.
pub fn drop_columns(
  rows : Array[Array[String]],
  indices : Array[Int32],
) -> Array[Array[String]] {
  let keep : Array[Int32] = []
  for c in 0..<table_width(rows) {
    let mut dropped = false
    for index in indices {
      if index == c {
        dropped = true
        break
      }
    }
    if !dropped {
      keep.push(c)
    }
  }
  select_columns(rows, keep)
}

///|
/// Find a column by header name (trimmed, ASCII case-insensitive),
/// returning its 0-based index or None.
/// Example: `column_index([["Name", "分数"]], "分数")` is `Some(1)`.
pub fn column_index(rows : Array[Array[String]], name : String) -> Int32? {
  if rows.length() == 0 {
    return None
  }
  let wanted = lower_ascii(trim_str(name))
  for c in 0..<rows[0].length() {
    if lower_ascii(trim_str(rows[0][c])) == wanted {
      return Some(c)
    }
  }
  None
}

///|
fn compare_cells(
  a : String,
  b : String,
  numeric : Bool,
  descending : Bool,
) -> Int32 {
  // Empty cells always sink to the bottom, whichever direction.
  let a_empty = trim_str(a).length() == 0
  let b_empty = trim_str(b).length() == 0
  if a_empty && b_empty {
    return 0
  }
  if a_empty {
    return 1
  }
  if b_empty {
    return -1
  }
  let mut order = 0
  if numeric {
    match (parse_number(a), parse_number(b)) {
      (Some(x), Some(y)) =>
        order = if x < y { -1 } else if x > y { 1 } else { 0 }
      (Some(_), None) => order = -1
      (None, Some(_)) => order = 1
      (None, None) => order = if a < b { -1 } else if a > b { 1 } else { 0 }
    }
  } else {
    order = if a < b { -1 } else if a > b { 1 } else { 0 }
  }
  if descending {
    -order
  } else {
    order
  }
}

///|
/// Sort data rows by one 0-based column, stably (equal keys keep
/// their original order). With `numeric=true` cells compare as
/// numbers (`9` before `10`), non-numeric cells go after numeric
/// ones, and empty cells always sink to the bottom in both
/// directions. The header row stays on top unless `header=false`.
/// Example: sorting `[["姓名", "分数"], ["小红", "9"], ["小明", "10"]]`
/// by column 1 numerically puts 小红 first.
pub fn sort_by_column(
  rows : Array[Array[String]],
  col : Int32,
  numeric~ : Bool = false,
  descending~ : Bool = false,
  header~ : Bool = true,
) -> Array[Array[String]] {
  let padded = pad_rows(rows)
  let out : Array[Array[String]] = []
  let start = if header && padded.length() > 0 {
    out.push(padded[0])
    1
  } else {
    0
  }
  // Stable insertion sort: tables here are small, and stability
  // matters more than asymptotics for equal keys.
  for r in start..<padded.length() {
    let row = padded[r]
    let key = if col >= 0 && col < row.length() { row[col] } else { "" }
    let mut insert_at = out.length()
    let first_data = if header && padded.length() > 0 { 1 } else { 0 }
    for i in first_data..<out.length() {
      let other = if col >= 0 && col < out[i].length() {
        out[i][col]
      } else {
        ""
      }
      if compare_cells(key, other, numeric, descending) < 0 {
        insert_at = i
        break
      }
    }
    out.insert(insert_at, row)
  }
  out
}

///|
/// Keep data rows where any cell contains `keyword`
/// (ASCII case-insensitive; Chinese substrings match directly).
/// The header row is always kept unless `header=false`. An empty
/// keyword keeps everything.
/// Example: `filter_contains(rows, "小明")` keeps matching rows.
pub fn filter_contains(
  rows : Array[Array[String]],
  keyword : String,
  header~ : Bool = true,
) -> Array[Array[String]] {
  let out : Array[Array[String]] = []
  let start = if header && rows.length() > 0 {
    out.push(rows[0])
    1
  } else {
    0
  }
  let needle = lower_ascii(keyword)
  for r in start..<rows.length() {
    let mut matched = needle.length() == 0
    for cell in rows[r] {
      if lower_ascii(cell).contains(needle) {
        matched = true
        break
      }
    }
    if matched {
      out.push(rows[r])
    }
  }
  out
}

///|
/// Keep at most the first `n` data rows (header always kept).
pub fn head_rows(
  rows : Array[Array[String]],
  n : Int32,
  header~ : Bool = true,
) -> Array[Array[String]] {
  let out : Array[Array[String]] = []
  let start = if header && rows.length() > 0 {
    out.push(rows[0])
    1
  } else {
    0
  }
  let mut taken = 0
  for r in start..<rows.length() {
    if taken >= n {
      break
    }
    out.push(rows[r])
    taken = taken + 1
  }
  out
}

///|
/// Keep at most the last `n` data rows (header always kept, order
/// preserved).
pub fn tail_rows(
  rows : Array[Array[String]],
  n : Int32,
  header~ : Bool = true,
) -> Array[Array[String]] {
  let out : Array[Array[String]] = []
  let start = if header && rows.length() > 0 {
    out.push(rows[0])
    1
  } else {
    0
  }
  let data_count = rows.length() - start
  let skip = if data_count > n { data_count - n } else { 0 }
  for r in (start + skip)..<rows.length() {
    out.push(rows[r])
  }
  out
}

///|
/// Prepend a 1-based row-number column. The header cell is `name`
/// (default `"#"`); without a header every row is numbered.
/// Example: `add_row_numbers([["姓名"], ["小明"]])` is
/// `[["#", "姓名"], ["1", "小明"]]`.
pub fn add_row_numbers(
  rows : Array[Array[String]],
  name~ : String = "#",
  header~ : Bool = true,
) -> Array[Array[String]] {
  let out : Array[Array[String]] = []
  for r in 0..<rows.length() {
    let copy : Array[String] = []
    if header && r == 0 {
      copy.push(name)
    } else {
      let number = if header { r } else { r + 1 }
      copy.push(number.to_string())
    }
    for cell in rows[r] {
      copy.push(cell)
    }
    out.push(copy)
  }
  out
}
