# Run all lines from the project folder in a fresh R session.
# Install this source into a temporary library so this example uses its own
# bundled data and does not depend on a previously installed version.
if (file.exists("DESCRIPTION") && dir.exists("R") && dir.exists("data")) {
  if ("mergeTrace" %in% loadedNamespaces()) {
    stop("Restart R before running this example so the current package version can be loaded.")
  }
  demo_library <- tempfile("mergeTrace-demo-library-")
  dir.create(demo_library)
  install_status <- system2(file.path(R.home("bin"), "R"),
                            c("CMD", "INSTALL", "-l", shQuote(demo_library),
                              shQuote(normalizePath("."))))
  if (install_status != 0L) stop("Could not install the local mergeTrace package.")
  .libPaths(c(demo_library, .libPaths()))
} else if (!requireNamespace("mergeTrace", quietly = TRUE)) {
  stop("Open the mergeTrace project folder as the working directory, then run the entire demo again.")
}
library(mergeTrace)

data(
  list = c("simulated_scores", "simulated_attendance", "simulated_survey"),
  package = "mergeTrace"
)

datasets <- list(
  scores = simulated_scores,
  attendance = simulated_attendance,
  survey = simulated_survey
)

result <- merge_trace_report(
  datasets,
  by = c("student_id", "year"),
  join = "full",
  by_time = "year"
)

print(result)
