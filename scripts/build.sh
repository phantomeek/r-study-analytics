#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

mkdir -p output docs/assets docs/diagrams

render_diagrams() {
  if command -v plantuml >/dev/null 2>&1; then
    plantuml -charset UTF-8 -tsvg -o "$ROOT/docs/diagrams" "$ROOT"/diagrams/*.puml
    return
  fi

  local jar="$ROOT/../инструменты/plantuml/plantuml.jar"
  if [[ -f "$jar" ]] && command -v java >/dev/null 2>&1; then
    java -jar "$jar" -charset UTF-8 -tsvg -o "$ROOT/docs/diagrams" "$ROOT"/diagrams/*.puml
    return
  fi

  echo "PlantUML не найден. Установите Java + PlantUML или положите plantuml.jar рядом с проектом." >&2
  return 1
}

echo "[1/3] Рендер диаграмм PlantUML"
render_diagrams

echo "[2/3] Анализ данных на R"
Rscript "$ROOT/R/analysis.R"

echo "[3/3] Сборка HTML-отчёта"
Rscript "$ROOT/R/build_report.R"

echo "Готово: docs/index.html"

