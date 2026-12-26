#!/usr/bin/env Rscript

# Автономные проверки без testthat и других внешних пакетов.

options(stringsAsFactors = FALSE)

root <- getwd()
if (!file.exists(file.path(root, "data", "students.csv"))) {
  stop("Запустите проверки из корня проекта: Rscript tests/run_tests.R")
}

checks <- 0L
check <- function(condition, description) {
  if (!isTRUE(condition)) stop("FAIL: ", description, call. = FALSE)
  checks <<- checks + 1L
  cat("  OK  ", description, "\n", sep = "")
}

cat("Проверка исходных данных\n")
students <- read.csv(file.path(root, "data", "students.csv"), fileEncoding = "UTF-8")
check(nrow(students) == 60L, "в датасете 60 наблюдений")
check(identical(names(students), c("student_id", "group_id", "study_hours", "attendance_pct", "assignments_done", "score")), "структура CSV соответствует контракту")
check(!anyDuplicated(students$student_id), "идентификаторы студентов уникальны")
check(all(students$score >= 0 & students$score <= 100), "баллы находятся в диапазоне 0–100")
check(all(students$attendance_pct >= 0 & students$attendance_pct <= 100), "посещаемость находится в диапазоне 0–100")

cat("Проверка результатов анализа\n")
required_files <- c(
  "output/metrics.csv", "output/groups.csv", "output/coefficients.csv",
  "output/risk_students.csv", "output/model_summary.txt",
  "docs/index.html",
  "docs/assets/score_vs_hours.svg", "docs/assets/group_scores.svg",
  "docs/assets/attendance_vs_score.svg",
  "docs/diagrams/architecture.svg", "docs/diagrams/sequence.svg"
)
for (relative_path in required_files) {
  check(file.exists(file.path(root, relative_path)), paste("существует", relative_path))
}

metrics_raw <- read.csv(file.path(root, "output", "metrics.csv"), fileEncoding = "UTF-8")
metrics <- setNames(as.numeric(metrics_raw$value), metrics_raw$metric)
groups <- read.csv(file.path(root, "output", "groups.csv"), fileEncoding = "UTF-8")
coefficients <- read.csv(file.path(root, "output", "coefficients.csv"), fileEncoding = "UTF-8")
risk <- read.csv(file.path(root, "output", "risk_students.csv"), fileEncoding = "UTF-8")

check(metrics[["students"]] == nrow(students), "число студентов согласовано с исходником")
check(metrics[["groups"]] == length(unique(students$group_id)), "число групп согласовано с исходником")
check(metrics[["pass_rate"]] >= 0 && metrics[["pass_rate"]] <= 1, "доля успевающих находится в диапазоне 0–1")
check(metrics[["model_r2"]] > 0.30 && metrics[["model_r2"]] <= 1, "линейная модель объясняет содержательную долю дисперсии")
check(abs(sum(groups$n) - nrow(students)) < 1e-9, "групповые численности складываются в общий размер выборки")
check(nrow(coefficients) == 4L, "регрессия содержит свободный член и три фактора")
check(all(is.finite(coefficients$estimate)), "все коэффициенты модели конечны")
check(nrow(risk) == metrics[["at_risk_count"]], "таблица риска совпадает со сводной метрикой")
check(all(risk$score < 60 | risk$attendance_pct < 70), "в таблицу риска попали только подходящие студенты")

cat("Проверка HTML и SVG\n")
html <- paste(readLines(file.path(root, "docs", "index.html"), encoding = "UTF-8", warn = FALSE), collapse = "\n")
check(!grepl("{{", html, fixed = TRUE), "в готовом HTML не осталось шаблонных меток")
check(grepl("Учебная аналитика", html, fixed = TRUE), "в HTML есть заголовок отчёта")
check(grepl("assets/score_vs_hours.svg", html, fixed = TRUE), "HTML ссылается на график рассеяния")
check(grepl("diagrams/architecture.svg", html, fixed = TRUE), "HTML ссылается на диаграмму PlantUML")

svg_files <- list.files(file.path(root, "docs"), pattern = "\\.svg$", recursive = TRUE, full.names = TRUE)
check(length(svg_files) == 5L, "сформированы три графика R и две диаграммы PlantUML")
for (svg_file in svg_files) {
  svg_text <- paste(readLines(svg_file, encoding = "UTF-8", warn = FALSE), collapse = "\n")
  check(grepl("<svg", svg_text, fixed = TRUE) && nchar(svg_text) > 1000L, paste("корректный SVG:", basename(svg_file)))
}

cat("Проверка исходников PlantUML\n")
for (name in c("architecture.puml", "sequence.puml")) {
  puml <- paste(readLines(file.path(root, "diagrams", name), encoding = "UTF-8", warn = FALSE), collapse = "\n")
  check(grepl("@startuml", puml, fixed = TRUE) && grepl("@enduml", puml, fixed = TRUE), paste("закрытый PlantUML-файл:", name))
}

cat(sprintf("\nВсе проверки пройдены: %d\n", checks))

