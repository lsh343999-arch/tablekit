# Changelog

## 0.1.0 (2026-12-31)

- First release. A zero-dependency MoonBit table toolkit:
  - Delimited text: RFC 4180 CSV/TSV/custom-delimiter parsing
    (quoted commas, quotes and newlines, BOM stripping, CRLF,
    blank-line skipping) and rendering that quotes only fields
    that need it; delimiter detection including European
    semicolon CSV.
  - Format sniffing (`sniff_format`/`parse_any`) across CSV, TSV,
    Markdown tables and JSON.
  - Markdown tables: parse (separator/alignment rows, `\|`
    escapes, `<br>` newlines, prose around the table ignored)
    and render with optional right-alignment of numeric columns.
  - JSON both ways: rows to an array of objects with type
    inference (null/boolean/number), duplicate/empty header
    renaming; a hand-written JSON parser back to rows (union of
    object keys, `\uXXXX` and surrogate-pair decoding, nested
    values kept as compact JSON).
  - Shaping: `clean_table`, `dedupe_rows`, `transpose`,
    `select_columns`/`drop_columns`/`column_index`, stable
    `sort_by_column` (numeric-aware, empties sink last),
    `filter_contains`, `head_rows`/`tail_rows`,
    `add_row_numbers`.
  - Numbers and statistics: human number parsing (thousands
    separators, percent, currency symbols, accounting
    parentheses), cell-type inference, per-column statistics,
    a human-readable stats report, table validation
    (ragged rows, empty/duplicate headers) and deterministic
    number formatting.
- Command-line tool `cmd/tablekit`: `convert`, `clean`, `dedupe`,
  `transpose`, `sort`, `filter`, `select`, `head`, `tail`,
  `stats` and `check` subcommands reading a file or stdin,
  writing to stdout or `-o <file>`, with `--help`, clear error
  messages and exit codes (0 ok, 1 check found problems,
  2 usage/input error).
- Browser playground (`web/index.html`): paste CSV/TSV/Markdown/
  JSON and convert/clean/dedupe/transpose/sort/stats/check in
  the page. The logic is the real library compiled to JavaScript
  (`cmd/web` + `scripts/build-web.sh`), not a JS reimplementation.
- Runnable demo (`moon run cmd/main`), examples, 64 tests,
  MIT license.
