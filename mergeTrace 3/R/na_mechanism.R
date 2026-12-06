# Screen original source rows for associations with fully observed measurements.
.na_mechanism <- function(data, by, source, alpha) {
  values <- data[setdiff(names(data), by)]
  missing <- lapply(values, is.na)
  counts <- vapply(missing, sum, integer(1))
  targets <- names(counts)[counts > 0L & counts < nrow(data)]
  predictors <- names(counts)[counts == 0L]
  tests <- data.frame(target = character(), predictor = character(),
                      method = character(), n = integer(), p_value = numeric())
  for (target in targets) {
    for (predictor in predictors) {
      value <- values[[predictor]]
      group <- missing[[target]]
      if (length(unique(value)) < 2L) next
      if (.key_kind(value) %in% c("numeric", "Date", "POSIXct")) {
        value <- as.numeric(value)
        if (any(!is.finite(value)) || min(table(group)) < 2L) next
        p <- stats::wilcox.test(value[group], value[!group], exact = FALSE)$p.value
        method <- "Wilcoxon rank-sum"
      } else if (is.factor(value) || is.character(value) || is.logical(value)) {
        tab <- table(group, as.character(value))
        if (ncol(tab) == 2L) {
          p <- stats::fisher.test(tab)$p.value
          method <- "Fisher exact"
        } else {
          fit <- suppressWarnings(stats::chisq.test(tab, correct = FALSE))
          if (any(fit$expected < 5)) next
          p <- fit$p.value
          method <- "Pearson chi-squared"
        }
      } else {
        next
      }
      if (!is.finite(p)) next
      tests[nrow(tests) + 1L, ] <- list(target, predictor, method, nrow(data), p)
    }
  }
  tests$p_adjusted <- stats::p.adjust(tests$p_value, method = "holm")
  n_significant <- sum(tests$p_adjusted <= alpha)
  mcar <- if (!sum(counts)) {
    "No original missing values to assess."
  } else if (!nrow(tests)) {
    "Insufficient data for the association screen."
  } else if (n_significant) {
    "Evidence against MCAR."
  } else {
    "MCAR not rejected by the association screen."
  }
  mar <- mnar <- "Not assessed."
  if (sum(counts)) {
    mar <- "Cannot distinguish MAR from MNAR with this screen."
    mnar <- mar
  }
  if (n_significant) {
    mar <- "Observed association is consistent with MAR."
    mnar <- "MNAR remains possible. Observed association cannot establish or rule it out."
  }
  list(summary = data.frame(
    source = source, original_na = sum(counts), n_tests = nrow(tests),
    n_significant = n_significant, MCAR = mcar, MAR = mar, MNAR = mnar
  ), tests = tests)
}
