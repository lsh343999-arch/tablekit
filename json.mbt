///|
/// JSON conversion both ways: rows to a JSON array of objects (the
/// shape APIs and front-ends expect), and a JSON array of flat
/// objects / arrays back to rows. The parser is a small hand-written
/// recursive descent parser; malformed input yields an empty table
/// instead of raising, matching the rest of the library.

///|
fn hex_digit(n : Int32) -> Char {
  if n < 10 {
    match ('0'.to_int() + n).to_char() {
      Some(c) => c
      None => '0'
    }
  } else {
    match ('a'.to_int() + n - 10).to_char() {
      Some(c) => c
      None => 'a'
    }
  }
}

///|
/// Escape a string for inclusion in JSON (without the quotes).
/// Control characters become `\u00XX`; non-ASCII text such as Chinese
/// is kept as-is, which is valid JSON and far more readable.
/// Example: `escape_json("a\"b\nc")` is `"a\\\"b\\nc"`.
pub fn escape_json(text : String) -> String {
  let buf = StringBuilder()
  for c in text.iter() {
    match c {
      '"' => buf.write_string("\\\"")
      '\\' => buf.write_string("\\\\")
      '\n' => buf.write_string("\\n")
      '\r' => buf.write_string("\\r")
      '\t' => buf.write_string("\\t")
      _ =>
        if c.to_int() < 0x20 {
          buf.write_string("\\u00")
          buf.write_char(hex_digit(c.to_int() / 16))
          buf.write_char(hex_digit(c.to_int() % 16))
        } else {
          buf.write_char(c)
        }
    }
  }
  buf.to_string()
}

///|
fn is_json_number(s : String) -> Bool {
  // Strict JSON number grammar, so "01" or "1." stay strings.
  let chars = chars_of(s)
  let mut i = 0
  if i < chars.length() && chars[i] == '-' {
    i = i + 1
  }
  if i >= chars.length() {
    return false
  }
  if chars[i] == '0' {
    i = i + 1
  } else if chars[i] >= '1' && chars[i] <= '9' {
    while i < chars.length() && chars[i] >= '0' && chars[i] <= '9' {
      i = i + 1
    }
  } else {
    return false
  }
  if i < chars.length() && chars[i] == '.' {
    i = i + 1
    let mut digits = 0
    while i < chars.length() && chars[i] >= '0' && chars[i] <= '9' {
      i = i + 1
      digits = digits + 1
    }
    if digits == 0 {
      return false
    }
  }
  if i < chars.length() && (chars[i] == 'e' || chars[i] == 'E') {
    i = i + 1
    if i < chars.length() && (chars[i] == '-' || chars[i] == '+') {
      i = i + 1
    }
    let mut digits = 0
    while i < chars.length() && chars[i] >= '0' && chars[i] <= '9' {
      i = i + 1
      digits = digits + 1
    }
    if digits == 0 {
      return false
    }
  }
  i == chars.length()
}

///|
fn cell_to_json(cell : String, infer : Bool) -> String {
  let s = trim_str(cell)
  if infer {
    if s.length() == 0 {
      return "null"
    }
    let lower = lower_ascii(s)
    if lower == "true" || lower == "false" {
      return lower
    }
    if is_json_number(s) {
      return s
    }
  }
  "\"" + escape_json(cell) + "\""
}

