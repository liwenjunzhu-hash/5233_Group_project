library(mergeTrace)

# Base-R tests: each output cell must still point to its original source row.
expect_relationship_error <- function(expr) {
  failed <- tryCatch({ force(expr); FALSE }, error = function(e) TRUE)
  stopifnot(failed)
}

same_values <- function(x, y) {
  stopifnot(isTRUE(all.equal(x, y, check.attributes = FALSE)))
}

sort_rows <- function(x) {
  if (nrow(x)) x <- x[do.call(order, unname(x)), , drop = FALSE]
  rownames(x) <- NULL
  x
}

# An independent base::merge reference for these simple numeric-key fixtures.
reference_join <- function(inputs, join) {
  prepared <- lapply(names(inputs), function(source) {
    dat <- inputs[[source]]
    payload <- names(dat) != "id"
    names(dat)[payload] <- paste(source, names(dat)[payload], sep = "__")
    dat
  })
  Reduce(function(left, right) {
    merge(left, right, by = "id", all.x = join != "inner",
          all.y = join == "full", sort = FALSE)
  }, prepared)
}

check_provenance <- function(result, inputs) {
  map <- result$row_map
  stopifnot(nrow(map) == nrow(result$data) * length(inputs),
            !anyDuplicated(map[c("output_row", "source")]),
            all(map$source %in% names(inputs)),
            all(map$output_row %in% seq_len(nrow(result$data))))
  for (source in names(inputs)) {
    rows <- map[map$source == source, , drop = FALSE]
    rows <- rows[order(rows$output_row), , drop = FALSE]
    same_values(rows$output_row, seq_len(nrow(result$data)))
    same_values(rows[result$by], result$data[result$by])
    present <- !is.na(rows$source_row)
    stopifnot(all(rows$source_row[present] %in% seq_len(nrow(inputs[[source]]))))
    same_values(rows[present, result$by, drop = FALSE],
                inputs[[source]][rows$source_row[present], result$by, drop = FALSE])

    coverage <- result$coverage[result$coverage$source == source, , drop = FALSE]
    coverage <- coverage[order(coverage$output_row), , drop = FALSE]
    same_values(coverage[c(result$by, "output_row", "source_row")],
                rows[c(result$by, "output_row", "source_row")])
    stopifnot(identical(coverage$present, present))

    for (variable in setdiff(names(inputs[[source]]), result$by)) {
      column <- paste(source, variable, sep = "__")
      same_values(result$data[[column]], inputs[[source]][[variable]][rows$source_row])
    }
    diag <- result$diagnostics[result$diagnostics$source == source, ]
    n_used <- length(unique(rows$source_row[present]))
    key_counts <- table(inputs[[source]]$id)
    stopifnot(nrow(diag) == 1L, diag$n_input == nrow(inputs[[source]]),
              diag$n_matched == n_used,
              diag$n_unmatched_input == nrow(inputs[[source]]) - n_used,
              diag$n_output_rows == sum(present),
              diag$n_output_without_record == sum(!present),
              diag$n_repeated_uses == sum(present) - n_used,
              diag$n_duplicate_keys == sum(key_counts > 1L),
              diag$n_duplicate_rows == sum(pmax(0L, key_counts - 1L)))
  }

  missing <- result$missing
  payload <- setdiff(names(result$data), result$by)
  stopifnot(nrow(missing) == sum(is.na(result$data[payload])),
            !anyDuplicated(missing[c("output_row", "output_column")]))
  for (i in seq_len(nrow(missing))) {
    cell <- missing[i, ]
    origin <- map[map$output_row == cell$output_row & map$source == cell$source, ]
    same_values(cell$source_row, origin$source_row)
    same_values(cell[result$by], result$data[cell$output_row, result$by, drop = FALSE])
    stopifnot(is.na(result$data[[cell$output_column]][cell$output_row]))
    expected_reason <- if (is.na(cell$source_row)) {
      "unmatched_record"
    } else {
      stopifnot(is.na(inputs[[cell$source]][[cell$variable]][cell$source_row]))
      "original_na"
    }
    stopifnot(cell$reason == expected_reason)
  }

  for (group_by in list(NULL, "id")) {
    totals <- summarize_merge(result, by_time = group_by)
    stopifnot(sum(totals$n_cells) == nrow(result$data) * length(payload),
              sum(totals$n_missing) == nrow(missing),
              all(totals$n_missing == totals$original_na +
                    totals$unmatched_record),
              all(totals$n_cells == totals$n_observed + totals$n_missing))
  }
}

check_expansion <- function(result, inputs) {
  counts <- table(result$data$id)
  ids <- as.numeric(names(counts))
  largest <- vapply(ids, function(id) {
    max(vapply(inputs, function(dat) sum(dat$id == id), integer(1)))
  }, integer(1))
  expected <- data.frame(id = ids, n_output = as.integer(counts),
                         n_largest_input = largest)
  expected$n_extra_rows <- expected$n_output - expected$n_largest_input
  expected <- expected[expected$n_extra_rows > 0L, , drop = FALSE]
  same_values(sort_rows(result$expansion[names(expected)]), sort_rows(expected))
}

