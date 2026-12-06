# mergeTrace

**Merge multiple tables and show where missing values come from.**

`mergeTrace` joins a named list of data frames using shared keys, such as `id` and `year` for longitudinal data. The package uses base R and requires no external packages or AI services.

## Install

Choose the supplied `mergeTrace_0.2.17.tar.gz`:

```r
install.packages(file.choose(), repos = NULL, type = "source")
library(mergeTrace)
```

This project is not published on CRAN. Calling `install.packages("mergeTrace")` without the local archive will not install it.

## Run the complete demo from the project folder

Open the `mergeTrace` folder as the R working directory, restart R, and run all lines of `inst/examples/demo.R`. The demo installs this local project into a temporary library, loads its bundled data, and writes the PDF. No separate installation command is needed. Restart R before rerunning if the package is already loaded. The report replaces any `missingness-report.pdf` in the working directory.

## Merge your data and generate a PDF

Pass your data frames and join keys to `merge_trace_report()`:

```r
result <- merge_trace_report(
  list(scores = scores, attendance = attendance, survey = survey),
  by = c("student_id", "year"),
  by_time = "year"
)
```

The function writes `missingness-report.pdf` in your current R working directory,
prints its full path, and returns the merge result invisibly. Use `file` to
choose a different path. An existing PDF at the same path is replaced.
Omit `by_time` if you want one overall bar per variable.

## Simple longitudinal example

```r
scores <- data.frame(
  id = c(101L, 102L, 101L),
  year = c(2025L, 2025L, 2026L),
  score = c(80, NA, 88)
)
attendance <- data.frame(
  id = c(101L, 103L, 101L),
  year = c(2025L, 2025L, 2026L),
  attendance = c(10, 8, 9)
)
survey <- data.frame(
  id = c(101L, 102L, 101L),
  year = c(2025L, 2025L, 2026L),
  satisfaction = c(4, 5, NA)
)

result <- merge_trace(
  list(scores = scores, attendance = attendance, survey = survey),
  by = c("id", "year"),
  join = "full",
  schema = list(survey = "satisfaction")
)

print(result)
na_table(result)
```

The full join retains all observed student-year combinations. Source prefixes keep variables from different tables separate. `schema` validates expected variables before merging; missing expected variables cause an error. Existing variables are retained automatically.

`print(result)` displays merge counts and an exploratory association screen on original source rows. The screen assumes independent rows, so repeated observations may violate its assumptions. It cannot distinguish MAR from MNAR or prove that data are MCAR. See `result$na_mechanism$tests` for individual results.

`na_table(result)` returns one row per missing output cell with `id`, `year`, `source`, `variable`, and a readable `reason`:

| Summary label | NA table reason | Count in this example |
|---|---|---:|
| `original_na` | Already NA in source | 2 |
| `unmatched_record` | No matching source record | 3 |

For example, student 102's 2025 score was already missing. Student 103 has no 2025 score record.

Each missing cell receives exactly one reason, with priority **unmatched record, original missing value**. These labels describe the available data; they do not infer dropout, nonresponse, or MCAR/MAR/MNAR mechanisms.

The NA table follows merged row order, then source and variable. If output keys repeat, it adds `output_row` first so each cell can be located in `result$data`. If no measurements are missing, it returns an empty table with the same applicable columns.

## Allow repeated keys explicitly

Set `relationship` to describe the permitted key multiplicity at each join:

| Value | Required uniqueness | Typical use |
|---|---|---|
| `"one-to-one"` (default) | Both sides | One score and one survey per student-year |
| `"one-to-many"` | Left side | Student details joined to multiple exams |
| `"many-to-one"` | Right side | Multiple exams joined to student details |
| `"many-to-many"` | Neither side | All combinations of repeated records |

Uniqueness is checked across each whole side, including keys that will not match or survive the selected join. An incompatible relationship produces an error; records are never silently dropped to make keys unique.

```r
exams <- data.frame(
  id = c(1, 1), year = c(2025, 2025), score = c(80, NA)
)
visits <- data.frame(
  id = c(1, 1, 1), year = c(2025, 2025, 2025), visit = c("A", "B", "C")
)

repeated <- merge_trace(
  list(exams = exams, visits = visits),
  by = c("id", "year"),
  relationship = "many-to-many"
)

print(repeated)
na_table(repeated)
```

This returns all six combinations. It does not decide which exam belongs to which visit. When records have a real shared visit identifier, including it in `by` usually expresses the intended match more accurately.

**For three or more sources**, joins follow list order. The left side is the accumulated result; the right side is the next source. One relationship value applies to every step. Alternatively, provide one value per step:

```r
students <- data.frame(id = 1, year = 2025, group = "A")
details <- data.frame(id = 1, year = 2025, school = "North")

three_sources <- merge_trace(
  list(students = students, exams = exams, details = details),
  by = c("id", "year"),
  relationship = c("one-to-many", "many-to-one")
)

```

Here the first join creates two exam rows. The second join allows those repeated left-side keys because `details` has one row per key.

## Optional detailed reports

These reports are available when requested; they are not printed by the default workflow. `trace_missing()` keeps detailed missing-cell provenance and filters, while `summarize_merge()` provides counts by source, variable, and optional time keys.

`merge_trace()` returns a `merge_trace_result` with these components:

