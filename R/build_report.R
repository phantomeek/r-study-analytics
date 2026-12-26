#!/usr/bin/env Rscript

# Собирает автономную HTML-страницу отчёта из результатов analysis.R.
# Дополнительные R-пакеты не требуются.

options(stringsAsFactors = FALSE)

root <- getwd()
if (!file.exists(file.path(root, "report", "template.html"))) {
  stop("Запустите скрипт из корня проекта: Rscript R/build_report.R")
}

output_dir <- file.path(root, "output")
template_path <- file.path(root, "report", "template.html")
report_path <- file.path(root, "docs", "index.html")

required_outputs <- c(
  "metrics.csv", "groups.csv", "coefficients.csv", "risk_students.csv",
  file.path("..", "docs", "assets", "score_vs_hours.svg"),
  file.path("..", "docs", "assets", "group_scores.svg"),
  file.path("..", "docs", "assets", "attendance_vs_score.svg")
)
missing_outputs <- required_outputs[!file.exists(file.path(output_dir, required_outputs))]
if (length(missing_outputs) > 0L) {
  stop("Сначала выполните Rscript R/analysis.R. Не найдено: ", paste(missing_outputs, collapse = ", "))
}

metrics_raw <- read.csv(file.path(output_dir, "metrics.csv"), stringsAsFactors = FALSE, fileEncoding = "UTF-8")
groups <- read.csv(file.path(output_dir, "groups.csv"), stringsAsFactors = FALSE, fileEncoding = "UTF-8")
coefficients <- read.csv(file.path(output_dir, "coefficients.csv"), stringsAsFactors = FALSE, fileEncoding = "UTF-8")
risk_students <- read.csv(file.path(output_dir, "risk_students.csv"), stringsAsFactors = FALSE, fileEncoding = "UTF-8")
metrics <- setNames(as.numeric(metrics_raw$value), metrics_raw$metric)

esc <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x <- gsub('"', "&quot;", x, fixed = TRUE)
  x
}

fmt <- function(x, digits = 1L) {
  formatC(x, format = "f", digits = digits, decimal.mark = ",")
}

pct <- function(x, digits = 1L) paste0(fmt(x * 100, digits), "%")

signed <- function(x, digits = 2L) paste0(ifelse(x >= 0, "+", ""), fmt(x, digits))

metric_value <- function(name) {
  if (!name %in% names(metrics)) stop("В metrics.csv нет показателя ", name)
  unname(metrics[[name]])
}

group_rows <- paste(vapply(seq_len(nrow(groups)), function(i) {
  row <- groups[i, ]
  bar_width <- max(2, min(100, row$mean_score))
  sprintf(
    paste0(
      '<tr><td><span class="group-dot" style="background:%s"></span><strong>%s</strong></td>',
      '<td>%d</td><td><div class="score-cell"><span>%s</span><span class="score-bar"><i style="width:%s%%"></i></span></div></td>',
      '<td>%s</td><td>%s%%</td><td>%s</td><td>%s</td><td>%d</td></tr>'
    ),
    c("#0F766E", "#2563EB", "#D97706")[(i - 1L) %% 3L + 1L],
    esc(row$group_id), as.integer(row$n), fmt(row$mean_score), fmt(bar_width, 0),
    fmt(row$median_score), fmt(row$mean_attendance), pct(row$pass_rate),
    pct(row$high_rate), as.integer(row$at_risk_count)
  )
}, character(1)), collapse = "\n")

term_labels <- c(
  "(Intercept)" = "Свободный член",
  "study_hours" = "Часы самостоятельной подготовки",
  "attendance_pct" = "Посещаемость, процентные пункты",
  "assignments_done" = "Выполненные работы"
)

