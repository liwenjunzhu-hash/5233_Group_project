# Repeated keys: declare the relationship and inspect the row origins.
library(mergeTrace)

exams <- data.frame(
  id = c(1L, 1L), year = c(2025L, 2025L), score = c(80, NA)
)
visits <- data.frame(
  id = c(1L, 1L, 1L), year = c(2025L, 2025L, 2025L),
  visit = c("A", "B", "C")
)

result <- merge_trace(
  list(exams = exams, visits = visits),
  by = c("id", "year"),
  relationship = "many-to-many"
)

print(result)
print(na_table(result), row.names = FALSE)

# Two exam rows x three visit rows create six combinations, not inferred pairs.
# The one missing exam score appears in three output cells.
report <- summarize_merge(result)

# Add sources in list order; the accumulated result becomes the next left side.
students <- data.frame(id = 1L, year = 2025L, group = "A")
details <- data.frame(id = 1L, year = 2025L, school = "North")
three_sources <- merge_trace(
  list(students = students, exams = exams, details = details),
  by = c("id", "year"),
  relationship = c("one-to-many", "many-to-one")
)

stopifnot(
  nrow(result$data) == 6L,
  nrow(result$row_map) == 12L,
  result$expansion$n_output == 6L,
  result$expansion$n_largest_input == 3L,
  result$expansion$n_extra_rows == 3L,
  sum(report$original_na) == 3L,
  nrow(three_sources$data) == 2L
)
