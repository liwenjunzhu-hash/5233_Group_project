\name{merge_trace}
\alias{merge_trace}
\title{Merge multiple data sources and trace missing output cells}
\description{
Joins two or more named data frames by shared keys, preserves source variables
in separate output columns, and classifies missing non-key output cells by
their origin in the merge workflow.
}
\usage{
merge_trace(datasets, by, join = c("full", "left", "inner"),
  schema = NULL, relationship = "one-to-one")
}
\arguments{
  \item{datasets}{A named list of at least two data frames. Source names must
  be distinct and nonempty. Each data frame must have unique column names,
  and contain all keys. Every column must
  be a one-dimensional atomic vector; list, matrix, and raw columns are
  unsupported.}
  \item{by}{A nonempty character vector of shared key column names, for
  example \code{c("id", "year")}. Keys must be nonmissing. Corresponding
  key types must be compatible.}
  \item{join}{Join strategy. \code{"full"} retains the union of input keys;
  \code{"left"} retains keys in the first source; \code{"inner"} retains
  keys present in every source.}
  \item{schema}{\code{NULL}, or a named list mapping a subset of source names
  to character vectors of expected non-key variable names. Missing expected
  variables cause an error. Existing variables are always retained; this argument
  does not select or drop columns.}
  \item{relationship}{A character value applied to every sequential join, or
  a vector with one value for each join (\code{length(datasets) - 1}). Choices
  are \code{"one-to-one"} (both sides have unique keys), \code{"one-to-many"}
  (left keys are unique), \code{"many-to-one"} (right keys are unique), and
  \code{"many-to-many"} (neither side must have unique keys). The default is
  \code{"one-to-one"}. The left side is the accumulated result; the right
  side is the next source in list order.}
}
\details{
Every non-key variable receives an output name formed as
\code{source__variable}. Source values are not coalesced across tables.
Output rows are sorted by the key columns. Input data frames are not modified.

Each missing output cell receives exactly one reason, in this precedence order:
\describe{
  \item{\code{unmatched_record}}{The variable exists, but the source has no
  record for this output key.}
  \item{\code{original_na}}{The source record exists and its value was already
  missing, as determined by \code{is.na()}.}
}
\code{NaN} is included in existing missingness. Literal strings such as
\code{"NA"}, empty strings, and values such as \code{-99} are not recoded.
The reasons describe data-processing origins, not participant dropout or
statistical missingness mechanisms.

Missing keys cause an error. Key uniqueness is enforced according to
\code{relationship}, across the whole left and right sides before each join,
including unmatched keys. For a permitted repeated key, every matching
combination is returned: two left rows and three right rows produce six rows.
This does not infer which repeated records belong together. Include a shared
visit identifier in \code{by} when it identifies the intended match.

The relationships are checked in list order. After a one-to-many join, the
accumulated left side may have repeated keys, so a later one-to-one or
one-to-many join can fail even if each original source was otherwise suitable.
Specify the relationship at each step explicitly when needed.

Factor keys are converted to character. Integer and double keys are compatible;
numeric and character keys are not silently coerced. Date keys retain their
class. POSIXct keys are normalized to UTC and matched by their actual instant.
Non-key factor and Date columns retain their classes. Derived output column
names must not collide.

The following key names are reserved for reporting: \code{source},
\code{variable}, \code{output_column}, \code{reason}, \code{present},
\code{n_cells}, \code{n_observed}, \code{original_na},
\code{unmatched_record}, \code{n_missing},
\code{pct_missing}, \code{output_row}, \code{source_row}, \code{n_output},
\code{n_largest_input}, and \code{n_extra_rows}.

An expected visit absent from all sources is not automatically created.
Records removed by a join appear in diagnostics, not in the missing-cell report.
Missingness totals count output cells. If a source row is used three times,
an original missing value in that row contributes three missing output cells.
}
\value{
An object of class \code{merge_trace_result}, with components:
\describe{
  \item{data}{The joined data frame with keys and source-prefixed variables.}
  \item{missing}{One row per missing non-key output cell, containing the key
  columns and \code{source}, \code{variable}, \code{output_column}, and
  \code{reason}, \code{output_row}, and \code{source_row}.}
  \item{excluded}{Original rows absent from the output, with keys, source, and
    original row number.}
  \item{coverage}{For each output row and source, the keys, a logical
  \code{present} flag, \code{output_row}, and \code{source_row}.}
  \item{row_map}{For every output-row/source combination, the keys,
  \code{output_row}, \code{source}, and \code{source_row}. Row numbers are
  one-based positions in the output and original input, respectively.
  \code{source_row} is \code{NA} when no source record exists. Independently
  sorting the output does not update these row references.}
  \item{diagnostics}{One row per source with \code{n_input},
  \code{n_matched} (distinct input records retained in the output),
  \code{n_unmatched_input} (input records excluded from the output), and
  \code{n_output_without_record} (output rows absent from this source),
  \code{n_output_rows} (output rows containing a record from this source,
  including repeated uses), \code{n_duplicate_keys} (original key groups
  with more than one row), \code{n_duplicate_rows} (original rows beyond the
  first in each key group), and \code{n_repeated_uses}
  (\code{n_output_rows - n_matched}). Here \code{n_matched} does not mean
  matched in every source.}
  \item{join_report}{One row per sequential join with \code{step},
  \code{left_sources}, \code{right_source}, \code{relationship},
  \code{n_left}, \code{n_right}, \code{n_output},
  \code{n_duplicate_keys_left}, and \code{n_duplicate_keys_right}.
  Duplicate counts describe key groups with more than one row on each side.}
  \item{expansion}{Keys whose final output count \code{n_output} exceeds
  \code{n_largest_input}, the largest original row count for that key in any
  single source. \code{n_extra_rows} is the difference. A two-by-three match
  has six output rows and three extra rows. A one-to-many join can increase
  the left-side row count without appearing in this report; consult
  \code{join_report} for the before/after counts at every step.}
  \item{schema}{A source-variable table containing \code{source},
  \code{variable}, \code{output_column}, and \code{present_in_input}.}
  \item{na_mechanism}{Missingness evidence from the original rows of each
  source. \code{summary} gives one row per source with interpretations for
  MCAR, MAR, and MNAR. \code{tests} is a named list giving the variable with
  missingness, its fully observed non-key predictor, test method, sample
  size, and raw and Holm-adjusted p-values. Tests assume independent rows.
  A significant association at \code{alpha = 0.05} is evidence against
  MCAR. It is consistent with MAR, and MNAR remains possible. The screen
  does not distinguish MAR from MNAR.}
  \item{by}{The key column names.}
  \item{join}{The selected join strategy.}
  \item{sources}{The source names.}
  \item{relationship}{The relationship used at each sequential join.}
}
}
\examples{
scores <- data.frame(id = c(1L, 2L), year = 2025L, score = c(80, NA))
visits <- data.frame(id = c(1L, 3L), year = 2025L, visits = c(4L, 2L))

result <- merge_trace(
  list(scores = scores, visits = visits),
  by = c("id", "year"),
  schema = list(visits = "visits")
)
result$data
trace_missing(result)
summarize_merge(result, by_time = "year")
result$coverage
result$diagnostics

# Explicitly allow all combinations for a repeated key.
exams <- data.frame(id = c(1L, 1L), score = c(80, NA))
visits <- data.frame(id = c(1L, 1L, 1L), visit = c("A", "B", "C"))
repeated <- merge_trace(
  list(exams = exams, visits = visits),
  by = "id", relationship = "many-to-many"
)
repeated$data
repeated$expansion
repeated$row_map
}
\seealso{\code{\link{trace_missing}}, \code{\link{summarize_merge}}}