///|
/// Render rows as pretty-printed JSON. With `header=true` (default)
/// the result is an array of objects keyed by the header row;
/// duplicate headers get a `_2`, `_3` suffix and empty headers become
/// `col1`, `col2`, …. With `header=false` it is an array of arrays.
/// With `infer=true` (default) empty cells become `null`, `true`/
/// `false` become booleans and strict JSON numbers stay numbers;
/// everything else is a string. Set `infer=false` to keep every
/// cell a string.
/// Example: `to_json([["name", "score"], ["小明", "90"]])` contains
/// `"score": 90`.
pub fn to_json(
  rows : Array[Array[String]],
  header~ : Bool = true,
  infer~ : Bool = true,
) -> String {
  let padded = pad_rows(rows)
  let width = table_width(padded)
  let buf = StringBuilder()
  buf.write_string("[\n")
  if header {
    if padded.length() == 0 {
      return "[]\n"
    }
    let keys : Array[String] = []
    for c in 0..<width {
      let raw = trim_str(padded[0][c])
      let base = if raw.length() == 0 {
        "col" + (c + 1).to_string()
      } else {
        raw
      }
      let mut key = base
      let mut suffix = 2
      let mut clash = true
      while clash {
        clash = false
        for existing in keys {
          if existing == key {
            clash = true
            break
          }
        }
        if clash {
          key = base + "_" + suffix.to_string()
          suffix = suffix + 1
        }
      }
      keys.push(key)
    }
    for r in 1..<padded.length() {
      buf.write_string("  {")
      for c in 0..<width {
        if c > 0 {
          buf.write_string(", ")
        }
        buf.write_string(
          "\"" +
          escape_json(keys[c]) +
          "\": " +
          cell_to_json(padded[r][c], infer),
        )
      }
      buf.write_string("}")
      if r + 1 < padded.length() {
        buf.write_string(",")
      }
      buf.write_string("\n")
    }
  } else {
    for r in 0..<padded.length() {
      buf.write_string("  [")
      for c in 0..<width {
        if c > 0 {
          buf.write_string(", ")
        }
        buf.write_string(cell_to_json(padded[r][c], infer))
      }
      buf.write_string("]")
      if r + 1 < padded.length() {
        buf.write_string(",")
      }
      buf.write_string("\n")
    }
  }
  buf.write_string("]\n")
  buf.to_string()
}

///|
priv enum JsonValue {
  JNull
  JBool(Bool)
  JNum(String)
  JStr(String)
  JArr(Array[JsonValue])
  JObj(Array[(String, JsonValue)])
}

///|
priv struct JsonParser {
  chars : Array[Char]
  mut pos : Int32
  mut ok : Bool
}

///|
fn json_skip_ws(p : JsonParser) -> Unit {
  while p.pos < p.chars.length() &&
        (
          p.chars[p.pos] == ' ' ||
          p.chars[p.pos] == '\t' ||
          p.chars[p.pos] == '\n' ||
          p.chars[p.pos] == '\r'
        ) {
    p.pos = p.pos + 1
  }
}

///|
fn json_parse_string(p : JsonParser) -> String {
  // Assumes the opening quote is at p.pos.
  p.pos = p.pos + 1
  let buf = StringBuilder()
  while p.pos < p.chars.length() {
    let c = p.chars[p.pos]
    if c == '"' {
      p.pos = p.pos + 1
      return buf.to_string()
    }
    if c == '\\' {
      if p.pos + 1 >= p.chars.length() {
        p.ok = false
        return buf.to_string()
      }
      let esc = p.chars[p.pos + 1]
      match esc {
        '"' => buf.write_char('"')
        '\\' => buf.write_char('\\')
        '/' => buf.write_char('/')
        'b' => buf.write_char('\b')
        'f' => buf.write_char('\f')
        'n' => buf.write_char('\n')
        'r' => buf.write_char('\r')
        't' => buf.write_char('\t')
        'u' => {
          let code = json_parse_hex4(p, p.pos + 2)
          if !p.ok {
            return buf.to_string()
          }
          p.pos = p.pos + 4
          // Combine a UTF-16 surrogate pair when one follows.
          if code >= 0xD800 &&
            code <= 0xDBFF &&
            p.pos + 2 < p.chars.length() &&
            p.chars[p.pos + 2] == '\\' &&
            p.chars[p.pos + 3] == 'u' {
            let low = json_parse_hex4(p, p.pos + 4)
            if p.ok && low >= 0xDC00 && low <= 0xDFFF {
              let combined = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
              match combined.to_char() {
                Some(ch) => buf.write_char(ch)
                None => p.ok = false
              }
              p.pos = p.pos + 6
            } else {
              p.ok = false
              return buf.to_string()
            }
          } else {
            match code.to_char() {
              Some(ch) => buf.write_char(ch)
              None => p.ok = false
            }
          }
        }
        _ => {
          p.ok = false
          return buf.to_string()
        }
      }
      p.pos = p.pos + 2
    } else {
      buf.write_char(c)
      p.pos = p.pos + 1
    }
  }
  p.ok = false
  buf.to_string()
}

