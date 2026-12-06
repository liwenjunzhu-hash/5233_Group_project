merge_trace_report <- function(datasets, by, file = "missingness-report.pdf",
                               by_time = NULL, join = c("full", "left", "inner"),
                               schema = NULL, relationship = "one-to-one") {
  result <- merge_trace(datasets, by = by, join = match.arg(join),
                        schema = schema, relationship = relationship)
  path <- write_na_pdf(result, file = file, by_time = by_time)
  message("PDF report saved to ", normalizePath(path, mustWork = TRUE))
  invisible(result)
}
