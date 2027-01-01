///|
/// tablekit command-line tool: convert, clean, sort and summarise
/// CSV / TSV / Markdown / JSON tables from the terminal.
///
/// Usage examples (from the project root):
///   moon run cmd/tablekit -- convert --to md examples/scores.csv
///   moon run cmd/tablekit -- sort --col 分数 --numeric --desc examples/scores.csv
///   moon run cmd/tablekit -- stats examples/scores.csv
///   cat paste.tsv | moon run cmd/tablekit -- convert --to json
///
/// Input format is auto-detected (override with --from), read from
/// the file argument or stdin. Output goes to stdout or -o <file>,
/// in the same format as the input unless --to says otherwise
/// (clean/dedupe/sort/filter/select/transpose/head/tail keep the
/// input format; convert requires --to).

///|
let version : String = "0.1.0"

///|
fn usage() -> String {
  (
    #|tablekit 0.1.0 - CSV / TSV / Markdown / JSON table toolkit
    #|
    #|Usage: tablekit <command> [options] [file]
    #|
    #|Commands:
    #|  convert    Convert between formats (--to csv|tsv|md|json)
    #|  clean      Trim cells, drop empty rows/columns, pad ragged rows
    #|  dedupe     Remove duplicate data rows
    #|  transpose  Swap rows and columns
    #|  sort       Sort by --col <name|1-based index> [--numeric] [--desc]
    #|  filter     Keep rows containing <keyword> (positional argument)
    #|  select     Keep only --cols a,b,c (names or 1-based indices)
    #|  head/tail  Keep first/last --n data rows (default 10)
    #|  stats      Print per-column statistics
    #|  check      Validate headers/row widths and print statistics
    #|
    #|Options:
    #|  -o, --output <file>  Write output to a file instead of stdout
    #|      --from <fmt>     Input format csv|tsv|md|json (default: detect)
    #|      --to <fmt>       Output format csv|tsv|md|json
    #|      --col <name|n>   Column for sort
    #|      --cols <a,b,c>   Columns for select
    #|      --numeric        Sort numerically (9 before 10)
    #|      --desc           Sort descending (empty cells still last)
    #|      --no-header      First row is data, not a header
    #|      --n <n>          Row count for head/tail
    #|  -h, --help           Show this help
    #|      --version        Show version
    #|
    #|Input is read from [file] or stdin ("-" means stdin).
    #|Exit codes: 0 ok, 1 check found problems, 2 usage or input error.
  )
}

///|
fn fail(message : String) -> Unit {
  eprintln("tablekit: error: " + message)
  @env.exit(2)
}

///|
fn parse_int_arg(text : String, what : String) -> Int32 {
  let mut digits = text
  let mut sign = 1
  if digits.has_prefix("-") {
    sign = -1
    digits = digits[1:].to_owned()
  } else if digits.has_prefix("+") {
    digits = digits[1:].to_owned()
  }
  if digits.length() == 0 {
    fail(what + " needs an integer, got \"" + text + "\"")
  }
  let mut value = 0
  for c in digits.iter() {
    if c < '0' || c > '9' {
      fail(what + " needs an integer, got \"" + text + "\"")
    }
    value = value * 10 + (c.to_int() - '0'.to_int())
  }
  sign * value
}

///|
struct Options {
  mut command : String
  mut file : String?
  mut output : String?
  mut from_format : String
  mut to_format : String
  mut col : String
  mut cols : String
  mut keyword : String
  mut numeric : Bool
  mut descending : Bool
  mut no_header : Bool
  mut n : Int32
}

///|
fn parse_args(args : Array[String]) -> Options {
  let opts : Options = {
    command: "",
    file: None,
    output: None,
    from_format: "",
    to_format: "",
    col: "",
    cols: "",
    keyword: "",
    numeric: false,
    descending: false,
    no_header: false,
    n: 10,
  }
  let positional : Array[String] = []
  let mut i = 0
  while i < args.length() {
    let arg = args[i]
    match arg {
      "-h" | "--help" | "help" => {
        println(usage())
        @env.exit(0)
      }
      "--version" | "version" => {
        println("tablekit " + version)
        @env.exit(0)
      }
      "--numeric" => opts.numeric = true
      "--desc" => opts.descending = true
      "--no-header" => opts.no_header = true
      "-o" | "--output" | "--from" | "--to" | "--col" | "--cols" | "--n" => {
        if i + 1 >= args.length() {
          fail("option " + arg + " needs a value")
        }
        let value = args[i + 1]
        i = i + 1
        match arg {
          "-o" | "--output" => opts.output = Some(value)
          "--from" => opts.from_format = value
          "--to" => opts.to_format = value
          "--col" => opts.col = value
          "--cols" => opts.cols = value
          "--n" => opts.n = parse_int_arg(value, "--n")
          _ => ()
        }
      }
      _ =>
        if arg.has_prefix("-") && arg != "-" && positional.length() > 0 {
          fail("unknown option \"" + arg + "\" (try --help)")
        } else {
          positional.push(arg)
        }
    }
    i = i + 1
  }
  if positional.length() == 0 {
    eprintln(usage())
    @env.exit(2)
  }
  opts.command = positional[0]
  // filter takes its keyword as the first positional argument.
  let mut rest_start = 1
  if opts.command == "filter" {
    if positional.length() < 2 {
      fail("filter needs a keyword, e.g. `tablekit filter 小明 in.csv`")
    }
    opts.keyword = positional[1]
    rest_start = 2
  }
  if positional.length() > rest_start + 1 {
    fail("too many arguments (try --help)")
  }
  if positional.length() == rest_start + 1 {
    opts.file = Some(positional[rest_start])
  }
  opts
}

