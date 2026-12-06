# Export the stored evidence so the PDF and console use the same decisions.
write_na_pdf <- function(x, file = "missingness-report.pdf", by_time = NULL) {
  .validate_result(x)
  if (is.null(x$na_mechanism)) {
    .trace_stop("Run merge_trace() again to collect missingness evidence.")
  }
  if (!is.character(file) || length(file) != 1L || is.na(file) || !nzchar(file)) {
    .trace_stop("`file` must be a nonempty file path.")
  }
  chart <- summarize_merge(x, by_time = by_time)
  if (length(by_time)) {
    chart <- chart[do.call(order, unname(as.list(chart[by_time]))), , drop = FALSE]
  }
  file <- path.expand(file)
  report <- x$na_mechanism
  title <- "Merge and Missingness Report"
  cairo <- suppressWarnings(grDevices::grSoftVersion()[["cairo"]])
  font_family <- "sans"
  has_cairo <- length(cairo) == 1L && !is.na(cairo) && nzchar(cairo)
  if (has_cairo) {
    grDevices::cairo_pdf(file, width = 11, height = 8.5, bg = "white")
  } else if (capabilities("aqua")) {
    grDevices::quartzFonts(mergeTrace = grDevices::quartzFont(c(
      "PingFangSC-Regular", "PingFangSC-Semibold",
      "PingFangSC-Regular", "PingFangSC-Semibold"
    )))
    font_family <- "mergeTrace"
    grDevices::quartz(type = "pdf", file = file, width = 11, height = 8.5, bg = "white")
  } else {
    grDevices::pdf(file, width = 11, height = 8.5, bg = "white")
  }
  on.exit(grDevices::dev.off(), add = TRUE)
  graphics::par(mai = rep(0, 4), xaxs = "i", yaxs = "i",
                family = font_family, ps = 10)

  ink <- "#14283D"
  muted <- "#435B71"
  margin <- 0.55
  content_width <- 9.9
  page <- 0L
  y <- 0
  label <- function(x, y, value, color = ink, font = 1, cex = 1, hjust = 0) {
    graphics::text(x, y, value, adj = c(hjust, 0.5), col = color,
                   font = font, cex = cex)
  }
  new_page <- function() {
    page <<- page + 1L
    graphics::plot.new()
    graphics::plot.window(xlim = c(0, 11), ylim = c(0, 8.5))
    label(margin, 7.78, title, font = 2, cex = 2.25)
    label(margin, 7.40, sprintf(
      "%d datasets  |  Missingness assessed on original source rows",
      nrow(report$summary)
    ), color = muted)
    graphics::segments(margin, 0.91, margin + content_width, 0.91, col = "#CCDAE5")
    if (page == 1L) {
      notes <- c(
        "MCAR (Missing Completely at Random): Missingness is independent of both observed and unobserved values.",
        "MAR (Missing at Random): Missingness can depend on observed values only.",
        "MNAR (Missing Not at Random): Missingness depends on unobserved values even after accounting for observed values."
      )
      label(margin, c(0.70, 0.51, 0.32), notes, color = muted, cex = 0.87)
    }
    label(margin + content_width, 0.51, paste("Page", page),
          color = muted, cex = 0.87, hjust = 1)
    y <<- 7.02
  }

  wrap_cell <- function(value, width) {
    # Wrap at measured glyph width, including identifiers without spaces.
    remaining <- trimws(gsub("[[:space:]]+", " ", as.character(value)))
    lines <- character()
    while (nzchar(remaining)) {
      chars <- strsplit(remaining, "", fixed = TRUE)[[1L]]
      n <- max(1L, sum(cumsum(graphics::strwidth(chars)) <= width))
      if (n < length(chars)) {
        spaces <- which(chars[seq_len(n + 1L)] == " ")
        if (length(spaces)) n <- max(spaces) - 1L
      }
      lines <- c(lines, substr(remaining, 1L, n))
      remaining <- trimws(substring(remaining, n + 1L))
    }
    if (length(lines)) lines else ""
  }

  section_heading <- function(value) {
    for (line in wrap_cell(value, content_width / 1.35)) {
      if (y < 1.40) new_page()
      label(margin, y - 0.10, line, font = 2, cex = 1.35)
      y <<- y - 0.25
    }
    y <<- y - 0.08
  }

  paragraph <- function(value, section) {
    for (line in wrap_cell(value, content_width - 0.22)) {
      if (y < 1.18) {
        new_page()
        section_heading(paste(section, "(continued)"))
      }
      label(margin + 0.14, y - 0.08, line)
      y <<- y - 0.19
    }
    y <<- y - 0.05
  }

  summary <- report$summary
  provenance <- table(factor(x$missing$reason, levels = .trace_reasons))
  rows <- list(data.frame(
    section = "Merge summary",
    item = c("Join and keys", "Output size", "Missing output cells"),
    result = c(
      sprintf("The %s join used %d sources and joined on %s.",
              x$join, length(x$sources), paste(x$by, collapse = ", ")),
      sprintf("The merged output contains %d rows and %d measurement columns.", nrow(x$data), nrow(x$schema)),
      sprintf("Of %d missing cells, %d were already NA in their source and %d came from unmatched records.",
              nrow(x$missing), provenance[["original_na"]],
              provenance[["unmatched_record"]])
    )
  ))
  for (i in seq_len(nrow(summary))) {
    source <- summary$source[[i]]
    rows[[i + 1L]] <- data.frame(
      section = source,
      item = c("Original missingness", "MCAR", "MAR", "MNAR"),
      result = c(
        sprintf("The source had %d original NAs.", summary$original_na[i]),
        summary$MCAR[i], summary$MAR[i], summary$MNAR[i]
      )
    )
  }
  separator <- if (has_cairo || capabilities("aqua")) "\uFF1A " else ": "
  new_page()
  for (i in seq_along(rows)) {
    block <- rows[[i]]
    section <- if (i == 1L) "Merge summary" else paste("Dataset", block$section[1L])
    if (y < 2.0) new_page()
    section_heading(section)
    for (j in seq_len(nrow(block))) {
      if (block$item[j] %in% c("MCAR", "MAR", "MNAR")) {
        if (summary$original_na[i - 1L] == 0L) next
        value <- gsub(" by the association screen", "", block$result[j], fixed = TRUE)
        value <- gsub("Insufficient data for the association screen.",
                      "Insufficient data to assess MCAR.", value, fixed = TRUE)
        value <- gsub(" with this screen", " from the available data", value, fixed = TRUE)
        if (!duplicated(block$result)[j]) paragraph(value, section)
        next
      }
      paragraph(paste0(block$item[j], separator, block$result[j]), section)
    }
    y <- y - 0.26
  }
  if (nrow(chart)) {
    chart_left <- 4.15
    chart_width <- 5.45
    scale_x <- function(percent) chart_left + chart_width * percent / 100
    colors <- c("#277A9B", "#D58918")
    reason_labels <- c("Original NA", "Unmatched record")
    ticks <- seq(0, 100, 20)

    chart_page <- function(group) {
      new_page()
      section_heading("Missing output cells by variable")
      subtitle <- "Percent of merged cells for each bar."
      if (length(group)) {
        subtitle <- paste(paste(paste(by_time, group), collapse = ", "), subtitle, sep = "  |  ")
      }
      label(margin, 6.49, subtitle, color = muted)
      legend_x <- c(margin, margin + 1.55)
      graphics::rect(legend_x, 6.04, legend_x + 0.19, 6.19,
                     col = colors, border = NA)
      label(legend_x + 0.25, 6.12, reason_labels)
      label(scale_x(ticks), 5.67, paste0(ticks, "%"), color = muted, hjust = 0.5)
      label(10.45, 5.67, "Total", color = muted, hjust = 1)
      y <<- 5.40
    }

    previous_group <- NULL
    for (i in seq_len(nrow(chart))) {
      row <- chart[i, , drop = FALSE]
      group <- vapply(row[as.character(by_time)], as.character, character(1))
      name_lines <- wrap_cell(paste(row$source, row$variable, sep = " / "), 3.45)

      # Start each group on a new page and keep each bar with its label.
      row_height <- max(0.60, 0.20 * length(name_lines) + 0.16)
      if (!identical(group, previous_group) || y - row_height < 1.15) {
        chart_page(group)
      }
      previous_group <- group
      label(margin, y - 0.13 - 0.20 * (seq_along(name_lines) - 1L), name_lines)

      mid <- y - row_height / 2
      graphics::rect(scale_x(0), mid - 0.13, scale_x(100), mid + 0.13,
                     col = "#EDF2F6", border = NA)
      total <- "No cells"
      if (row$n_cells > 0L) {
        percentages <- 100 * c(row$original_na, row$unmatched_record) / row$n_cells
        ends <- cumsum(percentages)
        starts <- c(0, ends[1L])
        visible <- percentages > 0
        if (any(visible)) {
          graphics::rect(scale_x(starts[visible]), mid - 0.13,
                         scale_x(ends[visible]), mid + 0.13,
                         col = colors[visible], border = NA)
        }
        total <- sprintf("%.1f%%", row$pct_missing)
      }
      label(10.45, mid, total, hjust = 1)
      y <- y - row_height
    }
  }
  invisible(file)
}
