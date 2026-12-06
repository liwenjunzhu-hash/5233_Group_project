# Merge row-index tables first, then retrieve values from their original sources.
# Presence is never inferred from a measurement being nonmissing.
merge_trace <- function(datasets, by, join = c("full", "left", "inner"),
                        schema = NULL, relationship = "one-to-one") {
  join <- match.arg(join)
  validated <- .validate_inputs(datasets, by, schema)
  datasets <- validated$datasets
  schema <- validated$schema
  sources <- names(datasets)
  relationships <- .validate_relationship(relationship, length(sources) - 1L)

  column_map <- data.frame(
    source = character(), variable = character(), output_column = character(),
    present_in_input = logical(), stringsAsFactors = FALSE
  )
  for (source in sources) {
    original <- setdiff(names(datasets[[source]]), by)
    variables <- original
    if (length(variables)) {
      column_map <- rbind(column_map, data.frame(
        source = rep(source, length(variables)), variable = variables,
        output_column = paste(source, variables, sep = "__"),
        present_in_input = variables %in% original,
        stringsAsFactors = FALSE
      ))
    }
  }
  if (anyDuplicated(c(by, column_map$output_column))) {
    .trace_stop("Generated source__variable column names are not unique or ",
                "collide with keys. Rename the affected source or variable.")
  }

  index <- .index_sources(datasets, by)
  joined_result <- .join_indices(index$tables, sources, join, relationships)
  joined <- joined_result$rows
  index_names <- index$row_names
  data <- index$catalog[joined$.mergeTrace_key, by, drop = FALSE]
  if (nrow(joined)) {
    # Within a key, order by original row numbers for reproducible combinations.
    ordering <- do.call(order, unname(c(data[by], joined[index_names])))
    joined <- joined[ordering, , drop = FALSE]
    data <- data[ordering, , drop = FALSE]
  }
  rownames(joined) <- NULL
  rownames(data) <- NULL

  missing <- data[FALSE, by, drop = FALSE]
  missing$source <- character()
  missing$variable <- character()
  missing$output_column <- character()
  missing$reason <- character()
  missing$output_row <- integer()
  missing$source_row <- integer()
  missing_parts <- list()

  for (j in seq_len(nrow(column_map))) {
    spec <- column_map[j, , drop = FALSE]
    i <- match(spec$source, sources)
    source_rows <- joined[[index_names[[i]]]]
    present <- !is.na(source_rows)

    values <- datasets[[i]][[spec$variable]][source_rows]
    reason <- rep(NA_character_, nrow(data))
    reason[!present] <- "unmatched_record"
    reason[present & is.na(values)] <- "original_na"
    data[[spec$output_column]] <- values
    missing_rows <- which(is.na(values))
    if (length(missing_rows)) {
      part <- data[missing_rows, by, drop = FALSE]
      part$source <- spec$source
      part$variable <- spec$variable
      part$output_column <- spec$output_column
      part$reason <- reason[missing_rows]
      part$output_row <- missing_rows
      part$source_row <- source_rows[missing_rows]
      missing_parts[[length(missing_parts) + 1L]] <- part
    }
  }
  if (length(missing_parts)) missing <- do.call(rbind, missing_parts)
  rownames(missing) <- NULL

  excluded_parts <- vector("list", length(sources))
  coverage_parts <- vector("list", length(sources))
  diagnostics <- data.frame(
    source = sources, n_input = integer(length(sources)),
    n_matched = integer(length(sources)), n_unmatched_input = integer(length(sources)),
    n_output_without_record = integer(length(sources)),
    n_output_rows = integer(length(sources)),
    n_duplicate_keys = integer(length(sources)),
    n_duplicate_rows = integer(length(sources)),
    n_repeated_uses = integer(length(sources)), stringsAsFactors = FALSE
  )
  for (i in seq_along(sources)) {
    source_rows <- joined[[index_names[[i]]]]
    present <- !is.na(source_rows)
    part <- data[by]
    part$source <- rep(sources[[i]], nrow(data))
    part$present <- present
    part$output_row <- seq_len(nrow(data))
    part$source_row <- source_rows
    coverage_parts[[i]] <- part
    n_input <- nrow(datasets[[i]])
    # A many-to-many join can use one source row more than once. Count original
    # rows distinctly, so retained/excluded input counts remain meaningful.
    used_rows <- unique(source_rows[present])
    n_used <- length(used_rows)
    excluded_rows <- setdiff(seq_len(n_input), used_rows)
    excluded <- datasets[[i]][excluded_rows, by, drop = FALSE]
    excluded$source <- rep(sources[[i]], length(excluded_rows))
    excluded$source_row <- excluded_rows
    excluded_parts[[i]] <- excluded
    duplicates <- .duplicate_counts(index$tables[[i]]$.mergeTrace_key)
    diagnostics$n_input[[i]] <- n_input
    diagnostics$n_matched[[i]] <- n_used
    diagnostics$n_unmatched_input[[i]] <- n_input - n_used
    diagnostics$n_output_without_record[[i]] <- sum(!present)
    diagnostics$n_output_rows[[i]] <- sum(present)
    diagnostics$n_duplicate_keys[[i]] <- duplicates[["keys"]]
    diagnostics$n_duplicate_rows[[i]] <- duplicates[["rows"]]
    diagnostics$n_repeated_uses[[i]] <- sum(present) - n_used
  }
  coverage <- do.call(rbind, coverage_parts)
  rownames(coverage) <- NULL
  excluded <- do.call(rbind, excluded_parts)
  rownames(excluded) <- NULL
  row_map <- coverage[c(by, "output_row", "source", "source_row")]
  alpha <- 0.05
  mechanism <- lapply(sources, function(source) {
    .na_mechanism(datasets[[source]], by, source, alpha)
  })
  mechanism_summary <- do.call(rbind, lapply(mechanism, "[[", "summary"))
  mechanism_tests <- stats::setNames(lapply(mechanism, "[[", "tests"), sources)
  structure(list(
    data = data, missing = missing, coverage = coverage, excluded = excluded,
    diagnostics = diagnostics, schema = column_map,
    by = by, join = join, sources = sources,
    relationship = relationships, row_map = row_map,
    join_report = joined_result$report,
    expansion = .expansion_report(index, joined),
    na_mechanism = list(summary = mechanism_summary, tests = mechanism_tests,
                        alpha = alpha)
  ), class = "merge_trace_result")
}

