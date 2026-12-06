library(mergeTrace)

# This script deliberately uses base R only, so R CMD check needs no test packages.
expect_error <- function(expr) {
  caught <- tryCatch({ force(expr); FALSE }, error = function(e) TRUE)
  stopifnot(caught)
  invisible(NULL)
}

equal_values <- function(x, y) {
  stopifnot(isTRUE(all.equal(x, y, check.attributes = FALSE)))
  invisible(NULL)
}

canonical <- function(x, keys) {
  if (nrow(x)) x <- x[do.call(order, x[keys]), , drop = FALSE]
  rownames(x) <- NULL
  x
}

# Three independent longitudinal sources. Integer/double keys may interoperate.
inputs <- list(
  scores = data.frame(id = c(1L, 2L, 4L), wave = c(1L, 1L, 2L),
                      score = c(80, NA, 90)),
  attendance = data.frame(id = c(1, 3, 4), wave = c(1, 1, 2),
                          days = c(10, 8, NA)),
  survey = data.frame(id = c(1L, 2L, 5L), wave = c(1L, 1L, 3L),
                      income = c(NA, 20, 50))
)
saved_inputs <- inputs
keys <- c("id", "wave")
expected_schema <- list(scores = "score")

# Compare every supported join against independently prepared base::merge output.
for (join_type in c("full", "left", "inner")) {
  result <- merge_trace(inputs, by = keys, join = join_type,
                        schema = expected_schema)
  stopifnot(inherits(result, "merge_trace_result"),
            identical(result$by, keys), identical(result$join, join_type),
            identical(result$sources, names(inputs)),
            identical(inputs, saved_inputs))

  prepared <- lapply(names(inputs), function(source) {
    value <- inputs[[source]]
    payload <- setdiff(names(value), keys)
    names(value)[match(payload, names(value))] <- paste(source, payload, sep = "__")
    value
  })
  reference <- Reduce(function(x, y) {
    merge(x, y, by = keys, all = join_type == "full",
          all.x = join_type %in% c("full", "left"),
          all.y = join_type == "full", sort = TRUE)
  }, prepared)
  stopifnot(setequal(names(result$data), names(reference)))
  equal_values(canonical(result$data[names(reference)], keys),
               canonical(reference, keys))
  equal_values(result$data[keys], canonical(result$data[keys], keys))

  # Exactly one explanation exists for every missing output payload cell.
  payload <- setdiff(names(result$data), keys)
  stopifnot(nrow(result$missing) == sum(is.na(result$data[payload])),
            !anyDuplicated(result$missing[c(keys, "output_column")]),
            all(result$missing$reason %in%
                  c("original_na", "unmatched_record")))
  for (i in seq_len(nrow(result$missing))) {
    entry <- result$missing[i, , drop = FALSE]
    row <- which(result$data$id == entry$id & result$data$wave == entry$wave)
    stopifnot(length(row) == 1L,
              is.na(result$data[[entry$output_column]][row]))
  }

  # Source coverage is represented independently of individual cell values.
  stopifnot(nrow(result$coverage) == nrow(result$data) * length(inputs),
            !anyDuplicated(result$coverage[c(keys, "source")]))
  for (source in names(inputs)) {
    cov <- result$coverage[result$coverage$source == source, , drop = FALSE]
    equal_values(canonical(cov[keys], keys), canonical(result$data[keys], keys))
    input_key <- paste(inputs[[source]]$id, inputs[[source]]$wave)
    expected_present <- paste(cov$id, cov$wave) %in% input_key
    stopifnot(identical(cov$present, expected_present))
    diagnostic <- result$diagnostics[result$diagnostics$source == source, ]
    stopifnot(nrow(diagnostic) == 1L,
              diagnostic$n_input == nrow(inputs[[source]]),
              diagnostic$n_matched == sum(expected_present),
              diagnostic$n_unmatched_input == nrow(inputs[[source]]) -
                sum(expected_present),
              diagnostic$n_output_without_record == sum(!expected_present))
  }

  # Summary totals reconcile both globally and per source/variable/time.
  for (time_columns in list(NULL, "wave", c("id", "wave"))) {
    totals <- summarize_merge(result, by_time = time_columns)
    stopifnot(sum(totals$n_cells) == nrow(result$data) * length(payload),
              sum(totals$n_missing) == nrow(result$missing),
              all(totals$n_cells == totals$n_observed + totals$n_missing),
              all(totals$n_missing == totals$original_na +
                    totals$unmatched_record))
    equal_values(totals$pct_missing, 100 * totals$n_missing / totals$n_cells)
    for (i in seq_len(nrow(totals))) {
      entry <- totals[i, , drop = FALSE]
      selected <- result$missing$source == entry$source &
        result$missing$variable == entry$variable
      for (time_column in time_columns) {
        selected <- selected &
          result$missing[[time_column]] == entry[[time_column]]
      }
      stopifnot(sum(selected) == entry$n_missing)
      for (reason in c("original_na", "unmatched_record")) {
        stopifnot(sum(selected & result$missing$reason == reason) == entry[[reason]])
      }
    }
  }
}

