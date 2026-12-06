# Return missing-cell provenance; reason labels never replace actual NA values.
trace_missing <- function(x, source = NULL, reason = NULL) {
  .validate_result(x)
  if (!is.null(source) && (!is.character(source) || anyNA(source) ||
                          any(!source %in% x$sources))) {
    .trace_stop("`source` must contain source names from the merge result.")
  }
  if (!is.null(reason) && (!is.character(reason) || anyNA(reason) ||
                          any(!reason %in% .trace_reasons))) {
    .trace_stop("`reason` must contain original_na or unmatched_record.")
  }
  keep <- rep(TRUE, nrow(x$missing))
  if (!is.null(source)) keep <- keep & x$missing$source %in% source
  if (!is.null(reason)) keep <- keep & x$missing$reason %in% reason
  out <- x$missing[keep, , drop = FALSE]
  rownames(out) <- NULL
  out
}

# A readable view of the same missing cells; detailed provenance stays available.
na_table <- function(x) {
  missing <- trace_missing(x)
  columns <- c(x$by, "source", "variable")
  if (anyDuplicated(x$data[x$by])) columns <- c("output_row", columns)
  out <- missing[columns]
  labels <- c(
    original_na = "Already NA in source",
    unmatched_record = "No matching source record"
  )
  out$reason <- unname(labels[missing$reason])
  out <- out[order(missing$output_row, missing$source, missing$variable), , drop = FALSE]
  rownames(out) <- NULL
  out
}

# Counts always refer to output measurement cells (keys excluded).
summarize_merge <- function(x, by_time = NULL) {
  .validate_result(x)
  if (!is.null(by_time) &&
      (!.valid_names(by_time) || any(!by_time %in% x$by))) {
    .trace_stop("`by_time` must contain unique key names from `by`.")
  }
  if (!length(by_time)) by_time <- character()
  map <- x$schema
  out <- map[FALSE, c("source", "variable", "output_column"), drop = FALSE]
  for (key in by_time) out[[key]] <- x$data[[key]][FALSE]
  count_columns <- c("n_cells", "n_observed", .trace_reasons, "n_missing")
  for (column in count_columns) out[[column]] <- integer()
  out$pct_missing <- numeric()
  if (!nrow(map)) return(out)

  if (length(by_time) && nrow(x$data)) {
    groups <- unique(x$data[by_time])
  } else {
    # A placeholder group preserves zero counts when the merge has no rows.
    if (length(by_time)) {
      groups <- x$data[NA_integer_, by_time, drop = FALSE]
    } else {
      groups <- data.frame(.all = 1L)
    }
  }

  parts <- list()
  for (j in seq_len(nrow(map))) {
    spec <- map[j, , drop = FALSE]
    for (g in seq_len(nrow(groups))) {
      selected <- rep(TRUE, nrow(x$data))
      selected_missing <- x$missing$output_column == spec$output_column
      if (length(by_time) && nrow(x$data)) {
        for (key in by_time) {
          selected <- selected & x$data[[key]] == groups[[key]][[g]]
          selected_missing <- selected_missing &
            x$missing[[key]] == groups[[key]][[g]]
        }
      }
      reasons <- x$missing$reason[selected_missing]
      row <- spec[c("source", "variable", "output_column")]
      for (key in by_time) row[[key]] <- groups[[key]][g]
      row$n_cells <- sum(selected)
      row$n_observed <- sum(!is.na(x$data[[spec$output_column]][selected]))
      for (reason in .trace_reasons) row[[reason]] <- sum(reasons == reason)
      row$n_missing <- length(reasons)
      row$pct_missing <- if (row$n_cells == 0L) NA_real_ else
        100 * row$n_missing / row$n_cells
      parts[[length(parts) + 1L]] <- row
    }
  }
  out <- do.call(rbind, parts)
  rownames(out) <- NULL
  out
}

print.merge_trace_result <- function(x, ...) {
  cat("<merge_trace_result>\n")
  cat("Join:", x$join, "| Sources:", length(x$sources), "| Keys:",
      paste(x$by, collapse = ", "), "\n")
  cat("Output:", nrow(x$data), "rows,", nrow(x$schema), "measurement columns\n")
  cat("Missing output cells:", nrow(x$missing), "\n")
  for (reason in .trace_reasons) {
    cat(" ", reason, ": ", sum(x$missing$reason == reason), "\n", sep = "")
  }
  if (!is.null(x$na_mechanism)) {
    report <- x$na_mechanism$summary
    cat("Missingness evidence in original sources (Holm-adjusted, alpha = ",
        format(x$na_mechanism$alpha), ")\n", sep = "")
    for (i in seq_len(nrow(report))) {
      cat(" ", report$source[i], ": ", report$original_na[i], " original NAs, ",
          report$n_significant[i], "/", report$n_tests[i],
          " significant tests\n", sep = "")
      for (mechanism in c("MCAR", "MAR", "MNAR")) {
        cat("    ", mechanism, ": ", report[[mechanism]][i], "\n", sep = "")
      }
    }
    cat("Tests use fully observed non-key predictors and assume independent input rows.\n")
    cat("See $na_mechanism$tests for individual tests and adjusted p-values.\n")
  }
  cat("Use $data, trace_missing(), summarize_merge(), or $diagnostics.\n")
  invisible(x)
}
