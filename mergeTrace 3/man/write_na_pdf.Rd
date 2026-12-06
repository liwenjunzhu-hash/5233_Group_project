\name{write_na_pdf}
\alias{write_na_pdf}
\title{Export Missingness Evidence as a PDF}
\usage{
write_na_pdf(x, file = "missingness-report.pdf", by_time = NULL)
}
\arguments{
  \item{x}{A current \code{merge_trace_result} from \code{merge_trace()}.}
  \item{file}{Path where the PDF will be written.}
  \item{by_time}{Optional join keys used to group the chart.}
}
\description{
Writes a PDF with a merge summary, missing-cell counts by provenance,
a section for each original dataset, and a stacked bar chart of missing
output cells by variable. Each bar uses all merged cells for that variable
and optional group as its denominator.
}
\value{The output file path, invisibly.}
\seealso{\code{\link{merge_trace}}}