full <- merge_trace(inputs, by = keys, schema = expected_schema)
stopifnot(nrow(full$data) == 5L, nrow(full$missing) == 9L,
          sum(full$missing$reason == "original_na") == 3L,
          sum(full$missing$reason == "unmatched_record") == 6L)

# Missing expected variables are rejected before any join.
for (join_type in c("full", "left", "inner")) {
  expect_error(merge_trace(inputs, by = keys, join = join_type,
                           schema = list(scores = "expected")))
}
stopifnot(all(full$schema$present_in_input),
          identical(full, merge_trace(inputs, by = keys)))

inner <- merge_trace(inputs, by = keys, join = "inner", schema = expected_schema)
stopifnot(nrow(inner$data) == 1L, nrow(inner$missing) == 1L,
          !any(inner$missing$source == "scores" &
                 inner$missing$reason == "original_na"))

# Filtered reports retain the same schema, including an empty result.
equal_values(trace_missing(full), full$missing)
selected <- trace_missing(full, source = "survey", reason = "original_na")
stopifnot(nrow(selected) == 1L, selected$id == 1,
          selected$variable == "income")
selected <- trace_missing(full, source = c("scores", "survey"),
                          reason = c("original_na"))
stopifnot(nrow(selected) == 2L)
selected <- trace_missing(inner, source = "scores", reason = "original_na")
stopifnot(nrow(selected) == 0L,
          identical(names(selected), names(full$missing)))

# Existing payload columns survive a schema declaration.
stopifnot(all(c("scores__score", "attendance__days") %in% names(full$data)))

# Empty input sources and an empty final join have well-defined summaries.
empty_inputs <- list(first = data.frame(id = integer(), value = numeric()),
                     second = data.frame(id = 1:2, other = c(NA, 4)))
empty_full <- merge_trace(empty_inputs, by = "id")
stopifnot(nrow(empty_full$data) == 2L,
          sum(empty_full$missing$reason == "unmatched_record") == 2L,
          sum(empty_full$missing$reason == "original_na") == 1L)
for (join_type in c("inner", "left")) {
  empty_result <- merge_trace(empty_inputs, by = "id", join = join_type)
  stopifnot(nrow(empty_result$data) == 0L, nrow(empty_result$missing) == 0L,
            nrow(empty_result$coverage) == 0L)
  for (time_columns in list(NULL, "id")) {
    totals <- summarize_merge(empty_result, by_time = time_columns)
    stopifnot(nrow(totals) == 2L, all(totals$n_cells == 0L),
              all(totals$n_missing == 0L), all(is.na(totals$pct_missing)))
    if (!is.null(time_columns)) {
      stopifnot(all(is.na(totals$id)), is.integer(totals$id))
    }
  }
}
both_empty <- lapply(empty_inputs, function(x) x[FALSE, , drop = FALSE])
stopifnot(nrow(merge_trace(both_empty, by = "id")$data) == 0L)
expect_error(merge_trace(both_empty, by = "id", schema = list(first = "extra")))

