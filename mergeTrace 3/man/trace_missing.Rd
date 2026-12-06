\name{trace_missing}
\alias{trace_missing}
\title{Retrieve and filter missing-cell provenance}
\description{
Returns one row for each missing non-key output cell from a
\code{merge_trace_result}, optionally filtered by source and missingness reason.
}
\usage{
trace_missing(x, source = NULL, reason = NULL)
}
\arguments{
  \item{x}{An object returned by \code{\link{merge_trace}}.}
  \item{source}{\code{NULL} for all sources, or a character vector of source
  names to include.}
  \item{reason}{\code{NULL} for all reasons, or a character vector containing
  one or more of \code{"original_na"} or \code{"unmatched_record"}.}
}
\details{
When both filters are supplied, a row must satisfy both. All selected values
within an individual filter are included. Missing values in different output
variables are separate report rows even when their keys are identical.
Repeated source rows can produce repeated missing values in the output.
\code{output_row} identifies the corresponding row of \code{x$data};
\code{source_row} identifies the original input row, or is \code{NA} when
no source record exists. These references distinguish rows with identical keys.

The classification is mutually exclusive: an unmatched source record takes precedence
over a missing value in a matched record. See \code{\link{merge_trace}} for
the complete definitions. This function does not infer why the original value
was missing.
}
\value{
A data frame containing the merge key columns and \code{source},
\code{variable}, \code{output_column}, \code{reason}, \code{output_row},
and \code{source_row}. If there are no
matching missing cells, a zero-row data frame is returned.
}
\examples{
a <- data.frame(id = c(1L, 2L), year = 2025L, score = c(80, NA))
b <- data.frame(id = c(1L, 3L), year = 2025L, visits = c(4L, 2L))
x <- merge_trace(list(scores = a, visits = b), by = c("id", "year"))

trace_missing(x)
trace_missing(x, source = "scores")
trace_missing(x, reason = "unmatched_record")
trace_missing(x, source = "scores", reason = "original_na")
}
\seealso{\code{\link{merge_trace}}, \code{\link{summarize_merge}}}
