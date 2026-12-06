# Run after installing mergeTrace. The plot uses base R graphics.
library(mergeTrace)

scores <- data.frame(
  id = c(101L, 102L, 101L), year = c(2025L, 2025L, 2026L),
  score = c(80, NA, 88)
)
attendance <- data.frame(
  id = c(101L, 103L, 101L), year = c(2025L, 2025L, 2026L),
  attendance = c(10, 8, 9)
)
survey <- data.frame(
  id = c(101L, 102L, 104L, 101L), year = c(2025L, 2025L, 2025L, 2026L),
  satisfaction = c(4, 5, 3, NA)
)
datasets <- list(scores = scores, attendance = attendance, survey = survey)
keys <- c("id", "year")
schema <- list(survey = "satisfaction")

full <- merge_trace(datasets, by = keys, join = "full", schema = schema)
left <- merge_trace(datasets, by = keys, join = "left", schema = schema)

print(full)
print(full$data, row.names = FALSE)
print(na_table(full), row.names = FALSE)
print(left)
print(left$data, row.names = FALSE)

# Each bar uses all output cells for that variable and year as its denominator.
report <- summarize_merge(full, by_time = "year")
reasons <- c("original_na", "unmatched_record")
colors <- c("#277A9B", "#D58918")

plot_missing_by_year <- function(report) {
  old_par <- par(mfrow = c(1, 2), mar = c(6, 4.5, 3, 1), oma = c(3, 0, 0, 0))
  on.exit(par(old_par))
  for (year in unique(report$year)) {
    annual <- report[report$year == year, ]
    percentages <- t(100 * as.matrix(annual[reasons]) / annual$n_cells)
    mids <- barplot(percentages, names.arg = annual$variable, col = colors,
            border = NA, ylim = c(0, 100), yaxs = "i", yaxt = "n", las = 1, cex.names = 0.8,
            main = as.character(year), ylab = "Missing output cells (%)")
    axis(2, at = seq(0, 100, 20), labels = paste0(seq(0, 100, 20), "%"), las = 1)
    # Label each non-zero segment at its midpoint. Percentages use all output
    # cells as the denominator, just like the height of each colored segment.
    bottoms <- apply(percentages, 2, cumsum) - percentages
    for (i in seq_along(reasons)) {
      visible <- percentages[i, ] > 0
      if (!any(visible)) next
      text(mids[visible], bottoms[i, visible] + percentages[i, visible] / 2,
           labels = paste0(format(round(percentages[i, visible], 1), trim = TRUE), "%"),
           col = "white", cex = 0.8)
    }
    # An empty bar has no segment to label, so show its total at the baseline.
    empty <- colSums(percentages) == 0
    if (any(empty)) text(mids[empty], 3, labels = "0%", cex = 0.8)
  }
  par(fig = c(0, 1, 0, 0.08), mar = rep(0, 4), new = TRUE)
  plot.new()
  legend("center", legend = c("Original NA", "Unmatched record"),
         fill = colors, border = NA, horiz = TRUE, bty = "n", cex = 0.85)
}

plot_missing_by_year(report)
