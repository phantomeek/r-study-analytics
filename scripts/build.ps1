$ErrorActionPreference = "Stop"

$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$outputDir = Join-Path $root "output"
$assetsDir = Join-Path $root "docs\assets"
$diagramsOut = Join-Path $root "docs\diagrams"
$diagramsSource = Join-Path $root "diagrams"

New-Item -ItemType Directory -Force -Path $outputDir, $assetsDir, $diagramsOut | Out-Null

function Find-Rscript {
  $command = Get-Command Rscript.exe -ErrorAction SilentlyContinue
  if ($command) { return $command.Source }

  $rRoot = "C:\Program Files\R"
  if (Test-Path -LiteralPath $rRoot) {
    $candidate = Get-ChildItem -LiteralPath $rRoot -Directory |
      Sort-Object Name -Descending |
      ForEach-Object { Join-Path $_.FullName "bin\Rscript.exe" } |
      Where-Object { Test-Path -LiteralPath $_ } |
      Select-Object -First 1
    if ($candidate) { return $candidate }
  }

  throw "Rscript.exe не найден. Установите R с https://cran.r-project.org/"
}

function Invoke-PlantUml {
  $files = Get-ChildItem -LiteralPath $diagramsSource -Filter "*.puml" -File | Select-Object -ExpandProperty FullName
  if (-not $files) { throw "В папке diagrams нет .puml файлов" }

  $command = Get-Command plantuml -ErrorAction SilentlyContinue
  if ($command) {
    & $command.Source -charset UTF-8 -tsvg -o $diagramsOut @files
    if ($LASTEXITCODE -ne 0) { throw "PlantUML завершился с ошибкой" }
    return
  }

  $plantUmlRoot = Join-Path (Split-Path $root -Parent) "инструменты\plantuml"
  $jar = Join-Path $plantUmlRoot "plantuml.jar"
  if (-not (Test-Path -LiteralPath $jar)) {
    throw "plantuml.jar не найден: $jar"
  }

  $localJava = Get-ChildItem -LiteralPath $plantUmlRoot -Recurse -Filter "java.exe" -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Directory.Name -eq "bin" } |
    Select-Object -First 1
  $systemJava = Get-Command java.exe -ErrorAction SilentlyContinue
  if ($localJava) {
    $java = $localJava.FullName
  } elseif ($systemJava) {
    $java = $systemJava.Source
  } else {
    throw "Java не найдена. Нужна Java 17+ для запуска plantuml.jar"
  }

  & $java -jar $jar -charset UTF-8 -tsvg -o $diagramsOut @files
  if ($LASTEXITCODE -ne 0) { throw "PlantUML завершился с ошибкой" }
}

Write-Host "[1/3] Рендер диаграмм PlantUML"
Invoke-PlantUml

$rscript = Find-Rscript

# В R для Windows локаль C.UTF-8 не поддерживается. Явная UTF-8-локаль
# сохраняет русский текст в CSV, HTML и подписях SVG.
$oldLocales = @{
  LANG = $env:LANG
  LC_ALL = $env:LC_ALL
  LC_CTYPE = $env:LC_CTYPE
}
$env:LANG = "English_United States.utf8"
$env:LC_ALL = "English_United States.utf8"
$env:LC_CTYPE = "English_United States.utf8"

Push-Location $root
try {
  # Относительные пути не искажают кириллицу при передаче в Rscript в Windows.
  Write-Host "[2/3] Анализ данных на R"
  & $rscript "R/analysis.R"
  if ($LASTEXITCODE -ne 0) { throw "R/analysis.R завершился с ошибкой" }

  Write-Host "[3/3] Сборка HTML-отчёта"
  & $rscript "R/build_report.R"
  if ($LASTEXITCODE -ne 0) { throw "R/build_report.R завершился с ошибкой" }
} finally {
  Pop-Location
  foreach ($name in $oldLocales.Keys) {
    if ($null -eq $oldLocales[$name]) {
      Remove-Item "Env:$name" -ErrorAction SilentlyContinue
    } else {
      Set-Item "Env:$name" $oldLocales[$name]
    }
  }
}

Write-Host "Готово: docs\index.html"

