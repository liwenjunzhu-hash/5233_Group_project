\name{mergeTrace-package}
\alias{mergeTrace}
\alias{mergeTrace-package}
\alias{print.merge_trace_result}
\docType{package}
\title{Merge Multiple Sources with Missing-Value Provenance}
\description{
A base R workflow for joining multiple longitudinal data sources and tracing
missing output values to existing missing values or unmatched records. Supports declared one-to-one,
one-to-many, many-to-one, and many-to-many relationships, with original-row
provenance and reports on row expansion.
}
\details{
Use \code{\link{merge_trace}} to create a result, \code{print(result)} for a
compact overview, and \code{\link{na_table}} for a simple table showing where
each missing output cell comes from. The print method shows only join details,
output dimensions, the two missing-value counts, and an access hint.

Detailed reports remain available through \code{\link{trace_missing}},
\code{\link{summarize_merge}}, and components of the returned result.

The default relationship requires unique keys on both sides of each join.
Other relationships explicitly permit repeated keys and return all matching
combinations. Keys must remain nonmissing. Joins follow the source list order;
relationships refer to the accumulated left side and the incoming right side.
All source variables are retained in distinct source-prefixed columns.
\code{row_map} records original input row numbers; \code{join_report} and
\code{expansion} explain row-count changes. Missingness summaries count output
cells, including repeated uses of an original missing value. It does not infer
statistical missingness mechanisms, participant dropout, or unobserved visits.
}
\seealso{\code{\link{merge_trace}}, \code{\link{na_table}},
\code{\link{trace_missing}}, \code{\link{summarize_merge}}}
\keyword{package}