# Complete datasets produce an empty detail report and zero missing percentages.
# Same-named variables remain separate source measurements.
complete <- merge_trace(list(a = data.frame(id = 1:2, value = c(0, 3)),
                             b = data.frame(id = 1:2, value = c(4, 5))),
                        by = "id")
stopifnot(nrow(complete$missing) == 0L,
          all(c("a__value", "b__value") %in% names(complete$data)),
          all(summarize_merge(complete)$pct_missing == 0))
keys_only <- merge_trace(list(a = data.frame(id = 1:2),
                              b = data.frame(id = 2:3)), by = "id")
stopifnot(nrow(keys_only$data) == 3L, nrow(keys_only$missing) == 0L,
          nrow(summarize_merge(keys_only)) == 0L)

# NaN is a missing original measurement. Literal text and special numbers are
# preserved unless a separate user-specified recoding operation is requested.
literals <- merge_trace(
  list(a = data.frame(id = 1:3, number = c(NaN, -99, 7),
                      text = c("NA", "", "hello")),
       b = data.frame(id = 1:3, value = 1:3)), by = "id")
stopifnot(nrow(literals$missing) == 1L,
          literals$missing$reason == "original_na",
          literals$missing$variable == "number",
          is.nan(literals$data$a__number[1]),
          identical(literals$data$a__text, c("NA", "", "hello")),
          literals$data$a__number[2] == -99)

# Known-reference composite-key fixtures deliberately do not use base::merge
# as the oracle: delimiter/string conversion can collapse these distinct keys.
delimiter_keys <- list(
  a = data.frame(id = c("a\rb", "a"), time = c("c", "b\rc"),
                 value = c("first", "second")),
  b = data.frame(id = c("a", "a\rb"), time = c("b\rc", "c"),
                 value = c("second_b", "first_b"))
)
delimiter_result <- merge_trace(delimiter_keys, by = c("id", "time"))
stopifnot(nrow(delimiter_result$data) == 2L,
          nrow(delimiter_result$missing) == 0L)
first_row <- which(delimiter_result$data$id == "a\rb")
second_row <- which(delimiter_result$data$id == "a")
stopifnot(length(first_row) == 1L, length(second_row) == 1L,
          delimiter_result$data$a__value[first_row] == "first",
          delimiter_result$data$b__value[first_row] == "first_b",
          delimiter_result$data$a__value[second_row] == "second",
          delimiter_result$data$b__value[second_row] == "second_b")
disjoint_delimiter <- merge_trace(
  list(a = delimiter_keys$a[1, , drop = FALSE],
       b = delimiter_keys$b[1, , drop = FALSE]), by = c("id", "time"))
stopifnot(nrow(disjoint_delimiter$data) == 2L,
          sum(disjoint_delimiter$missing$reason == "unmatched_record") == 2L)

numeric_keys <- list(
  a = data.frame(id = c(1, 1 + 1e-15), time = c(1L, 1L), value = c(10, 20)),
  b = data.frame(id = c(1 + 1e-15, 1), time = c(1L, 1L), value = c(200, 100))
)
numeric_result <- merge_trace(numeric_keys, by = c("id", "time"))
stopifnot(nrow(numeric_result$data) == 2L,
          nrow(numeric_result$missing) == 0L,
          numeric_result$data$id[1] != numeric_result$data$id[2])
equal_values(numeric_result$data$a__value, c(10, 20))
equal_values(numeric_result$data$b__value, c(100, 200))

