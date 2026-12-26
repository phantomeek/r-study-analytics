#!/usr/bin/env Rscript

# Анализ синтетического датасета успеваемости.
# Используются только базовые пакеты R: utils, stats и grDevices.

options(stringsAsFactors = FALSE)

root <- getwd()
if (!file.exists(file.path(root, "data", "students.csv"))) {
  stop("Запустите скрипт из корня проекта: Rscript R/analysis.R")
}

data_path <- file.path(root, "data", "students.csv")
output_dir <- file.path(root, "output")
assets_dir <- file.path(root, "docs", "assets")
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(assets_dir, recursive = TRUE, showWarnings = FALSE)

students <- read.csv(data_path, stringsAsFactors = FALSE, fileEncoding = "UTF-8")

required_columns <- c(
  "student_id", "group_id", "study_hours",
  "attendance_pct", "assignments_done", "score"
)
missing_columns <- setdiff(required_columns, names(students))
if (length(missing_columns) > 0L) {
  stop("В data/students.csv не хватает столбцов: ", paste(missing_columns, collapse = ", "))
}

numeric_columns <- c("study_hours", "attendance_pct", "assignments_done", "score")
for (column_name in numeric_columns) {
  students[[column_name]] <- suppressWarnings(as.numeric(students[[column_name]]))
  if (anyNA(students[[column_name]])) {
    stop("Столбец ", column_name, " должен содержать только числа")
  }
}

if (nrow(students) < 10L) stop("Для содержательного анализа нужно не менее 10 наблюдений")
if (anyDuplicated(students$student_id)) stop("student_id должен быть уникальным")
if (any(students$study_hours < 0 | students$study_hours > 40)) stop("study_hours вне диапазона 0–40")
if (any(students$attendance_pct < 0 | students$attendance_pct > 100)) stop("attendance_pct вне диапазона 0–100")
if (any(students$assignments_done < 0 | students$assignments_done > 12)) stop("assignments_done вне диапазона 0–12")
if (any(students$score < 0 | students$score > 100)) stop("score вне диапазона 0–100")

students$passed <- students$score >= 60
students$high_result <- students$score >= 80
students$at_risk <- students$score < 60 | students$attendance_pct < 70

groups <- do.call(rbind, lapply(sort(unique(students$group_id)), function(group_name) {
  part <- students[students$group_id == group_name, , drop = FALSE]
  data.frame(
    group_id = group_name,
    n = nrow(part),
    mean_score = mean(part$score),
    median_score = median(part$score),
    sd_score = if (nrow(part) > 1L) sd(part$score) else NA_real_,
    mean_hours = mean(part$study_hours),
    mean_attendance = mean(part$attendance_pct),
    pass_rate = mean(part$passed),
    high_rate = mean(part$high_result),
    at_risk_count = sum(part$at_risk)
  )
}))

model <- lm(score ~ study_hours + attendance_pct + assignments_done, data = students)
model_summary <- summary(model)
coefficients <- as.data.frame(coef(model_summary))
coefficients$term <- rownames(coefficients)
rownames(coefficients) <- NULL
names(coefficients) <- c("estimate", "std_error", "statistic", "p_value", "term")
coefficients <- coefficients[, c("term", "estimate", "std_error", "statistic", "p_value")]

risk_students <- students[students$at_risk, , drop = FALSE]
if (nrow(risk_students) > 0L) {
  risk_students$risk_reason <- ifelse(
    risk_students$score < 60 & risk_students$attendance_pct < 70,
    "Низкий балл и низкая посещаемость",
    ifelse(risk_students$score < 60, "Низкий балл", "Низкая посещаемость")
  )
  risk_students <- risk_students[order(risk_students$score, -risk_students$attendance_pct), ]
} else {
  risk_students$risk_reason <- character(0)
}
risk_students <- risk_students[, c(
  "student_id", "group_id", "study_hours", "attendance_pct",
  "assignments_done", "score", "risk_reason"
)]

metrics <- data.frame(
  metric = c(
    "students", "groups", "mean_score", "median_score", "sd_score",
    "pass_rate", "high_rate", "at_risk_count", "at_risk_rate",
    "mean_hours", "mean_attendance", "cor_hours_score",
    "cor_attendance_score", "model_r2", "model_adj_r2", "model_p_value"
  ),
  value = c(
    nrow(students), nrow(groups), mean(students$score), median(students$score),
    sd(students$score), mean(students$passed), mean(students$high_result),
    sum(students$at_risk), mean(students$at_risk), mean(students$study_hours),
    mean(students$attendance_pct), cor(students$study_hours, students$score),
    cor(students$attendance_pct, students$score), model_summary$r.squared,
    model_summary$adj.r.squared,
    pf(model_summary$fstatistic[1], model_summary$fstatistic[2],
       model_summary$fstatistic[3], lower.tail = FALSE)
  )
)

write.csv(metrics, file.path(output_dir, "metrics.csv"), row.names = FALSE, fileEncoding = "UTF-8")
write.csv(groups, file.path(output_dir, "groups.csv"), row.names = FALSE, fileEncoding = "UTF-8")
write.csv(coefficients, file.path(output_dir, "coefficients.csv"), row.names = FALSE, fileEncoding = "UTF-8")
write.csv(risk_students, file.path(output_dir, "risk_students.csv"), row.names = FALSE, fileEncoding = "UTF-8")
writeLines(capture.output(summary(model)), file.path(output_dir, "model_summary.txt"), useBytes = TRUE)

# ---- Графики в SVG ---------------------------------------------------------

