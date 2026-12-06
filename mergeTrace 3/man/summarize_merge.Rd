\name{summarize_merge}
\alias{summarize_merge}
\title{Summarize missingness origins by source, variable, and time}
\description{
Counts observed and missing non-key output cells in a merged result, separating
missingness origins. Optionally groups counts by one or more time keys.
}
\usage{
summarize_merge(x, by_time = NULL)
}
\arguments{
  \item{x}{An object returned by \code{\link{merge_trace}}.}
  \item{by_time}{\code{NULL} to aggregate all output rows, or a character
  vector of key columns by which to group, for example \code{"year"}.
  Every selected column must belong to \code{x$by}.}
}
\details{
Counts refer to output cells, not source records or participants. Keys are
excluded. Each missing cell has exactly one primary reason, so the counts of
\code{original_na} and \code{unmatched_record}
sum to \code{n_missing}; \code{n_observed + n_missing} equals \code{n_cells}.
If a repeated-key join uses one source row three times, an original missing
value in that row contributes three \code{original_na} output cells. Use
\code{x$row_map} or the \code{source_row} references in
\code{\link{trace_missing}} to identify the original records.

If the merge output is empty, each source-variable combination is represented
with zero counts and \code{NA} for \code{pct_missing}. When grouping by time,
the empty-result time fields contain typed missing values; these are summary
placeholders, not inferred visits.

Rows excluded by an inner or left join are not counted as missing output cells.
Use \code{x$diagnostics} to inspect excluded input records and
\code{x$coverage} for source presence at each output row.
}
\value{
A data frame with \code{source}, \code{variable}, \code{output_column},
the requested time-key columns, and:
\describe{
  \item{n_cells}{Number of non-key output cells in the group.}
  \item{n_observed}{Number of nonmissing cells.}
  \item{original_na}{Number missing in matched source records.}
  \item{unmatched_record}{Number missing because the source has no record.}
  \item{n_missing}{Total missing cells.}
  \item{pct_missing}{\code{100 * n_missing / n_cells}, or \code{NA} when
  there are no cells.}
}
}
\examples{
a <- data.frame(id = c(1L, 1L), year = c(2025L, 2026L), score = c(80, NA))
b <- data.frame(id = c(1L, 2L), year = c(2025L, 2026L), visits = c(4L, 2L))
x <- merge_trace(list(scores = a, visits = b), by = c("id", "year"))

summarize_merge(x)
summarize_merge(x, by_time = "year")
}
\seealso{\code{\link{merge_trace}}, \code{\link{trace_missing}}}
