# mergeTrace 0.2.17

- Add merge_trace_report() to merge user-supplied data and export a PDF in one call.

# mergeTrace 0.2.16

- Use plain-language missingness definitions in the PDF footer.

# mergeTrace 0.2.15

- Condense missingness definitions into the first-page PDF footer.

# mergeTrace 0.2.14

- Add PDF footnotes and methods notes explaining missingness mechanisms and the screening tests.

# mergeTrace 0.2.13

- Use colons after the field labels in the PDF merge summary.

# mergeTrace 0.2.12

- Add a missingness provenance bar chart to the PDF. The demo groups it by year.

# mergeTrace 0.2.11

- The main demo now writes a PDF report for the full join and prints the saved path.

# mergeTrace 0.2.3

- Remove the standalone unmatched-input query function.
- Reject missing expected variables before merging; remove the absent-column missingness category.
- Fix the example missingness plot to a 0–100% axis with percentage-only labels.

# mergeTrace 0.2.2

- Add a standalone excluded-input query (removed in 0.2.3).
- Add a full-versus-left example with a missing-value provenance plot.

# mergeTrace 0.2.1

- Restored the original compact `print(result)` summary.
- Added `na_table(result)` for a simple table of missing cells and their origins.
- Examples now display only the summary and the NA table.
- Merge behavior, detailed reports, and relationship support are unchanged.

# mergeTrace 0.2.0

- Added an explicit `relationship` argument for one-to-one, one-to-many,
  many-to-one, and many-to-many joins. The default remains one-to-one.
- Multiple sources can use a different relationship at each sequential step.
- Added `$row_map` to trace output rows to original input row numbers.
- Added `$join_report` for before/after row counts at each join step and
  `$expansion` for keys with more output rows than the largest original input
  count for that key.
- Added duplicate-key and repeated-row-use counts to `$diagnostics`.
  Existing `n_matched` counts distinct original rows retained in the output.
- Simplified the console summary and added an example of a 2-by-3 match.
- Documentation and examples are entirely in English.

## Compatibility

The original exported functions, full/left/inner joins, schema behavior, and
three missing-value reasons remain available. Existing valid one-to-one calls
produce the same data and missing-value totals. No external R packages are
required. Missing keys and approximate matching remain unsupported.

`$missing` and `$coverage` now also include `output_row` and `source_row`.
These additions identify records when keys repeat. Code that relies on fixed
report column positions should select columns by name. `$data` still contains
only keys and source-prefixed measurement columns.

Five additional key names are reserved for reports: `output_row`, `source_row`,
`n_output`, `n_largest_input`, and `n_extra_rows`.