///|
async fn read_input(opts : Options) -> String {
  match opts.file {
    None | Some("-") => @stdio.stdin.text.read_all()
    Some(path) =>
      try @fs.read_text(path) catch {
        _ => {
          fail("cannot read file \"" + path + "\"")
          ""
        }
      } noraise {
        content => content
      }
  }
}

///|
async fn write_output(opts : Options, content : String) -> Unit {
  match opts.output {
    None => @stdio.stdout.text.write(content)
    Some(path) =>
      try @fs.write_text(path, content) catch {
        _ => fail("cannot write file \"" + path + "\"")
      } noraise {
        _ => ()
      }
  }
}

///|
fn normalize_format(name : String) -> String {
  match @lib.lower_ascii(name.trim().to_owned()) {
    "csv" => "csv"
    "tsv" => "tsv"
    "md" | "markdown" => "markdown"
    "json" => "json"
    other => {
      fail("unknown format \"" + other + "\" (use csv, tsv, md or json)")
      ""
    }
  }
}

///|
fn parse_input(
  content : String,
  opts : Options,
) -> (Array[Array[String]], String) {
  let format = if opts.from_format.length() > 0 {
    normalize_format(opts.from_format)
  } else {
    @lib.sniff_format(content)
  }
  let rows = match format {
    "json" => @lib.parse_json_table(content)
    "markdown" => @lib.parse_markdown_table(content)
    "tsv" => @lib.parse_tsv(content)
    _ => @lib.parse_delimited(content, @lib.detect_delimiter(content))
  }
  (rows, format)
}

///|
fn render(
  rows : Array[Array[String]],
  format : String,
  header : Bool,
) -> String {
  match format {
    "json" => @lib.to_json(rows, header~)
    "markdown" => @lib.to_markdown_table(rows, align_numeric=true)
    "tsv" => @lib.to_tsv(rows)
    _ => @lib.to_csv(rows)
  }
}

///|
fn resolve_column(rows : Array[Array[String]], spec : String) -> Int32 {
  let trimmed = spec.trim().to_owned()
  let mut all_digits = trimmed.length() > 0
  for c in trimmed.iter() {
    if c < '0' || c > '9' {
      all_digits = false
    }
  }
  if all_digits {
    let index = parse_int_arg(trimmed, "--col") - 1
    if index < 0 || index >= @lib.table_width(rows) {
      fail("column " + trimmed + " is out of range")
    }
    index
  } else {
    match @lib.column_index(rows, trimmed) {
      Some(index) => index
      None => {
        fail("no column named \"" + trimmed + "\"")
        0
      }
    }
  }
}

///|
async fn main {
  let argv = @env.args()
  let args : Array[String] = []
  for i in 1..<argv.length() {
    args.push(argv[i])
  }
  let opts = parse_args(args)
  match opts.command {
    "convert"
    | "clean"
    | "dedupe"
    | "transpose"
    | "sort"
    | "filter"
    | "select"
    | "head"
    | "tail"
    | "stats"
    | "check" => ()
    other => {
      eprintln("tablekit: error: unknown command \"" + other + "\"")
      eprintln(usage())
      @env.exit(2)
    }
  }
  let content = read_input(opts)
  let (rows, input_format) = parse_input(content, opts)
  if rows.length() == 0 {
    fail("no table found in input (expected CSV, TSV, Markdown or JSON)")
  }
  let header = !opts.no_header
  let output_format = if opts.to_format.length() > 0 {
    normalize_format(opts.to_format)
  } else {
    input_format
  }
  match opts.command {
    "convert" => {
      if opts.to_format.length() == 0 {
        fail("convert needs --to csv, --to tsv, --to md or --to json")
      }
      write_output(opts, render(rows, output_format, header))
    }
    "clean" =>
      write_output(opts, render(@lib.clean_table(rows), output_format, header))
    "dedupe" =>
      write_output(
        opts,
        render(@lib.dedupe_rows(rows, header~), output_format, header),
      )
    "transpose" =>
      write_output(opts, render(@lib.transpose(rows), output_format, header))
    "sort" => {
      if opts.col.length() == 0 {
        fail("sort needs --col <name|1-based index>")
      }
      let col = resolve_column(rows, opts.col)
      write_output(
        opts,
        render(
          @lib.sort_by_column(
            rows,
            col,
            numeric=opts.numeric,
            descending=opts.descending,
            header~,
          ),
          output_format,
          header,
        ),
      )
    }
    "filter" =>
      write_output(
        opts,
        render(
          @lib.filter_contains(rows, opts.keyword, header~),
          output_format,
          header,
        ),
      )
    "select" => {
      if opts.cols.length() == 0 {
        fail("select needs --cols a,b,c")
      }
      let indices : Array[Int32] = []
      for part in opts.cols.split(",") {
        indices.push(resolve_column(rows, part.to_owned()))
      }
      write_output(
        opts,
        render(@lib.select_columns(rows, indices), output_format, header),
      )
    }
    "head" =>
      write_output(
        opts,
        render(@lib.head_rows(rows, opts.n, header~), output_format, header),
      )
    "tail" =>
      write_output(
        opts,
        render(@lib.tail_rows(rows, opts.n, header~), output_format, header),
      )
    "stats" => write_output(opts, @lib.stats_report(rows, header~) + "\n")
    "check" => {
      let issues = @lib.validate_table(rows, header~)
      let mut report = @lib.stats_report(rows, header~) + "\n"
      if issues.length() == 0 {
        report = report + "check: ok, no problems found\n"
      } else {
        for issue in issues {
          report = report + "problem: " + issue + "\n"
        }
      }
      write_output(opts, report)
      if issues.length() > 0 {
        @env.exit(1)
      }
    }
    _ => ()
  }
}
