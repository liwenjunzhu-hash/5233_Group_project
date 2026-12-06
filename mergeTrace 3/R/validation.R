# Internal validation and key normalization. Never infer the meaning of an ID.
.trace_stop <- function(...) {
  stop(..., call. = FALSE)
}

.valid_names <- function(x) {
  is.character(x) && !anyNA(x) && all(nzchar(x)) && !anyDuplicated(x)
}

.trace_reserved <- c(
  "source", "variable", "output_column", "reason", "present",
  "n_cells", "n_observed", "original_na", "unmatched_record",
  "absent_column", "n_missing", "pct_missing", "output_row", "source_row",
  "n_output", "n_largest_input", "n_extra_rows"
)

.trace_reasons <- c("original_na", "unmatched_record")

.key_kind <- function(x) {
  if (inherits(x, "Date")) return("Date")
  if (inherits(x, "POSIXct")) return("POSIXct")
  if (is.factor(x) || (is.character(x) && !is.object(x))) return("character")
  if (is.object(x)) return("unsupported")
  if (is.integer(x) || is.double(x)) return("numeric")
  if (is.logical(x)) return("logical")
  "unsupported"
}

.validate_inputs <- function(datasets, by, schema) {
  if (!is.list(datasets) || is.data.frame(datasets) || length(datasets) < 2L) {
    .trace_stop("`datasets` must be a named list of at least two data frames.")
  }
  if (is.null(names(datasets)) || !.valid_names(names(datasets))) {
    .trace_stop("Each dataset must have a unique, nonempty source name.")
  }
  if (!.valid_names(by) || !length(by)) {
    .trace_stop("`by` must be a nonempty character vector of unique key names.")
  }
  reserved <- intersect(by, .trace_reserved)
  if (length(reserved)) {
    .trace_stop("Key names reserved for reports: ", paste(reserved, collapse = ", "),
                ". Rename these key columns before merging.")
  }

  for (source in names(datasets)) {
    dat <- datasets[[source]]
    if (!is.data.frame(dat)) {
      .trace_stop("Source '", source, "' must be a data frame.")
    }
    if (!.valid_names(names(dat))) {
      .trace_stop("Source '", source, "' has empty, missing, or duplicate column names.")
    }
    absent <- setdiff(by, names(dat))
    if (length(absent)) {
      .trace_stop("Source '", source, "' is missing key columns: ",
                  paste(absent, collapse = ", "), ".")
    }
    for (variable in names(dat)) {
      value <- dat[[variable]]
      if (!is.atomic(value) || !is.null(dim(value)) || is.raw(value)) {
        .trace_stop("Source '", source, "', column '", variable,
                    "' must be a one-dimensional atomic vector (not raw).")
      }
    }
    # Use plain data frames internally so subclass-specific subsetting is avoided.
    datasets[[source]] <- as.data.frame(dat, optional = TRUE,
                                       stringsAsFactors = FALSE)
  }

  # Normalize only compatible key types; never turn character IDs into numbers.
  for (key in by) {
    kinds <- vapply(datasets, function(dat) .key_kind(dat[[key]]), character(1))
    if (length(unique(kinds)) != 1L || any(kinds == "unsupported")) {
      .trace_stop("Key '", key, "' has incompatible or unsupported types: ",
                  paste(paste(names(kinds), kinds, sep = "="), collapse = ", "),
                  ". Standardize the key explicitly before merging.")
    }
    kind <- kinds[[1L]]
    use_double <- kind == "numeric" &&
      any(vapply(datasets, function(dat) is.double(dat[[key]]), logical(1)))
    for (source in names(datasets)) {
      value <- datasets[[source]][[key]]
      if (kind == "character") value <- as.character(value)
      if (use_double) value <- as.numeric(value)
      if (kind == "POSIXct") {
        value <- as.POSIXct(as.numeric(value), origin = "1970-01-01", tz = "UTC")
      }
      datasets[[source]][[key]] <- value
    }
  }

  for (source in names(datasets)) {
    keys <- datasets[[source]][by]
    if (anyNA(keys)) {
      .trace_stop("Source '", source, "' has missing key values. ",
                  "Resolve missing IDs or times before merging.")
    }
  }

  if (is.null(schema)) schema <- list()
  if (!is.list(schema) || is.data.frame(schema)) {
    .trace_stop("`schema` must be NULL or a named list of expected variable names.")
  }
  if (length(schema)) {
    if (is.null(names(schema)) || !.valid_names(names(schema))) {
      .trace_stop("`schema` must have unique, nonempty source names.")
    }
    unknown <- setdiff(names(schema), names(datasets))
    if (length(unknown)) {
      .trace_stop("Unknown schema sources: ", paste(unknown, collapse = ", "), ".")
    }
    for (source in names(schema)) {
      expected <- schema[[source]]
      if (!.valid_names(expected)) {
        .trace_stop("Schema for '", source, "' must be a character vector ",
                    "of unique, nonempty variable names.")
      }
      absent <- setdiff(expected, names(datasets[[source]]))
      if (length(absent)) {
        .trace_stop("Source '", source, "' is missing expected variables: ",
                    paste(absent, collapse = ", "), ".")
      }
      if (length(intersect(expected, by))) {
        .trace_stop("Schema for '", source, "' must list non-key variables only.")
      }
    }
  }
  list(datasets = datasets, schema = schema)
}

.validate_result <- function(x) {
  if (!inherits(x, "merge_trace_result")) {
    .trace_stop("`x` must be a result returned by merge_trace().")
  }
  invisible(TRUE)
}