///|
fn json_parse_hex4(p : JsonParser, start : Int32) -> Int32 {
  if start + 4 > p.chars.length() {
    p.ok = false
    return 0
  }
  let mut value = 0
  for i in start..<(start + 4) {
    let c = p.chars[i]
    let digit = if c >= '0' && c <= '9' {
      c.to_int() - '0'.to_int()
    } else if c >= 'a' && c <= 'f' {
      c.to_int() - 'a'.to_int() + 10
    } else if c >= 'A' && c <= 'F' {
      c.to_int() - 'A'.to_int() + 10
    } else {
      p.ok = false
      return 0
    }
    value = value * 16 + digit
  }
  value
}

///|
fn json_expect(p : JsonParser, word : String) -> Bool {
  let expected = chars_of(word)
  if p.pos + expected.length() > p.chars.length() {
    p.ok = false
    return false
  }
  for i in 0..<expected.length() {
    if p.chars[p.pos + i] != expected[i] {
      p.ok = false
      return false
    }
  }
  p.pos = p.pos + expected.length()
  true
}

///|
fn json_parse_value(p : JsonParser) -> JsonValue {
  json_skip_ws(p)
  if p.pos >= p.chars.length() {
    p.ok = false
    return JNull
  }
  let c = p.chars[p.pos]
  match c {
    '{' => {
      p.pos = p.pos + 1
      let pairs : Array[(String, JsonValue)] = []
      json_skip_ws(p)
      if p.pos < p.chars.length() && p.chars[p.pos] == '}' {
        p.pos = p.pos + 1
        return JObj(pairs)
      }
      while p.ok {
        json_skip_ws(p)
        if p.pos >= p.chars.length() || p.chars[p.pos] != '"' {
          p.ok = false
          break
        }
        let key = json_parse_string(p)
        json_skip_ws(p)
        if p.pos >= p.chars.length() || p.chars[p.pos] != ':' {
          p.ok = false
          break
        }
        p.pos = p.pos + 1
        let value = json_parse_value(p)
        pairs.push((key, value))
        json_skip_ws(p)
        if p.pos < p.chars.length() && p.chars[p.pos] == ',' {
          p.pos = p.pos + 1
        } else if p.pos < p.chars.length() && p.chars[p.pos] == '}' {
          p.pos = p.pos + 1
          break
        } else {
          p.ok = false
          break
        }
      }
      JObj(pairs)
    }
    '[' => {
      p.pos = p.pos + 1
      let items : Array[JsonValue] = []
      json_skip_ws(p)
      if p.pos < p.chars.length() && p.chars[p.pos] == ']' {
        p.pos = p.pos + 1
        return JArr(items)
      }
      while p.ok {
        items.push(json_parse_value(p))
        json_skip_ws(p)
        if p.pos < p.chars.length() && p.chars[p.pos] == ',' {
          p.pos = p.pos + 1
        } else if p.pos < p.chars.length() && p.chars[p.pos] == ']' {
          p.pos = p.pos + 1
          break
        } else {
          p.ok = false
          break
        }
      }
      JArr(items)
    }
    '"' => JStr(json_parse_string(p))
    't' => if json_expect(p, "true") { JBool(true) } else { JNull }
    'f' => if json_expect(p, "false") { JBool(false) } else { JNull }
    'n' => {
      ignore(json_expect(p, "null"))
      JNull
    }
    _ => {
      let start = p.pos
      while p.pos < p.chars.length() &&
            (
              (p.chars[p.pos] >= '0' && p.chars[p.pos] <= '9') ||
              p.chars[p.pos] == '-' ||
              p.chars[p.pos] == '+' ||
              p.chars[p.pos] == '.' ||
              p.chars[p.pos] == 'e' ||
              p.chars[p.pos] == 'E'
            ) {
        p.pos = p.pos + 1
      }
      let buf = StringBuilder()
      for i in start..<p.pos {
        buf.write_char(p.chars[i])
      }
      let text = buf.to_string()
      if !is_json_number(text) {
        p.ok = false
      }
      JNum(text)
    }
  }
}