# Payload classes are retained; factor keys are normalized to character.
typed <- list(
  first = data.frame(id = factor(c("b", "a")),
                     group = factor(c("yes", NA), levels = c("no", "yes")),
                     observed = as.Date(c("2025-01-02", "2025-01-01"))),
  second = data.frame(id = c("a", "c"), value = c(1, 2))
)
typed_result <- merge_trace(typed, by = "id")
stopifnot(is.character(typed_result$data$id),
          is.factor(typed_result$data$first__group),
          identical(levels(typed_result$data$first__group), c("no", "yes")),
          inherits(typed_result$data$first__observed, "Date"))
equal_values(typed_result$data$first__observed,
             as.Date(c("2025-01-01", "2025-01-02", NA)))
dates <- list(a = data.frame(date = as.Date("2025-01-01"), x = 1),
              b = data.frame(date = as.Date("2025-01-02"), y = 2))
stopifnot(inherits(merge_trace(dates, by = "date")$data$date, "Date"))

# Invalid keys must fail before a many-to-many expansion or accidental NA match.
bad <- inputs
bad$scores <- rbind(bad$scores, bad$scores[1, ])
expect_error(merge_trace(bad, by = keys))
bad <- inputs
bad$scores$id[1] <- NA
expect_error(merge_trace(bad, by = keys))
bad <- inputs
bad$scores$wave[1] <- NA
expect_error(merge_trace(bad, by = keys))
bad <- inputs
bad$scores$id <- as.character(bad$scores$id)
expect_error(merge_trace(bad, by = keys))
bad_dates <- dates
bad_dates$b$date <- as.character(bad_dates$b$date)
expect_error(merge_trace(bad_dates, by = "date"))
expect_error(merge_trace(unname(inputs), by = keys))
expect_error(merge_trace(inputs[1], by = keys))
expect_error(merge_trace(inputs, by = "not_a_column"))
expect_error(merge_trace(inputs, by = character()))
expect_error(merge_trace(inputs, by = keys, join = "unsupported"))
expect_error(merge_trace(inputs, by = keys, schema = list(unknown = "extra")))
expect_error(merge_trace(inputs, by = keys, schema = list(scores = "id")))
expect_error(trace_missing(full, source = "unknown"))
expect_error(trace_missing(full, reason = "unknown"))
expect_error(trace_missing(list()))
expect_error(summarize_merge(list()))
expect_error(summarize_merge(full, by_time = "score"))
expect_error(summarize_merge(full, by_time = c("wave", "wave")))
bad_names <- inputs
names(bad_names) <- c("duplicate", "duplicate", "survey")
expect_error(merge_trace(bad_names, by = keys))
names(bad_names) <- c("", "attendance", "survey")
expect_error(merge_trace(bad_names, by = keys))
names(bad_names) <- c(NA_character_, "attendance", "survey")
expect_error(merge_trace(bad_names, by = keys))
expect_error(merge_trace(
  list(a = data.frame(id = 1, b__c = 2),
       a__b = data.frame(id = 1, c = 3)), by = "id"))
for (reserved in c("source", "reason", "n_cells")) {
  bad <- lapply(inputs, function(x) {
    names(x)[names(x) == "id"] <- reserved
    x
  })
  expect_error(merge_trace(bad, by = c(reserved, "wave")))
}

cat("mergeTrace regression checks passed.\n")

# Schema errors identify the source and all missing expected variables.
for (join_type in c("full", "left", "inner")) {
  message <- tryCatch({
    merge_trace(inputs, by = keys, join = join_type,
                schema = list(attendance = c("days", "hours", "minutes")))
    ""
  }, error = conditionMessage)
  stopifnot(grepl("attendance", message), grepl("hours", message),
            grepl("minutes", message))
}
stopifnot(!"absent_column" %in% names(summarize_merge(full)),
          !any(grepl("absent_column", capture.output(print(full)))))
expect_error(trace_missing(full, reason = "absent_column"))

stopifnot(!"unmatched_rows" %in% getNamespaceExports("mergeTrace"))