coefficient_rows <- paste(vapply(seq_len(nrow(coefficients)), function(i) {
  row <- coefficients[i, ]
  label <- if (row$term %in% names(term_labels)) term_labels[[row$term]] else row$term
  p_text <- if (row$p_value < 0.001) "&lt; 0,001" else fmt(row$p_value, 3L)
  significance <- if (row$p_value < 0.05) '<span class="sig sig-yes">значим</span>' else '<span class="sig sig-no">не значим</span>'
  sprintf(
    '<tr><td>%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s</td><td>%s</td></tr>',
    esc(label), signed(row$estimate), fmt(row$std_error, 2L), fmt(row$statistic, 2L), p_text, significance
  )
}, character(1)), collapse = "\n")

if (nrow(risk_students) > 0L) {
  risk_rows <- paste(vapply(seq_len(nrow(risk_students)), function(i) {
    row <- risk_students[i, ]
    sprintf(
      '<tr><td><code>%s</code></td><td>%s</td><td class="num">%s</td><td class="num">%s%%</td><td class="num">%d</td><td class="num"><strong>%s</strong></td><td>%s</td></tr>',
      esc(row$student_id), esc(row$group_id), fmt(row$study_hours), fmt(row$attendance_pct),
      as.integer(row$assignments_done), fmt(row$score), esc(row$risk_reason)
    )
  }, character(1)), collapse = "\n")
} else {
  risk_rows <- '<tr><td colspan="7" class="empty-row">В выборке нет студентов из зоны риска.</td></tr>'
}

best_group <- groups[which.max(groups$mean_score), ]
lowest_group <- groups[which.min(groups$mean_score), ]
coefficient_map <- setNames(coefficients$estimate, coefficients$term)
model_p <- metric_value("model_p_value")

values <- list(
  R_VERSION = esc(R.version.string),
  STUDENTS = as.character(as.integer(metric_value("students"))),
  GROUPS = as.character(as.integer(metric_value("groups"))),
  MEAN_SCORE = fmt(metric_value("mean_score")),
  MEDIAN_SCORE = fmt(metric_value("median_score")),
  PASS_RATE = pct(metric_value("pass_rate")),
  HIGH_RATE = pct(metric_value("high_rate")),
  RISK_COUNT = as.character(as.integer(metric_value("at_risk_count"))),
  RISK_RATE = pct(metric_value("at_risk_rate")),
  MEAN_HOURS = fmt(metric_value("mean_hours")),
  MEAN_ATTENDANCE = fmt(metric_value("mean_attendance")),
  COR_HOURS = fmt(metric_value("cor_hours_score"), 2L),
  COR_ATTENDANCE = fmt(metric_value("cor_attendance_score"), 2L),
  R2_PCT = pct(metric_value("model_r2")),
  ADJ_R2_PCT = pct(metric_value("model_adj_r2")),
  MODEL_P = if (model_p < 0.001) "&lt; 0,001" else fmt(model_p, 3L),
  HOURS_BETA = signed(coefficient_map[["study_hours"]]),
  ATTENDANCE_BETA = signed(coefficient_map[["attendance_pct"]]),
  ASSIGNMENTS_BETA = signed(coefficient_map[["assignments_done"]]),
  BEST_GROUP = esc(best_group$group_id),
  BEST_GROUP_SCORE = fmt(best_group$mean_score),
  LOWEST_GROUP = esc(lowest_group$group_id),
  LOWEST_GROUP_SCORE = fmt(lowest_group$mean_score),
  GROUP_ROWS = group_rows,
  COEFFICIENT_ROWS = coefficient_rows,
  RISK_ROWS = risk_rows
)

html <- paste(readLines(template_path, encoding = "UTF-8", warn = FALSE), collapse = "\n")
for (token in names(values)) {
  html <- gsub(paste0("{{", token, "}}"), values[[token]], html, fixed = TRUE, useBytes = TRUE)
}

placeholders_left <- unique(regmatches(html, gregexpr("\\{\\{[A-Z0-9_]+\\}\\}", html))[[1]])
if (length(placeholders_left) > 0L) {
  stop("В шаблоне остались незаполненные метки: ", paste(placeholders_left, collapse = ", "))
}

dir.create(dirname(report_path), recursive = TRUE, showWarnings = FALSE)
writeLines(html, report_path, useBytes = TRUE)
message("Отчёт собран: docs/index.html")