///|
fn json_value_to_cell(value : JsonValue) -> String {
  match value {
    JNull => ""
    JBool(b) => if b { "true" } else { "false" }
    JNum(text) => text
    JStr(text) => text
    JArr(_) | JObj(_) => json_compact(value)
  }
}

///|
fn json_compact(value : JsonValue) -> String {
  match value {
    JNull => "null"
    JBool(b) => if b { "true" } else { "false" }
    JNum(text) => text
    JStr(text) => "\"" + escape_json(text) + "\""
    JArr(items) => {
      let buf = StringBuilder()
      buf.write_string("[")
      for i in 0..<items.length() {
        if i > 0 {
          buf.write_string(",")
        }
        buf.write_string(json_compact(items[i]))
      }
      buf.write_string("]")
      buf.to_string()
    }
    JObj(pairs) => {
      let buf = StringBuilder()
      buf.write_string("{")
      for i in 0..<pairs.length() {
        if i > 0 {
          buf.write_string(",")
        }
        let (key, item) = pairs[i]
        buf.write_string("\"" + escape_json(key) + "\":" + json_compact(item))
      }
      buf.write_string("}")
      buf.to_string()
    }
  }
}

///|
/// Parse a JSON array into rows. An array of flat objects becomes a
/// header row (the union of keys, in first-seen order) plus one row
/// per object, missing keys left empty; an array of arrays becomes
/// rows directly. `null` becomes an empty cell, nested values are
/// kept as compact JSON text. Anything else (or malformed JSON)
/// yields an empty table.
/// Example: `parse_json_table("[{\"name\": \"小明\", \"score\": 90}]")`
/// is `[["name", "score"], ["小明", "90"]]`.
pub fn parse_json_table(content : String) -> Array[Array[String]] {
  let parser : JsonParser = { chars: chars_of(content), pos: 0, ok: true, }
  let value = json_parse_value(parser)
  json_skip_ws(parser)
  if !parser.ok || parser.pos != parser.chars.length() {
    return []
  }
  match value {
    JArr(items) => {
      if items.length() == 0 {
        return []
      }
      let mut all_objects = true
      let mut all_arrays = true
      for item in items {
        match item {
          JObj(_) => all_arrays = false
          JArr(_) => all_objects = false
          _ => {
            all_objects = false
            all_arrays = false
          }
        }
      }
      if all_objects {
        let keys : Array[String] = []
        for item in items {
          match item {
            JObj(pairs) =>
              for pair in pairs {
                let (key, _) = pair
                let mut seen = false
                for existing in keys {
                  if existing == key {
                    seen = true
                    break
                  }
                }
                if !seen {
                  keys.push(key)
                }
              }
            _ => ()
          }
        }
        let rows : Array[Array[String]] = [keys]
        for item in items {
          match item {
            JObj(pairs) => {
              let row : Array[String] = []
              for key in keys {
                let mut cell = ""
                for pair in pairs {
                  let (pair_key, pair_value) = pair
                  if pair_key == key {
                    cell = json_value_to_cell(pair_value)
                  }
                }
                row.push(cell)
              }
              rows.push(row)
            }
            _ => ()
          }
        }
        rows
      } else if all_arrays {
        let rows : Array[Array[String]] = []
        for item in items {
          match item {
            JArr(cells) => {
              let row : Array[String] = []
              for cell in cells {
                row.push(json_value_to_cell(cell))
              }
              rows.push(row)
            }
            _ => ()
          }
        }
        rows
      } else {
        []
      }
    }
    _ => []
  }
}
