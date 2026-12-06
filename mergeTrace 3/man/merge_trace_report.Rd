\name{merge_trace_report}
\alias{merge_trace_report}
\title{Merge Data and Generate a Missingness PDF}
\usage{
merge_trace_report(datasets, by, file = "missingness-report.pdf",
                   by_time = NULL, join = c("full", "left", "inner"),
                   schema = NULL, relationship = "one-to-one")
}
\arguments{
  \item{datasets, by, join, schema, relationship}{Arguments passed to
  \code{\link{merge_trace}}.}
  \item{file}{Output PDF path. The default writes to the current working directory.
  An existing PDF at the same path is replaced.}
  \item{by_time}{Optional join keys used to group the chart.}
}
\description{
Merges the supplied data frames, writes a missingness report, and prints
the absolute output path.
}
\value{A \code{merge_trace_result}, invisibly.}
\seealso{\code{\link{merge_trace}}, \code{\link{write_na_pdf}}}