# Two records matched to three records produce all six combinations.
pair <- list(
  scores = data.frame(id = c(1L, 1L), score = c(80, NA)),
  survey = data.frame(id = c(1L, 1L, 1L), rating = c(3, 4, 5))
)
saved_pair <- pair
for (join in c("full", "left", "inner")) {
  result <- merge_trace(pair, by = "id", join = join,
                        schema = list(survey = "rating"),
                        relationship = "many-to-many")
  stopifnot(nrow(result$data) == 6L, identical(pair, saved_pair),
            identical(result$relationship, "many-to-many"),
            sum(result$missing$reason == "original_na") == 3L,
            sum(result$missing$reason == "unmatched_record") == 0L)
  reference <- reference_join(pair, join)
  same_values(sort_rows(result$data[names(reference)]), sort_rows(reference))
  check_provenance(result, pair)
  check_expansion(result, pair)
  stopifnot(result$join_report$n_left == 2L,
            result$join_report$n_right == 3L,
            result$join_report$n_output == 6L,
            result$expansion$n_extra_rows == 3L)
}

# Direction is meaningful: the left side is the accumulated join so far.
profiles <- data.frame(id = c(1L, 2L, 4L), age = c(20, 21, 22))
exams <- data.frame(id = c(1L, 1L, 2L, 3L, 3L), score = c(80, NA, 70, 60, 65))
survey <- data.frame(id = c(1L, 1L, 2L, 3L, 3L), rating = c(3, 4, 5, 2, NA))
inputs <- list(profiles = profiles, exams = exams, survey = survey)
for (join in c("full", "left", "inner")) {
  result <- merge_trace(inputs, by = "id", join = join,
                        relationship = c("one-to-many", "many-to-many"))
  reference <- reference_join(inputs, join)
  same_values(sort_rows(result$data[names(reference)]), sort_rows(reference))
  check_provenance(result, inputs)
  check_expansion(result, inputs)
  steps <- result$join_report
  stopifnot(nrow(steps) == 2L,
            all(c("step", "left_sources", "right_source", "relationship",
                  "n_left", "n_right", "n_output") %in% names(steps)))
  same_values(steps$step, 1:2)
  same_values(steps$right_source, c("exams", "survey"))
  same_values(steps$relationship, c("one-to-many", "many-to-many"))
  same_values(steps$n_right, c(nrow(exams), nrow(survey)))
  stopifnot(steps$n_left[1] == nrow(profiles),
            steps$n_left[2] == steps$n_output[1],
            steps$n_output[2] == nrow(result$data))
}

# A scalar applies at every step. Both directional relationships preserve rows.
many_left <- list(exams = exams, profiles = profiles,
                  school = data.frame(id = 1:3, code = c("A", "B", "C")))
for (join in c("full", "left", "inner")) {
  result <- merge_trace(many_left, by = "id", join = join,
                        relationship = "many-to-one")
  reference <- reference_join(many_left, join)
  same_values(sort_rows(result$data[names(reference)]), sort_rows(reference))
  same_values(result$relationship, rep("many-to-one", 2L))
  check_provenance(result, many_left)
  check_expansion(result, many_left)
  one_to_many <- merge_trace(list(profiles = profiles, exams = exams),
                             by = "id", join = join, relationship = "one-to-many")
  check_provenance(one_to_many, list(profiles = profiles, exams = exams))
  stopifnot(nrow(one_to_many$expansion) == 0L)
}

# Defaults remain strict; an explicit relationship never fabricates matching keys.
expect_relationship_error(merge_trace(pair, by = "id"))
for (relationship in c("one-to-one", "one-to-many", "many-to-one")) {
  expect_relationship_error(merge_trace(pair, by = "id", relationship = relationship))
}
expect_relationship_error(merge_trace(inputs, by = "id", relationship = "one-to-many"))
expect_relationship_error(merge_trace(inputs, by = "id",
                                      relationship = c("one-to-many", "one-to-one")))
unique_pair <- list(a = profiles, b = profiles)
for (bad in list(NULL, character(), NA_character_, "many", 1, TRUE,
                c("one-to-one", "many-to-many"), list("one-to-one"))) {
  expect_relationship_error(merge_trace(unique_pair, by = "id", relationship = bad))
}
bad_key <- pair
bad_key$scores$id[1] <- NA
expect_relationship_error(merge_trace(bad_key, by = "id", relationship = "many-to-many"))

# Strict constraints include duplicate keys that the requested join would drop.
unmatched <- list(a = data.frame(id = c(1L, 2L, 2L), value = 1:3),
                  b = data.frame(id = 1L, value = 4))
expect_relationship_error(merge_trace(unmatched, by = "id", join = "inner",
                                      relationship = "one-to-many"))
expect_relationship_error(merge_trace(rev(unmatched), by = "id", join = "left",
                                      relationship = "many-to-one"))
