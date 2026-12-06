\name{na_table}
\alias{na_table}
\title{Show a Simple Table of Missing Output Cells}
\usage{
na_table(x)
}
\arguments{
\item{x}{A \code{merge_trace_result} returned by \code{\link{merge_trace}}.}
}
\description{
Return one row for each missing measurement cell, identifying its key values,
source, variable, and reason in plain language.
}
\details{
Reasons use the following labels:
\describe{
\item{Already NA in source}{The source row and column exist, but the value
was already missing (\code{original_na}).}
\item{No matching source record}{The source column exists, but no source
row matches the output key (\code{unmatched_record}).}
}
An unmatched record takes priority over an original missing value. Each missing output cell appears once.

Rows are ordered by their position in the merged data, then by source and
variable. If the merged data contain duplicate key combinations, an
\code{output_row} column is included first. It gives the one-based row position
in \code{x$data}, so repeated keys remain distinguishable. It is omitted when
all output key combinations are unique.

An original missing value used in several output rows appears once per output
cell. The table does not infer the real-world reason a value was missing.
Use \code{\link{trace_missing}} for detailed provenance and reason filters.
}
\value{
A plain data frame containing the key columns, \code{source}, \code{variable},
and \code{reason}, with \code{output_row} prepended when output keys repeat.
When no output measurements are missing, the result has zero rows and the
same columns that would apply to that merged result.
}
\examples{
scores <- data.frame(id = c(1, 2), score = c(80, NA))
survey <- data.frame(id = 1, satisfaction = 4)
result <- merge_trace(
  list(scores = scores, survey = survey),
  by = "id",
  schema = list(survey = "satisfaction")
)
print(result)
na_table(result)
}
\seealso{\code{\link{merge_trace}}, \code{\link{trace_missing}},
\code{\link{summarize_merge}}}