group_names <- sort(unique(students$group_id))
base_palette <- c("#0F766E", "#2563EB", "#D97706", "#DC2626", "#7C3AED", "#0891B2")
group_palette <- rep(base_palette, length.out = length(group_names))
names(group_palette) <- group_names
point_colors <- unname(group_palette[students$group_id])

ink <- "#102A43"
muted <- "#52667A"
grid_color <- "#D9E2EC"

# 1. Подготовка и итоговый балл
svg(file.path(assets_dir, "score_vs_hours.svg"), width = 10, height = 5.8, bg = "#FFFFFF", pointsize = 12)
par(mar = c(5.4, 4.8, 3.8, 1.6), las = 1, family = "sans", col.axis = muted, col.lab = ink)
plot(
  students$study_hours, students$score,
  type = "n", xlim = c(0, 26), ylim = c(30, 100),
  xlab = "Часов самостоятельной подготовки в неделю",
  ylab = "Итоговый балл", main = "", bty = "l", axes = FALSE
)
grid(nx = NA, ny = NULL, col = grid_color, lty = 1)
axis(1, at = seq(0, 25, 5), col.axis = muted, col = grid_color)
axis(2, at = seq(30, 100, 10), col.axis = muted, col = grid_color)
points(
  students$study_hours, students$score,
  pch = 21, cex = 1.45, bg = point_colors, col = "#FFFFFF", lwd = 1.3
)
trend <- lm(score ~ study_hours, data = students)
abline(trend, col = ink, lwd = 2.6, lty = 2)
title(main = "Больше самостоятельной работы — выше результат", adj = 0, line = 1.6, cex.main = 1.15, font.main = 2, col.main = ink)
mtext("Каждая точка — студент. Пунктир — линейный тренд.", side = 3, line = 0.35, adj = 0, cex = 0.82, col = muted)
legend(
  "topleft", legend = sprintf("%s (%d)", group_names, as.integer(table(students$group_id)[group_names])),
  pt.bg = group_palette, pch = 21, col = "#FFFFFF", pt.cex = 1.4,
  bty = "n", text.col = ink, cex = 0.92, inset = c(0.01, 0.02)
)
dev.off()

# 2. Средний балл по группам
svg(file.path(assets_dir, "group_scores.svg"), width = 10, height = 5.8, bg = "#FFFFFF", pointsize = 12)
par(mar = c(4.8, 4.8, 3.8, 1.6), las = 1, family = "sans", col.axis = muted, col.lab = ink)
bar_positions <- barplot(
  groups$mean_score,
  names.arg = groups$group_id,
  ylim = c(0, 100), col = group_palette[groups$group_id], border = NA,
  space = 0.72, width = 0.62, axes = FALSE, ylab = "Средний балл",
  xlab = "Учебная группа"
)
axis(2, at = seq(0, 100, 20), col = muted, col.axis = muted)
abline(h = c(60, 80), col = c("#DC2626", "#0F766E"), lty = c(2, 3), lwd = 1.5)
sem <- groups$sd_score / sqrt(groups$n)
arrows(
  bar_positions, groups$mean_score - sem,
  bar_positions, groups$mean_score + sem,
  angle = 90, code = 3, length = 0.045, lwd = 1.7, col = ink
)
text(bar_positions, groups$mean_score + sem + 3.2, labels = sprintf("%.1f", groups$mean_score), cex = 0.93, col = ink, font = 2)
title(main = "Средний результат по группам", adj = 0, line = 1.6, cex.main = 1.15, font.main = 2, col.main = ink)
mtext("Столбец — среднее, усы — стандартная ошибка среднего. Красная линия: порог 60.", side = 3, line = 0.35, adj = 0, cex = 0.82, col = muted)
dev.off()

# 3. Посещаемость и зона риска
svg(file.path(assets_dir, "attendance_vs_score.svg"), width = 10, height = 5.8, bg = "#FFFFFF", pointsize = 12)
par(mar = c(5.4, 4.8, 3.8, 1.6), las = 1, family = "sans", col.axis = muted, col.lab = ink)
plot(
  students$attendance_pct, students$score,
  type = "n", xlim = c(50, 102), ylim = c(30, 100),
  xlab = "Посещаемость, %", ylab = "Итоговый балл",
  bty = "l", axes = FALSE
)
grid(nx = NA, ny = NULL, col = grid_color, lty = 1)
axis(1, at = seq(50, 100, 10), col = muted, col.axis = muted)
axis(2, at = seq(30, 100, 10), col = muted, col.axis = muted)
rect(50, 30, 70, 100, col = "#FDECEC", border = NA)
rect(70, 30, 102, 60, col = "#FDECEC", border = NA)
points(
  students$attendance_pct, students$score,
  pch = 21, cex = 1.45,
  bg = ifelse(students$at_risk, "#DC2626", point_colors), col = "#FFFFFF", lwd = 1.3
)
abline(v = 70, h = 60, col = "#B91C1C", lty = 2, lwd = 1.4)
text(51.2, 32.3, "Зона риска", adj = c(0, 0), col = "#B91C1C", font = 2, cex = 0.9)
title(main = "Посещаемость помогает заметить риск заранее", adj = 0, line = 1.6, cex.main = 1.15, font.main = 2, col.main = ink)
mtext("Красная область и точки — балл ниже 60 или посещаемость ниже 70%.", side = 3, line = 0.35, adj = 0, cex = 0.82, col = muted)
dev.off()

message(sprintf(
  "Готово: %d студентов, %d групп, средний балл %.1f, R² = %.2f.",
  nrow(students), nrow(groups), mean(students$score), model_summary$r.squared
))