filtered <- c(unmatched, list(c = data.frame(id = 1L, value = 5)))
filtered_result <- merge_trace(filtered, by = "id", join = "inner",
                                relationship = c("many-to-one", "one-to-one"))
stopifnot(nrow(filtered_result$data) == 1L)
check_provenance(filtered_result, filtered)

# Longitudinal repeats are assessed by the entire ID + year combination.
longitudinal <- list(
  scores = data.frame(id = c(1L, 1L, 1L), year = c(2024L, 2025L, 2025L),
                      score = c(80, NA, 90)),
  survey = data.frame(id = c(1L, 1L, 1L), year = c(2024L, 2024L, 2025L),
                      rating = c(3, 4, 5))
)
long_result <- merge_trace(longitudinal, by = c("id", "year"),
                           relationship = "many-to-many")
stopifnot(nrow(long_result$data) == 4L, nrow(long_result$expansion) == 0L,
          all(table(long_result$data$year) == 2L),
          all(long_result$diagnostics$n_duplicate_keys == 1L),
          all(long_result$diagnostics$n_duplicate_rows == 1L),
          sum(long_result$missing$reason == "original_na") == 1L)
for (source in names(longitudinal)) {
  rows <- long_result$row_map[long_result$row_map$source == source, ]
  same_values(rows[c("id", "year")],
              longitudinal[[source]][rows$source_row, c("id", "year")])
}
by_year <- summarize_merge(long_result, by_time = "year")
stopifnot(all(by_year$n_cells == 2L), sum(by_year$n_missing) == 1L)

# Empty results retain usable provenance schemas and zero distinct input usage.
empty <- pair
empty$scores <- empty$scores[FALSE, , drop = FALSE]
expect_relationship_error(merge_trace(empty, by = "id", join = "inner"))
for (join in c("full", "left", "inner")) {
  result <- merge_trace(empty, by = "id", join = join,
                        relationship = "one-to-many")
  check_provenance(result, empty)
  check_expansion(result, empty)
  stopifnot(nrow(result$data) == if (join == "full") 3L else 0L)
}
both_empty <- lapply(pair, function(dat) dat[FALSE, , drop = FALSE])
for (relationship in c("one-to-one", "one-to-many", "many-to-one", "many-to-many")) {
  result <- merge_trace(both_empty, by = "id", relationship = relationship)
  check_provenance(result, both_empty)
  check_expansion(result, both_empty)
  stopifnot(nrow(result$data) == 0L, nrow(result$join_report) == 1L)
}

# User names must remain data, including names of order/rbind/paste arguments.
collision_inputs <- list(
  make.row.names = data.frame(id = c(2L, 1L, 1L), value = c(20, NA, 11)),
  deparse.level = data.frame(id = c(1L, 3L, 1L, 1L), value = c(100, 300, 101, 102))
)
for (key in c("method", "decreasing", "na.last", "id")) {
  for (duplicates in c(FALSE, TRUE)) {
    inputs <- if (duplicates) collision_inputs else
      lapply(collision_inputs, function(dat) dat[1:2, , drop = FALSE])
    relationship <- if (duplicates) "many-to-many" else "one-to-one"
    by <- if (key == "id") c(sep = "id") else key
    renamed <- lapply(inputs, function(dat) {
      names(dat)[names(dat) == "id"] <- key
      dat
    })
    for (join in c("full", "left", "inner")) {
      result <- if (duplicates) {
        merge_trace(renamed, by = by, join = join, relationship = relationship)
      } else {
        merge_trace(renamed, by = by, join = join)
      }
      reference <- reference_join(inputs, join)
      names(reference)[names(reference) == "id"] <- key
      same_values(sort_rows(result$data[names(reference)]), sort_rows(reference))
      same_values(result$data[[key]], sort(result$data[[key]]))

      # Compare exact original-row combinations, including unmatched records.
      row_reference <- merge(
        data.frame(id = inputs[[1]]$id, first = seq_len(nrow(inputs[[1]]))),
        data.frame(id = inputs[[2]]$id, second = seq_len(nrow(inputs[[2]]))),
        by = "id", all.x = join != "inner", all.y = join == "full"
      )
      row_reference <- sort_rows(row_reference)
      for (i in seq_along(inputs)) {
        rows <- result$row_map[result$row_map$source == names(inputs)[i], ]
        rows <- rows[order(rows$output_row), , drop = FALSE]
        same_values(rows[[key]], row_reference$id)
        same_values(rows$source_row, row_reference[[i + 1L]])
      }
      if (duplicates) {
        stopifnot(nrow(result$expansion) == 1L,
                  result$expansion[[key]] == 1L,
                  result$expansion$n_output == 6L,
                  result$expansion$n_largest_input == 3L,
                  result$expansion$n_extra_rows == 3L)
      } else {
        stopifnot(nrow(result$expansion) == 0L)
      }
    }
  }
}

cat("mergeTrace relationship checks passed.\n")
