# Relationships describe each step: accumulated left rows + the next source.
.validate_relationship <- function(relationship, n_steps) {
  choices <- c("one-to-one", "one-to-many", "many-to-one", "many-to-many")
  if (!is.character(relationship) || anyNA(relationship) ||
      !length(relationship) || any(!relationship %in% choices) ||
      !(length(relationship) %in% c(1L, n_steps))) {
    .trace_stop("`relationship` must be one of: ", paste(choices, collapse = ", "),
                "; supply one value for all joins or one per join step (",
                n_steps, " values).")
  }
  rep(unname(relationship), length.out = n_steps)
}

.duplicate_counts <- function(key_ids) {
  counts <- table(key_ids)
  c(keys = sum(counts > 1L), rows = sum(pmax(counts - 1L, 0L)))
}

.check_relationship <- function(left, right, relationship, step, source) {
  unique_left <- relationship %in% c("one-to-one", "one-to-many")
  unique_right <- relationship %in% c("one-to-one", "many-to-one")
  if (unique_left && anyDuplicated(left)) {
    .trace_stop("Join step ", step, " with source '", source, "': '",
                relationship, "' requires unique keys on the accumulated left ",
                "side, which has duplicate key combinations. Add identifying ",
                "keys or explicitly choose the intended relationship.")
  }
  if (unique_right && anyDuplicated(right)) {
    .trace_stop("Join step ", step, " with source '", source, "': '",
                relationship, "' requires unique keys in that incoming source, ",
                "which has duplicate key combinations. Add identifying keys ",
                "or explicitly choose the intended relationship.")
  }
}

# Use integer key IDs: raw string concatenation can confuse separators in IDs
# or distinct numeric values that happen to print the same way.
.index_sources <- function(datasets, by) {
  catalog <- unique(do.call(rbind, unname(lapply(datasets, function(dat) dat[by]))))
  rownames(catalog) <- NULL
  levels <- lapply(catalog, unique)
  encode <- function(dat) {
    codes <- lapply(unname(by), function(key) match(dat[[key]], levels[[key]]))
    do.call(paste, c(codes, list(sep = ":")))
  }
  catalog_codes <- encode(catalog)
  row_names <- paste0(".mergeTrace_row_", seq_along(datasets))
  tables <- vector("list", length(datasets))
  for (i in seq_along(datasets)) {
    tables[[i]] <- data.frame(
      .mergeTrace_key = match(encode(datasets[[i]]), catalog_codes)
    )
    tables[[i]][[row_names[[i]]]] <- seq_len(nrow(datasets[[i]]))
  }
  list(catalog = catalog, tables = tables, row_names = row_names)
}

.join_indices <- function(tables, sources, join, relationships) {
  joined <- tables[[1L]]
  reports <- vector("list", length(tables) - 1L)
  for (i in seq.int(2L, length(tables))) {
    step <- i - 1L
    right <- tables[[i]]
    .check_relationship(joined$.mergeTrace_key, right$.mergeTrace_key,
                        relationships[[step]], step, sources[[i]])
    report <- data.frame(
      step = step, left_sources = paste(sources[seq_len(step)], collapse = ", "),
      right_source = sources[[i]], relationship = relationships[[step]],
      n_left = nrow(joined), n_right = nrow(right),
      n_duplicate_keys_left = unname(.duplicate_counts(joined$.mergeTrace_key)["keys"]),
      n_duplicate_keys_right = unname(.duplicate_counts(right$.mergeTrace_key)["keys"]),
      stringsAsFactors = FALSE
    )
    joined <- merge(joined, right, by = ".mergeTrace_key", sort = FALSE,
                    all.x = join %in% c("full", "left"), all.y = join == "full")
    report$n_output <- nrow(joined)
    reports[[step]] <- report
  }
  list(rows = joined, report = do.call(rbind, reports))
}

# Compare output rows to the largest ORIGINAL source count for the same key.
# Additional keys from a full join are not classified as duplicate expansion.
.expansion_report <- function(index, joined) {
  n_keys <- nrow(index$catalog)
  largest <- integer(n_keys)
  for (table in index$tables) {
    largest <- pmax(largest, tabulate(table$.mergeTrace_key, nbins = n_keys))
  }
  output <- tabulate(joined$.mergeTrace_key, nbins = n_keys)
  expanded <- which(output > largest)
  report <- index$catalog[expanded, , drop = FALSE]
  if (nrow(report)) {
    ordering <- do.call(order, unname(as.list(report)))
    report <- report[ordering, , drop = FALSE]
    expanded <- expanded[ordering]
  }
  report$n_output <- output[expanded]
  report$n_largest_input <- largest[expanded]
  report$n_extra_rows <- report$n_output - report$n_largest_input
  rownames(report) <- NULL
  report
}
