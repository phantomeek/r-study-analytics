# r-study-analytics

Учебный мини-проект на языке **R** с диаграммами **PlantUML** и автоматической публикацией отчёта на **GitHub Pages**.

[![CI](https://github.com/phantomeek/r-study-analytics/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/phantomeek/r-study-analytics/actions/workflows/ci.yml)
[![Deploy GitHub Pages](https://github.com/phantomeek/r-study-analytics/actions/workflows/pages.yml/badge.svg?branch=main)](https://github.com/phantomeek/r-study-analytics/actions/workflows/pages.yml)

**Открыть готовый отчёт:** https://phantomeek.github.io/r-study-analytics/

![Превью отчёта](docs/preview.png)

## О проекте

Проект исследует синтетический датасет успеваемости 60 студентов из трёх групп. Скрипт на R рассчитывает описательные статистики, корреляции и множественную линейную регрессию, строит три SVG-графика и собирает адаптивный HTML-отчёт без внешних R-пакетов.

PlantUML описывает архитектуру решения и сценарий CI/CD. GitHub Actions пересобирает проект при каждом push или pull request, запускает 37 проверок и публикует каталог `docs/` на GitHub Pages.

## Что демонстрирует проект

| Требование | Реализация |
|---|---|
| Git / GitHub | Публичный репозиторий, осмысленная история коммитов, README и лицензия MIT |
| Язык R | `R/analysis.R`, `R/build_report.R`, автономные тесты и визуализация |
| PlantUML | Две исходные диаграммы в `diagrams/*.puml` и готовые SVG в `docs/diagrams/` |
| Развёртывание | GitHub Actions + GitHub Pages, сайт обновляется после push в `main` |
| Воспроизводимость | Один скрипт сборки для Windows и Linux, фиксированный CSV, автоматические проверки |

## Результаты анализа

- 60 студентов, 3 группы, 10 студентов в зоне риска.
- Средний балл — 76,1 из 100.
- Корреляция подготовки и балла — 0,77.
- Модель объясняет 76,9% дисперсии итогового балла.
- Регрессоры `study_hours`, `attendance_pct` и `assignments_done` значимы при уровне 0,001.

Подробные числа, таблицы, графики и оговорки находятся в [HTML-отчёте](https://phantomeek.github.io/r-study-analytics/).

## Структура репозитория

```text
r-study-analytics/
├── .github/workflows/
│   ├── ci.yml                   # сборка и проверки
│   └── pages.yml                # публикация на GitHub Pages
├── R/
│   ├── analysis.R               # расчёты и графики
│   └── build_report.R           # генерация HTML
├── data/students.csv            # синтетический датасет
├── diagrams/
│   ├── architecture.puml        # диаграмма компонентов
│   └── sequence.puml            # диаграмма последовательности
├── docs/                        # готовый сайт и SVG
├── report/template.html         # шаблон отчёта
├── scripts/
│   ├── build.ps1                # сборка в Windows
│   └── build.sh                 # сборка в Linux/macOS
├── tests/run_tests.R            # 37 автономных проверок
├── LICENSE
└── README.md
```

## Запуск локально

Нужны:

- R 4.2 или новее;
- Java 17 или новее;
- PlantUML Command Line или `plantuml.jar`.

В этом рабочем пространстве Java и PlantUML уже лежат в `../инструменты/plantuml/`, а `scripts/build.ps1` находит их автоматически.

### Windows PowerShell

Из корня проекта:

```powershell
.\scripts\build.ps1
Rscript tests\run_tests.R
```

### Linux, macOS, GitHub Actions

```bash
bash scripts/build.sh
Rscript tests/run_tests.R
```

Готовый отчёт открывается по пути `docs/index.html`. Промежуточные CSV и текстовая сводка модели создаются в игнорируемом Git каталоге `output/`.

## PlantUML

Исходники диаграмм:

- `diagrams/architecture.puml` — компоненты, данные, R-скрипты, GitHub Actions и Pages;
- `diagrams/sequence.puml` — последовательность шагов после push или pull request.

Ручной рендер:

```bash
java -jar ../инструменты/plantuml/plantuml.jar -charset UTF-8 -tsvg \
  -o docs/diagrams diagrams/*.puml
```

На GitHub Actions PlantUML устанавливается командой `apt-get install plantuml`.

## GitHub Actions и GitHub Pages

1. `CI` запускается на push в `main`, pull request и вручную. Он собирает проект, запускает проверки и сохраняет сайт как артефакт.
2. `Deploy GitHub Pages` запускается на push в `main` и вручную. Он пересобирает `docs/`, проверяет результат и публикует его.
3. В настройках репозитория должен быть выбран источник Pages **GitHub Actions**.

Workflow `pages.yml` вызывает `actions/configure-pages@v5` с `enablement: true`, поэтому сайт создаётся автоматически при наличии прав у `GITHUB_TOKEN`.

## Данные и ограничения

- `data/students.csv` полностью синтетический. Идентификаторы `S01…S60` не относятся к реальным людям.
- Регрессия показывает статистические связи внутри учебной выборки и не доказывает причинность.
- 60 наблюдений достаточно для демонстрации методики, но мало для выводов о реальном образовательном процессе.
- Проект намеренно использует только базовые пакеты R, чтобы сборка не зависела от CRAN и работала одинаково локально и в CI.

## Лицензия

[MIT](LICENSE)

