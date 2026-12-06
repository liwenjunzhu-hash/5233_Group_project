# From the extracted package root: Rscript inst/reproducibility/check.R
if (getRversion() < "4.1.0") stop("R 4.1.0 or later is required.")
if (!file.exists("DESCRIPTION") || !dir.exists("R")) stop("Run from the mergeTrace package folder.")
lib <- tempfile("mergeTrace-lib-")
dir.create(lib)
status <- system2(file.path(R.home("bin"), "R"),
                  c("CMD", "INSTALL", "-l", shQuote(lib), shQuote(normalizePath("."))))
if (status != 0L) stop("Installation failed.")
.libPaths(c(lib, .libPaths()))
work <- tempfile("mergeTrace-demo-")
dir.create(work)
old <- setwd(work)
source(system.file("examples", "demo.R", package = "mergeTrace"), local = TRUE)
stopifnot(nrow(result$data) == 810L, nrow(result$missing) == 598L,
          sum(result$missing$reason == "original_na") == 130L,
          sum(result$missing$reason == "unmatched_record") == 468L,
          file.exists("missingness-report.pdf"), file.info("missingness-report.pdf")$size > 0L,
          identical(readChar("missingness-report.pdf", 5L, useBytes = TRUE), "%PDF-"))
setwd(old)
unlink(c(lib, work), recursive = TRUE)
cat("Reproducibility check passed. ", R.version.string, "\n", sep = "")