| Component | Contents |
|---|---|
| `data` | Joined data, sorted by keys; only keys and `source__variable` columns. |
| `missing` | One row per missing output cell, with keys, source, variable, output column, reason, `output_row`, and `source_row`. |
| `excluded` | Original rows absent from the output, with keys, source, and original row number. |
| `coverage` | One row per output row and source, with keys, `present`, `output_row`, and `source_row`. |
| `row_map` | Keys, `output_row`, source, and `source_row` for every output-row/source combination. |
| `diagnostics` | Input, usage, missing-record, and duplicate-key counts for each source. |
| `join_report` | Relationship, left/right/output row counts, and duplicate-key group counts on each side of every sequential join. |
| `expansion` | Final keys whose output count exceeds the largest original input count for that key. |
| `schema` | Source-variable mapping and whether the variable existed in its source. |
| `by`, `join`, `sources`, `relationship` | Keys, join type, source order, and the relationship used at each step. |

`output_row` is the one-based row position in `result$data`. `source_row` is the one-based position in the original input table, or `NA` when that source has no matching row. These positions let you distinguish repeated keys. Keep the original row order when using the maps; independently sorting `data` does not update its reports.

Diagnostics have these meanings:

| Column | Meaning |
|---|---|
| `n_input` | Original source rows. |
| `n_matched` | Distinct source rows represented in the output. |
| `n_unmatched_input` | Source rows excluded from the output: `n_input - n_matched`. |
| `n_output_without_record` | Output rows with no record from this source. |
| `n_output_rows` | Output rows that contain a record from this source, including repeated uses. |
| `n_duplicate_keys` | Original key groups with more than one row. |
| `n_duplicate_rows` | Original rows beyond the first row in each key group. |
| `n_repeated_uses` | Extra uses of source rows: `n_output_rows - n_matched`. |

`n_matched` does not mean that a record occurs in every source. Full joins retain all original rows; use `coverage` to check which sources are present together.

In `expansion`, `n_output` counts final rows for a key, `n_largest_input` is the largest count for that key in any single original source, and `n_extra_rows` is their difference. Thus a 2-by-3 match reports 6 output rows and 3 extra rows. A one-to-many match can increase the left-side row count without appearing here; `join_report` shows the before/after counts at every step.

`summarize_merge()` counts **output cells**, not unique people or original records. The two reason counts sum to `n_missing`; `n_observed + n_missing` equals `n_cells`. `pct_missing` is 0–100, or `NA` for zero cells. A source `NA` repeated three times by a join contributes three `original_na` cells. Use `source` and `source_row` to identify the original record. Excluded input rows appear in diagnostics, not missing-cell totals.

## Input rules and scope

- Supply at least two named data frames with distinct, nonempty source names, unique column names, and all shared key columns. Source frames are not modified.
- `full` retains all observed keys, `left` retains keys from the first source, and `inner` retains keys present in every source. Repeated matching rows create all combinations permitted by `relationship`.
- Keys cannot contain missing values. Integer and double keys are compatible; factor keys become character. Numeric and character keys are not silently combined. Preserve identifiers such as `"001"` as character.
- Date keys retain their class. POSIXct keys are normalized to UTC and match exact instants. There is no fuzzy or nearest-date matching.
- Columns must be one-dimensional atomic vectors. List, matrix, and raw columns are unsupported. Non-key factor and Date columns retain their classes. Derived output names must not collide.
- Existing missingness uses `is.na()`, including `NaN`. Strings `"NA"`, empty strings, and `-99` are not recoded.
- Source variables remain separate; values are not coalesced, imputed, or harmonized. The package does not read files or rename keys.
- Longitudinal data need not be balanced. A person can have different numbers of visits, but visits absent from every source are not generated automatically.
- Names reserved for report fields cannot be keys; see `?merge_trace` for the complete list.

## Examples and project files

The bundled demo uses three synthetic datasets (784 scores, 790 attendance and 622 survey records). The full join produces 810 rows and 598 missing output cells: 130 original and 468 unmatched. Running `demo.R` automatically writes `missingness-report.pdf` to the current R working directory (`getwd()`) and prints the saved path. The PDF includes a stacked missingness bar chart by variable and year.
```r
source(system.file("examples", "demo.R", package = "mergeTrace"))
source(system.file("examples", "relationships.R", package = "mergeTrace"))

?merge_trace
?na_table
?trace_missing
?summarize_merge
```

`R/` contains the implementation, `man/` the help files, `tests/` regression checks, and `inst/examples/` runnable demonstrations.

From the source folder's parent directory:

```sh
R CMD build mergeTrace
R CMD check --no-manual mergeTrace_0.2.17.tar.gz
```

This course project combines established joins with explicit missing-cell and row provenance; it does not claim to invent joins or record linkage. Add the repository URL once the repository is created. The project uses the MIT license.

## Compare joins and plot missingness

```r
source(system.file("examples", "compare_joins.R", package = "mergeTrace"))
```

This example uses the same three tables for both joins. The full join retains
five student-year combinations and the left join retains the three combinations
in the scores table. Excluded input counts remain available in diagnostics.

The figure uses base R graphics. Each bar shows the percentage of output
cells missing for one source variable in one year, split by missingness reason.
With Rscript, open a graphics device such as `png()` before sourcing the example
and close it with `dev.off()` to save the plot to a chosen path.

## Reproduce from a clean session

Use R 4.1.0 or newer. First install the supplied source archive with the Install command above, then restart R and run the complete example with `source(system.file("examples", "demo.R", package = "mergeTrace"))`. The example loads the package and its data itself. Running only selected lines can leave required objects or functions undefined; install this exact new version if an older copy is already installed. The PDF is written to `getwd()` and replaces a file of the same name.

To verify installation and results without changing your normal R library, extract the source archive, open a terminal in the extracted `mergeTrace` directory, and run:

```sh
Rscript inst/reproducibility/check.R
```

This installs the local source into a temporary library and verifies the bundled data, expected counts, and PDF creation. It requires no network or third-party packages. PDF appearance may vary with operating system and fonts.
