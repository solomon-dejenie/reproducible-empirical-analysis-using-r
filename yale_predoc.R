#!/usr/bin/env Rscript

# =============================================================================
# YALE PRE-DOCTORAL FELLOWSHIP — REPRODUCIBLE R CODING SAMPLE
# Public Debt, Interest Burdens, and Private-Sector Credit in Sub-Saharan Africa
#
# Author:        Solomon Dejenie
# Study period:  2000–2023
# Data source:   World Bank World Development Indicators (WDI), public API
# Outcome:       Domestic credit to private sector (% of GDP)
# Exposures:     Central government debt (% GDP); interest payments (% revenue)
# Estimator:     Two-way fixed effects (country and year), country-clustered SEs
#
# Two research priorities are built into this script:
#   (1) SAMPLE TRANSPARENCY. The initial country-year panel and the final
#       complete-case regression sample are different objects. Both are
#       computed from the data at run time, reported side by side, and traced
#       step by step (outputs/tables/sample_flow.csv and related files).
#   (2) SMALL-CLUSTER INFERENCE. The regression sample contains few countries,
#       so conventional cluster-robust inference is fragile. The script
#       documents the cluster count, uses t(G-1) reference intervals instead of
#       normal approximations, and adds a wild cluster bootstrap as a robustness
#       extension. Nothing is presented as completed unless it actually ran:
#       every inference row carries a `status` field.
#
# Repository layout (all paths are relative to the project root):
#   yale_predoc.R              this script
#   data/raw/                  indicator-level downloads and country metadata
#   data/processed/            analysis-ready panel and estimation sample
#   outputs/tables|figures|diagnostics|logs/
#   docs/                      methodology and research notes (hand-written)
#
# Run from the project root:
#   Rscript yale_predoc.R              (or source("yale_predoc.R") in R)
# Dependencies: source("requirements.R") once, or renv::restore().
# Requires R >= 4.1 (native pipe).
# =============================================================================

# -----------------------------------------------------------------------------
# 0. Configuration, paths, logging, packages
# -----------------------------------------------------------------------------
options(stringsAsFactors = FALSE, scipen = 999)

CFG <- list(
  start_year       = 2000L,
  end_year         = 2023L,
  region_code      = "SSF",   # World Bank Sub-Saharan Africa region code
  api_root         = "https://api.worldbank.org/v2",
  api_timeout_sec  = 90,
  api_max_tries    = 4L,
  seed             = 42L,
  verification_tol = 1e-8,

  # Raw-data handling. TRUE re-uses files in data/raw/ when present, so reruns
  # are reproducible and work offline. Set FALSE (or delete data/raw/*.csv) to
  # refresh from the API; the manifest records which source each run used.
  use_cached_raw   = TRUE,
  auto_install     = FALSE,   # FALSE: stop and point to requirements.R / renv

  # Small-cluster inference
  small_cluster_threshold = 30L,   # warn when the cluster count G is below this
  run_wild_bootstrap      = TRUE,
  boot_reps               = 9999L,
  boot_weights            = c("rademacher", "webb"),

  # Sample sizes reported in earlier drafts. They are NOT used in any
  # computation; they are compared with this run so stale numbers in the
  # README or write-up are caught (see sample_prior_report_check.csv).
  prior_reported = list(
    panel_countries      = 48L,
    panel_obs            = 1152L,
    estimation_countries = 11L,
    estimation_obs       = 107L
  )
)
set.seed(CFG$seed)

find_project_root <- function() {
  args <- commandArgs(trailingOnly = FALSE)
  file_arg <- sub("^--file=", "", args[grepl("^--file=", args)])
  if (length(file_arg) && nzchar(file_arg[1L])) {
    return(normalizePath(dirname(file_arg[1L]), winslash = "/", mustWork = TRUE))
  }
  normalizePath(getwd(), winslash = "/", mustWork = TRUE)
}

PROJECT_ROOT <- find_project_root()
DATA_RAW     <- file.path(PROJECT_ROOT, "data", "raw")
DATA_PROC    <- file.path(PROJECT_ROOT, "data", "processed")
OUTPUT_ROOT  <- file.path(PROJECT_ROOT, "outputs")
DIRS <- c(
  DATA_RAW, DATA_PROC,
  file.path(OUTPUT_ROOT, "tables"),
  file.path(OUTPUT_ROOT, "figures"),
  file.path(OUTPUT_ROOT, "diagnostics"),
  file.path(OUTPUT_ROOT, "logs"),
  file.path(PROJECT_ROOT, "docs")
)
invisible(lapply(DIRS, dir.create, recursive = TRUE, showWarnings = FALSE))

LOG_FILE <- file.path(OUTPUT_ROOT, "logs", "yale_predoc_run.log")
if (file.exists(LOG_FILE)) invisible(file.remove(LOG_FILE))  # one log per run

log_msg <- function(level = "INFO", ..., .sep = "") {
  stamp <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
  line <- sprintf("[%s] %-5s %s", stamp, level, paste0(..., collapse = .sep))
  message(line)
  cat(line, "\n", file = LOG_FILE, append = TRUE)
  invisible(line)
}

# Every file the run writes is registered, so the run summary lists what was
# actually produced rather than a hand-maintained list.
OUTPUT_FILES <- character()
rel_path <- function(path) substring(path, nchar(PROJECT_ROOT) + 2L)
register_output <- function(path) {
  OUTPUT_FILES <<- unique(c(OUTPUT_FILES, rel_path(path)))
  invisible(path)
}
write_table <- function(x, name, dir = file.path(OUTPUT_ROOT, "tables")) {
  path <- file.path(dir, name)
  readr::write_csv(x, path)
  register_output(path)
}
write_json_file <- function(x, name, dir = file.path(OUTPUT_ROOT, "diagnostics")) {
  path <- file.path(dir, name)
  jsonlite::write_json(x, path, auto_unbox = TRUE, pretty = TRUE, na = "null")
  register_output(path)
}
save_figure <- function(plot, name, width, height) {
  path <- file.path(OUTPUT_ROOT, "figures", name)
  ggplot2::ggsave(path, plot, width = width, height = height, dpi = 320)
  register_output(path)
}

required_packages <- c(
  "httr2", "jsonlite", "dplyr", "tidyr", "purrr",
  "readr", "fixest", "ggplot2", "tibble", "rlang"
)
missing_pkgs <- required_packages[
  !vapply(required_packages, requireNamespace, logical(1), quietly = TRUE)
]
if (length(missing_pkgs)) {
  if (isTRUE(CFG$auto_install)) {
    install.packages(missing_pkgs, repos = "https://cloud.r-project.org")
    missing_pkgs <- required_packages[
      !vapply(required_packages, requireNamespace, logical(1), quietly = TRUE)
    ]
  }
  if (length(missing_pkgs)) {
    stop("Missing packages: ", paste(missing_pkgs, collapse = ", "),
         ". Run source('requirements.R') or renv::restore(), then rerun.",
         call. = FALSE)
  }
}
suppressPackageStartupMessages({
  library(httr2)
  library(jsonlite)
  library(dplyr)
  library(tidyr)
  library(purrr)
  library(readr)
  library(fixest)
  library(ggplot2)
  library(tibble)
})

log_msg("INFO", "Environment initialized.")
log_msg("INFO", "Project root: ", PROJECT_ROOT)
log_msg("INFO", "R version: ", as.character(getRversion()))
log_msg("INFO", "Platform: ", R.version$platform)

# -----------------------------------------------------------------------------
# 1. Research specification
# -----------------------------------------------------------------------------
INDICATORS <- c(
  private_credit_gdp        = "FS.AST.PRVT.GD.ZS",
  central_gov_debt_gdp      = "GC.DOD.TOTL.GD.ZS",
  interest_payments_revenue = "GC.XPN.INTP.RV.ZS",
  gdp_growth                = "NY.GDP.MKTP.KD.ZG",
  inflation                 = "FP.CPI.TOTL.ZG",
  tax_revenue_gdp           = "GC.TAX.TOTL.GD.ZS"
)

LABELS <- c(
  private_credit_gdp        = "Domestic credit to private sector (% GDP)",
  central_gov_debt_gdp      = "Central government debt (% GDP)",
  interest_payments_revenue = "Interest payments (% revenue)",
  gdp_growth                = "GDP growth (annual %)",
  inflation                 = "Inflation, consumer prices (annual %)",
  tax_revenue_gdp           = "Tax revenue (% GDP)"
)

OUTCOME            <- "private_credit_gdp"
MAIN_EXPOSURE      <- "central_gov_debt_gdp"
SECONDARY_EXPOSURE <- "interest_payments_revenue"
CONTROLS           <- c("gdp_growth", "inflation", "tax_revenue_gdp")
FOCAL_TERMS        <- c(MAIN_EXPOSURE, SECONDARY_EXPOSURE)
MODEL_TERMS        <- c(FOCAL_TERMS, CONTROLS)
JOIN_KEYS          <- c("iso3", "year")
CLUSTER_VAR        <- "iso3"
FE_VARS            <- c("iso3", "year")

PALETTE <- list(
  yale_blue = "#00356B",
  yale_gold = "#A67C00",
  neutral   = "#666666",
  light     = "#BCC8D6"
)

# -----------------------------------------------------------------------------
# 2. World Bank API utilities (with a raw-data cache in data/raw/)
# -----------------------------------------------------------------------------
wb_get_all <- function(url, params = list()) {
  query <- c(list(format = "json", per_page = 20000), params)
  req <- httr2::request(url)
  req <- do.call(httr2::req_url_query, c(list(.req = req), query))
  req <- httr2::req_timeout(req, seconds = CFG$api_timeout_sec)
  req <- httr2::req_retry(req, max_tries = CFG$api_max_tries)

  response <- tryCatch(
    httr2::req_perform(req),
    error = function(e) {
      stop("World Bank API request failed for ", url, ": ", conditionMessage(e),
           call. = FALSE)
    }
  )

  payload <- tryCatch(
    httr2::resp_body_json(response, simplifyVector = FALSE),
    error = function(e) stop("Could not parse World Bank API response: ",
                             conditionMessage(e), call. = FALSE)
  )

  if (!is.list(payload) || length(payload) < 2L) {
    stop("Unexpected World Bank API response structure for: ", url, call. = FALSE)
  }
  if (is.null(payload[[2L]])) return(list())
  if (!is.list(payload[[2L]])) {
    stop("World Bank API returned an unexpected records object for: ", url,
         call. = FALSE)
  }
  payload[[2L]]
}

get_chr <- function(x, field) {
  value <- x[[field]]
  if (is.null(value) || length(value) == 0L) NA_character_ else as.character(value[[1L]])
}

get_region_id <- function(x) {
  region <- x$region
  if (is.null(region) || is.null(region$id) || !length(region$id)) {
    NA_character_
  } else {
    as.character(region$id[[1L]])
  }
}

fetch_indicator <- function(indicator_code, variable_name, iso3_codes) {
  iso3_codes <- unique(stats::na.omit(as.character(iso3_codes)))
  if (!length(iso3_codes)) stop("No valid ISO3 codes supplied for ", variable_name, ".")

  url <- sprintf("%s/country/%s/indicator/%s",
                 CFG$api_root, paste(iso3_codes, collapse = ";"), indicator_code)
  log_msg("INFO", "Downloading ", variable_name, " (", indicator_code, ")")

  records <- wb_get_all(
    url,
    params = list(date = sprintf("%d:%d", CFG$start_year, CFG$end_year))
  )

  is_valid_record <- function(x) {
    is.list(x) && !is.null(x$countryiso3code) && !is.null(x$date)
  }
  records <- Filter(is_valid_record, records)

  if (!length(records)) {
    log_msg("WARN", "No observations returned for indicator: ", variable_name)
    result <- tibble(iso3 = character(), year = integer())
    result[[variable_name]] <- numeric()
    return(result)
  }

  safe_numeric <- function(x) {
    if (is.null(x) || length(x) == 0L) NA_real_
    else suppressWarnings(as.numeric(x[[1L]]))
  }
  result <- purrr::map_dfr(records, function(record) {
    tibble(
      iso3 = as.character(record$countryiso3code[[1L]]),
      year = suppressWarnings(as.integer(record$date[[1L]])),
      value = safe_numeric(record$value)
    )
  }) |>
    filter(!is.na(iso3), !is.na(year)) |>
    rename(!!variable_name := value)

  if (anyDuplicated(result[c("iso3", "year")])) {
    stop("Duplicate country-year records returned for indicator: ", variable_name,
         call. = FALSE)
  }
  log_msg("INFO", "  Retrieved ", nrow(result), " country-year records for ", variable_name)
  result
}

read_cached_indicator <- function(path, variable_name) {
  col_spec <- readr::cols(iso3 = readr::col_character(),
                          year = readr::col_integer(),
                          .default = readr::col_double())
  readr::read_csv(path, col_types = col_spec, progress = FALSE)
}

# -----------------------------------------------------------------------------
# 3. Country metadata: Sub-Saharan Africa
# -----------------------------------------------------------------------------
ssa_path <- file.path(DATA_RAW, "wb_ssa_country_metadata.csv")
if (CFG$use_cached_raw && file.exists(ssa_path)) {
  log_msg("INFO", "Using cached country metadata: ", rel_path(ssa_path))
  ssa_map <- readr::read_csv(ssa_path, col_types = readr::cols(.default = "c"),
                             na = character(), progress = FALSE)
  metadata_source <- "cache"
} else {
  log_msg("INFO", "Retrieving World Bank country metadata...")
  country_records <- wb_get_all(sprintf("%s/country", CFG$api_root))
  if (!length(country_records)) {
    stop("The World Bank country metadata endpoint returned no records.", call. = FALSE)
  }
  countries <- tibble(
    iso3      = vapply(country_records, get_chr, character(1), field = "id"),
    economy   = vapply(country_records, get_chr, character(1), field = "name"),
    region_id = vapply(country_records, get_region_id, character(1))
  ) |>
    filter(!is.na(iso3), nzchar(iso3), !is.na(economy), !is.na(region_id)) |>
    distinct(iso3, .keep_all = TRUE)

  ssa_map <- countries |>
    filter(region_id == CFG$region_code) |>
    select(iso3, economy) |>
    distinct()
  readr::write_csv(ssa_map, ssa_path)
  metadata_source <- "api"
}

if (!nrow(ssa_map)) {
  stop("No Sub-Saharan African economies were returned. Check region code ",
       CFG$region_code, ".", call. = FALSE)
}
if (anyDuplicated(ssa_map$iso3)) {
  stop("Country metadata contains duplicate ISO3 identifiers.", call. = FALSE)
}
register_output(ssa_path)
write_table(ssa_map, "ssa_country_metadata.csv")
log_msg("INFO", "SSA economies in World Bank metadata: ", nrow(ssa_map))

# -----------------------------------------------------------------------------
# 4. Indicators and the initial country-year panel
# -----------------------------------------------------------------------------
log_msg("INFO", "Loading World Bank indicators...")
manifest_rows <- list()
frames <- purrr::imap(INDICATORS, function(code, variable) {
  path <- file.path(DATA_RAW, sprintf("wdi_%s.csv", variable))
  if (CFG$use_cached_raw && file.exists(path)) {
    log_msg("INFO", "Using cached raw file: ", rel_path(path))
    out <- read_cached_indicator(path, variable)
    source_used <- "cache"
  } else {
    out <- fetch_indicator(code, variable, ssa_map$iso3)
    readr::write_csv(out, path)
    source_used <- "api"
  }
  manifest_rows[[variable]] <<- tibble(
    variable = variable, indicator_code = code, file = rel_path(path),
    n_rows = nrow(out), source_this_run = source_used,
    file_modified = format(file.mtime(path), "%Y-%m-%d %H:%M:%S")
  )
  register_output(path)
  out
})
raw_manifest <- dplyr::bind_rows(manifest_rows)
readr::write_csv(raw_manifest, file.path(DATA_RAW, "download_manifest.csv"))
register_output(file.path(DATA_RAW, "download_manifest.csv"))

for (variable in names(frames)) {
  expected <- c(JOIN_KEYS, variable)
  absent <- setdiff(expected, names(frames[[variable]]))
  if (length(absent)) {
    stop("Indicator frame '", variable, "' is missing: ",
         paste(absent, collapse = ", "), call. = FALSE)
  }
}

panel <- purrr::reduce(frames, dplyr::full_join, by = JOIN_KEYS)

# Discard any country-name columns inherited from indicator frames and attach
# the authoritative metadata exactly once (prevents economy.x / economy.y).
country_name_columns <- intersect(
  c("economy", "economy.x", "economy.y", "country", "country.x", "country.y"),
  names(panel)
)
if (length(country_name_columns)) {
  panel <- panel |> select(-all_of(country_name_columns))
}

panel <- panel |>
  inner_join(ssa_map, by = "iso3") |>
  filter(year >= CFG$start_year, year <= CFG$end_year) |>
  mutate(
    iso3 = as.character(iso3),
    economy = as.character(economy),
    year = as.integer(year),
    across(all_of(names(INDICATORS)), as.numeric)
  ) |>
  relocate(iso3, economy, year) |>
  arrange(iso3, year)

required_panel_columns <- c("iso3", "economy", "year", names(INDICATORS))
missing_panel_columns <- setdiff(required_panel_columns, names(panel))
if (length(missing_panel_columns)) {
  stop("Panel is missing required columns: ",
       paste(missing_panel_columns, collapse = ", "), call. = FALSE)
}
if (any(grepl("\\.(x|y)$", names(panel)))) {
  stop("Join suffix columns remain in panel. Inspect the join operations.", call. = FALSE)
}
if (anyNA(panel$iso3) || anyNA(panel$economy) || anyNA(panel$year)) {
  stop("Panel identifiers contain missing values.", call. = FALSE)
}
if (anyDuplicated(panel[c("iso3", "year")])) {
  stop("Duplicate country-year observations detected after panel assembly.", call. = FALSE)
}
if (!nrow(panel)) stop("The assembled panel is empty.", call. = FALSE)

N_YEARS <- CFG$end_year - CFG$start_year + 1L
panel_counts <- list(
  countries = dplyr::n_distinct(panel$iso3),
  obs       = nrow(panel)
)
panel_is_balanced_frame <- panel_counts$obs == panel_counts$countries * N_YEARS &&
  all(table(panel$iso3) == N_YEARS)

log_msg("INFO", sprintf(
  "INITIAL PANEL: %d countries x %d years = %s country-year rows (balanced frame: %s)",
  panel_counts$countries, N_YEARS, format(panel_counts$obs, big.mark = ","),
  panel_is_balanced_frame))

# -----------------------------------------------------------------------------
# 5. Data-quality and indicator-coverage audit (initial panel)
# -----------------------------------------------------------------------------
coverage <- tibble(
  variable = names(INDICATORS),
  indicator = unname(INDICATORS),
  nonmissing_n = vapply(names(INDICATORS), function(v) sum(!is.na(panel[[v]])), numeric(1)),
  missing_n = vapply(names(INDICATORS), function(v) sum(is.na(panel[[v]])), numeric(1)),
  coverage_pct = vapply(names(INDICATORS), function(v) {
    if (!nrow(panel)) NA_real_ else mean(!is.na(panel[[v]])) * 100
  }, numeric(1))
)

missingness_by_country <- panel |>
  group_by(iso3, economy) |>
  summarise(
    n_years = n_distinct(year),
    across(all_of(names(INDICATORS)), ~ sum(is.na(.x)), .names = "missing_{.col}"),
    .groups = "drop"
  )

panel_diagnostics <- list(
  n_rows = nrow(panel),
  n_columns = ncol(panel),
  n_countries = n_distinct(panel$iso3),
  n_years = N_YEARS,
  balanced_frame = panel_is_balanced_frame,
  year_min = min(panel$year),
  year_max = max(panel$year),
  duplicate_country_year = sum(duplicated(panel[c("iso3", "year")])),
  missingness = setNames(lapply(names(INDICATORS), function(variable) {
    list(
      missing_n = sum(is.na(panel[[variable]])),
      coverage_pct = round(mean(!is.na(panel[[variable]])) * 100, 2)
    )
  }), names(INDICATORS))
)

write_table(coverage, "indicator_coverage.csv")
write_table(missingness_by_country, "missingness_by_country.csv",
            dir = file.path(OUTPUT_ROOT, "diagnostics"))
write_json_file(panel_diagnostics, "data_diagnostics.json")
log_msg("INFO", "Country-year duplicate count: ", panel_diagnostics$duplicate_country_year)

# -----------------------------------------------------------------------------
# 6. Estimation-sample construction and sample transparency
# -----------------------------------------------------------------------------
# The regression sample is the complete-case subset on the outcome, both
# exposures and all controls. It is much smaller than the initial panel; the
# tables below show exactly where observations and countries are lost.
CC_VARS <- c(OUTCOME, MODEL_TERMS)   # order = outcome, exposures, controls

panel <- panel |>
  mutate(in_estimation_sample = stats::complete.cases(across(all_of(CC_VARS))))
analysis <- panel |> filter(in_estimation_sample)

n_analysis_countries <- dplyr::n_distinct(analysis$iso3)
estimation_counts <- list(countries = n_analysis_countries, obs = nrow(analysis))

log_msg("INFO", sprintf(
  "REGRESSION SAMPLE: %s country-years across %d countries (%.1f%% of the %s initial rows)",
  format(estimation_counts$obs, big.mark = ","), estimation_counts$countries,
  100 * estimation_counts$obs / panel_counts$obs,
  format(panel_counts$obs, big.mark = ",")))

if (!nrow(analysis)) {
  stop("The complete-case estimation sample is empty. Review indicator coverage.",
       call. = FALSE)
}
if (n_analysis_countries < 2L) {
  stop("At least two countries are required for country fixed effects and clustering.",
       call. = FALSE)
}
if (n_distinct(analysis$year) < 2L) {
  stop("At least two years are required for year fixed effects.", call. = FALSE)
}
for (variable in c(OUTCOME, MODEL_TERMS)) {
  if (dplyr::n_distinct(analysis[[variable]]) < 2L) {
    stop("Variable '", variable, "' has no variation in the estimation sample.",
         call. = FALSE)
  }
}

# (a) Sequential sample-flow table: each row adds one variable requirement.
sample_flow <- purrr::map_dfr(0:length(CC_VARS), function(k) {
  keep <- if (k == 0L) rep(TRUE, nrow(panel)) else
    stats::complete.cases(panel[CC_VARS[seq_len(k)]])
  tibble(
    step = k,
    requirement = if (k == 0L) "Initial panel (all SSA country-years)"
                  else paste0("+ ", unname(LABELS[CC_VARS[k]])),
    n_obs = sum(keep),
    n_countries = dplyr::n_distinct(panel$iso3[keep])
  )
}) |>
  mutate(
    obs_dropped_at_step = dplyr::lag(n_obs) - n_obs,
    pct_of_initial_obs = round(100 * n_obs / n_obs[1L], 2)
  )

# (b) Binding constraints: what each variable costs on its own.
binding_constraints <- purrr::map_dfr(CC_VARS, function(v) {
  others_ok <- stats::complete.cases(panel[setdiff(CC_VARS, v)])
  tibble(
    variable = v,
    label = unname(LABELS[v]),
    missing_in_initial_panel = sum(is.na(panel[[v]])),
    obs_recovered_if_dropped = sum(others_ok & is.na(panel[[v]])),
    countries_in_sample_if_dropped = dplyr::n_distinct(panel$iso3[others_ok])
  )
}) |> arrange(desc(obs_recovered_if_dropped))

# (c) Country-level inclusion for every country in the initial panel.
sample_by_country <- panel |>
  group_by(iso3, economy) |>
  summarise(
    n_panel_years = n(),
    n_estimation_obs = sum(in_estimation_sample),
    first_estimation_year = if (any(in_estimation_sample)) min(year[in_estimation_sample]) else NA_integer_,
    last_estimation_year  = if (any(in_estimation_sample)) max(year[in_estimation_sample]) else NA_integer_,
    .groups = "drop"
  ) |>
  mutate(in_estimation_sample = n_estimation_obs > 0L) |>
  arrange(desc(n_estimation_obs), iso3)

# (d) Side-by-side summary of the two samples.
sample_summary <- tibble(
  sample = c("Initial panel", "Regression sample (complete case)"),
  countries = c(panel_counts$countries, estimation_counts$countries),
  country_year_obs = c(panel_counts$obs, estimation_counts$obs),
  years_spanned = c(
    sprintf("%d-%d", min(panel$year), max(panel$year)),
    sprintf("%d-%d", min(analysis$year), max(analysis$year))
  ),
  pct_of_initial_obs = round(100 * c(panel_counts$obs, estimation_counts$obs) /
                               panel_counts$obs, 2)
)

# (e) Comparison with sample sizes reported in earlier drafts.
this_run_counts <- list(
  panel_countries      = panel_counts$countries,
  panel_obs            = panel_counts$obs,
  estimation_countries = estimation_counts$countries,
  estimation_obs       = estimation_counts$obs
)
prior_check <- tibble(
  quantity = names(CFG$prior_reported),
  prior_reported = unlist(CFG$prior_reported),
  this_run = unlist(this_run_counts[names(CFG$prior_reported)])
) |> mutate(matches = prior_reported == this_run)
if (!all(prior_check$matches)) {
  log_msg("WARN", "Sample sizes in this run differ from those reported earlier: ",
          paste(prior_check$quantity[!prior_check$matches], collapse = ", "),
          ". Update the README and write-up to the values in sample_summary.csv.")
} else {
  log_msg("INFO", "Sample sizes match the values reported in earlier drafts.")
}

write_table(sample_summary, "sample_summary.csv")
write_table(sample_flow, "sample_flow.csv")
write_table(binding_constraints, "sample_binding_constraints.csv")
write_table(sample_by_country, "sample_by_country.csv")
write_table(prior_check, "sample_prior_report_check.csv")

# Processed data: the full panel (with an inclusion flag) and the regression sample.
readr::write_csv(panel, file.path(DATA_PROC, "wdi_ssa_panel_flagged.csv"))
register_output(file.path(DATA_PROC, "wdi_ssa_panel_flagged.csv"))
readr::write_csv(analysis, file.path(DATA_PROC, "wdi_ssa_estimation_sample.csv"))
register_output(file.path(DATA_PROC, "wdi_ssa_estimation_sample.csv"))

# -----------------------------------------------------------------------------
# 7. Descriptive statistics and figures
# -----------------------------------------------------------------------------
theme_yale <- function() {
  ggplot2::theme_minimal(base_size = 11) +
    theme(
      plot.title = element_text(face = "bold", color = PALETTE$yale_blue),
      plot.subtitle = element_text(color = PALETTE$neutral),
      axis.title = element_text(color = PALETTE$neutral),
      panel.grid.minor = element_blank(),
      plot.margin = margin(10, 15, 10, 10),
      legend.position = "bottom"
    )
}

describe_vars <- function(data, sample_label) {
  purrr::map_dfr(names(INDICATORS), function(variable) {
    x <- data[[variable]]
    x <- x[is.finite(x)]
    tibble(
      sample = sample_label,
      variable = variable,
      label = unname(LABELS[variable]),
      n = length(x),
      mean = if (length(x)) mean(x) else NA_real_,
      sd = if (length(x) > 1L) stats::sd(x) else NA_real_,
      median = if (length(x)) stats::median(x) else NA_real_,
      min = if (length(x)) min(x) else NA_real_,
      max = if (length(x)) max(x) else NA_real_
    )
  })
}
descriptive_stats <- dplyr::bind_rows(
  describe_vars(panel, "Initial panel (available observations)"),
  describe_vars(analysis, "Regression sample (complete case)")
)
write_table(descriptive_stats, "descriptive_statistics.csv")

coverage_plot <- coverage |>
  mutate(variable_label = factor(
    LABELS[variable], levels = LABELS[variable][order(coverage_pct)]
  )) |>
  ggplot(aes(x = variable_label, y = coverage_pct)) +
  geom_col(fill = PALETTE$yale_blue, width = 0.7) +
  geom_text(aes(label = sprintf("%.1f%%", coverage_pct)),
            hjust = -0.15, size = 3, color = PALETTE$neutral) +
  coord_flip(ylim = c(0, 105)) +
  labs(
    title = "World Bank Indicator Coverage — Sub-Saharan Africa",
    subtitle = sprintf("Initial panel: %d countries, %d–%d (%s country-years)",
                       panel_counts$countries, CFG$start_year, CFG$end_year,
                       format(panel_counts$obs, big.mark = ",")),
    x = NULL, y = "Non-missing observations (%)"
  ) + theme_yale()
save_figure(coverage_plot, "coverage.png", 9, 5)

trend <- panel |>
  filter(!is.na(.data[[OUTCOME]])) |>
  group_by(year) |>
  summarise(
    mean = mean(.data[[OUTCOME]], na.rm = TRUE),
    median = median(.data[[OUTCOME]], na.rm = TRUE),
    n = sum(!is.na(.data[[OUTCOME]])),
    .groups = "drop"
  )

if (nrow(trend)) {
  trend_plot <- ggplot(trend, aes(x = year)) +
    geom_line(aes(y = mean, color = "Mean"), linewidth = 0.9) +
    geom_point(aes(y = mean, color = "Mean"), size = 1.8) +
    geom_line(aes(y = median, color = "Median"), linewidth = 0.9) +
    geom_point(aes(y = median, color = "Median"), size = 1.8, shape = 17) +
    scale_color_manual(values = c("Mean" = PALETTE$yale_blue,
                                  "Median" = PALETTE$yale_gold)) +
    labs(
      title = "Private-Sector Credit in Sub-Saharan Africa",
      subtitle = sprintf("Country-level mean and median over all countries with outcome data, %d–%d",
                         CFG$start_year, CFG$end_year),
      x = "Year", y = "Private credit (% GDP)", color = NULL
    ) + theme_yale()
  save_figure(trend_plot, "outcome_trend.png", 9, 5)
  write_table(trend, "outcome_trend.csv")
} else {
  log_msg("WARN", "No non-missing outcome observations; trend figure was skipped.")
}

# Sample attrition: how the initial panel shrinks to the regression sample.
wrap_label <- function(x, width = 42) {
  vapply(strwrap(x, width, simplify = FALSE), paste, character(1), collapse = "\n")
}
flow_plot <- sample_flow |>
  mutate(
    requirement = factor(wrap_label(requirement), levels = rev(wrap_label(requirement))),
    bar_label = sprintf("%s obs | %d countries", format(n_obs, big.mark = ","), n_countries)
  ) |>
  ggplot(aes(x = requirement, y = n_obs)) +
  geom_col(fill = PALETTE$yale_blue, width = 0.7) +
  geom_text(aes(label = bar_label), hjust = -0.05, size = 3, color = PALETTE$neutral) +
  coord_flip(ylim = c(0, max(sample_flow$n_obs) * 1.35)) +
  labs(
    title = "From initial panel to regression sample",
    subtitle = sprintf("%s country-years in %d countries  →  %s in %d countries",
                       format(panel_counts$obs, big.mark = ","), panel_counts$countries,
                       format(estimation_counts$obs, big.mark = ","), estimation_counts$countries),
    x = NULL, y = "Country-year observations retained"
  ) + theme_yale()
save_figure(flow_plot, "sample_flow.png", 9, 5)

# Country-by-year map of regression-sample membership.
inclusion_levels <- sample_by_country |> arrange(n_estimation_obs, desc(economy)) |> pull(economy)
inclusion_plot <- panel |>
  mutate(
    economy = factor(economy, levels = inclusion_levels),
    status = factor(ifelse(in_estimation_sample, "In regression sample",
                           "In initial panel only"),
                    levels = c("In regression sample", "In initial panel only"))
  ) |>
  ggplot(aes(x = year, y = economy, fill = status)) +
  geom_tile(color = "white", linewidth = 0.2) +
  scale_fill_manual(values = c("In regression sample" = PALETTE$yale_blue,
                               "In initial panel only" = PALETTE$light)) +
  labs(
    title = "Which country-years enter the regression?",
    subtitle = sprintf("%d of %d countries contribute at least one observation",
                       estimation_counts$countries, panel_counts$countries),
    x = "Year", y = NULL, fill = NULL
  ) + theme_yale() + theme(axis.text.y = element_text(size = 6))
save_figure(inclusion_plot, "sample_inclusion_map.png", 9, 10)

# -----------------------------------------------------------------------------
# 8. Two-way fixed-effects model
# -----------------------------------------------------------------------------
model_formula <- stats::as.formula(
  paste0(OUTCOME, " ~ ", paste(MODEL_TERMS, collapse = " + "),
         " | ", paste(FE_VARS, collapse = " + "))
)
log_msg("INFO", "Estimating two-way fixed-effects model with country-clustered SEs.")

twfe <- fixest::feols(
  model_formula,
  data = analysis,
  cluster = stats::as.formula(paste("~", CLUSTER_VAR)),
  notes = TRUE,
  warn = TRUE
)

model_summary <- summary(twfe)
print(model_summary)
writeLines(
  capture.output(model_summary),
  file.path(OUTPUT_ROOT, "tables", "twfe_model_summary.txt")
)
register_output(file.path(OUTPUT_ROOT, "tables", "twfe_model_summary.txt"))

ct <- fixest::coeftable(twfe)
coefficient_terms <- rownames(ct)
missing_focal <- setdiff(FOCAL_TERMS, coefficient_terms)
if (length(missing_focal)) {
  stop("The model did not estimate focal coefficient(s): ",
       paste(missing_focal, collapse = ", "),
       ". Check for collinearity or insufficient variation.", call. = FALSE)
}

ct_col <- colnames(ct)
get_ct_column <- function(candidates) {
  hit <- intersect(candidates, ct_col)
  if (!length(hit)) stop("Unexpected fixest coefficient table columns: ",
                         paste(ct_col, collapse = ", "))
  hit[[1L]]
}
se_col <- get_ct_column(c("Std. Error", "Std. Error."))
t_col  <- get_ct_column(c("t value", "z value"))
p_col  <- get_ct_column(c("Pr(>|t|)", "Pr(>|z|)"))

# Reference distribution: with G clusters the cluster-robust t statistic is
# compared with t(G-1), not the normal. The previous version used qnorm(0.975)
# = 1.96; with few clusters that understates uncertainty. Both intervals are
# kept so the difference is visible.
G_CLUSTERS <- dplyr::n_distinct(analysis[[CLUSTER_VAR]])
DF_T       <- G_CLUSTERS - 1L
crit_t     <- stats::qt(0.975, df = DF_T)
crit_norm  <- stats::qnorm(0.975)

focal_table <- tibble(
  term = FOCAL_TERMS,
  coef = as.numeric(ct[FOCAL_TERMS, "Estimate"]),
  std_err = as.numeric(ct[FOCAL_TERMS, se_col]),
  t_stat = as.numeric(ct[FOCAL_TERMS, t_col]),
  p_value = as.numeric(ct[FOCAL_TERMS, p_col])
) |>
  mutate(
    df_t = DF_T,
    ci_low = coef - crit_t * std_err,
    ci_high = coef + crit_t * std_err,
    ci_low_normal = coef - crit_norm * std_err,
    ci_high_normal = coef + crit_norm * std_err,
    p_value_t_Gminus1 = 2 * stats::pt(-abs(t_stat), df = DF_T),
    variable_label = unname(LABELS[term])
  )
if (any(abs(focal_table$p_value - focal_table$p_value_t_Gminus1) > 1e-6)) {
  log_msg("WARN", "fixest p-values differ from t(G-1) p-values; ",
          "check fixest's ssc()/t.df settings before citing the reported p-values.")
}

write_table(focal_table, "twfe_focal_coefs.csv")

full_table <- tibble(
  term = coefficient_terms,
  coef = as.numeric(ct[, "Estimate"]),
  std_err = as.numeric(ct[, se_col]),
  statistic = as.numeric(ct[, t_col]),
  p_value = as.numeric(ct[, p_col])
)
write_table(full_table, "twfe_full_table.csv")

# -----------------------------------------------------------------------------
# 9. Small-cluster inference
# -----------------------------------------------------------------------------
# LIMITATION. Standard errors are clustered by country, and the regression
# sample contains only G countries (see below). Cluster-robust variance
# estimators are justified as G grows; with few clusters, and especially with
# unequal cluster sizes, they tend to be biased downward and t tests tend to
# over-reject (Cameron, Gelbach & Miller 2008; Cameron & Miller 2015;
# MacKinnon & Webb 2017). The analytical p-values in section 8 should therefore
# be read together with the robustness checks below, not on their own.
#
# EXTENSIONS (all computed here at run time):
#   (a) cluster-count and cluster-size diagnostics;
#   (b) restricted wild cluster bootstrap-t (WCR) p-values, Rademacher and
#       Webb six-point weights (Cameron et al. 2008; Webb 2014);
#   (c) leave-one-country-out re-estimation.
# Bootstrap confidence intervals by test inversion are NOT computed.

cluster_sizes <- analysis |>
  count(.data[[CLUSTER_VAR]], name = "n_obs") |>
  rename(iso3 = 1L) |>
  left_join(ssa_map, by = "iso3") |>
  arrange(desc(n_obs))

small_cluster_summary <- tibble(
  clusters_G = G_CLUSTERS,
  t_reference_df = DF_T,
  critical_value_t = crit_t,
  critical_value_normal = crit_norm,
  threshold_G = CFG$small_cluster_threshold,
  below_threshold = G_CLUSTERS < CFG$small_cluster_threshold,
  min_obs_per_cluster = min(cluster_sizes$n_obs),
  median_obs_per_cluster = stats::median(cluster_sizes$n_obs),
  max_obs_per_cluster = max(cluster_sizes$n_obs),
  largest_cluster_share_pct = round(100 * max(cluster_sizes$n_obs) / sum(cluster_sizes$n_obs), 2)
)
write_table(cluster_sizes, "cluster_sizes.csv")
write_table(small_cluster_summary, "small_cluster_summary.csv")

if (G_CLUSTERS < CFG$small_cluster_threshold) {
  log_msg("WARN", sprintf(
    "SMALL-CLUSTER REGIME: G = %d country clusters (< %d). Conventional cluster-robust inference may over-reject; interpret analytical p-values with caution.",
    G_CLUSTERS, CFG$small_cluster_threshold))
}

# --- Restricted wild cluster bootstrap-t -------------------------------------
# Self-contained base-R implementation (no extra package). Fixed effects are
# partialled out with the Frisch-Waugh-Lovell theorem, so bootstrap draws are
# cheap matrix operations. For each tested coefficient b_j the null b_j = 0 is
# imposed when forming the bootstrap outcome (WCR); the bootstrap statistic is
# the cluster-robust t statistic. The p-value is the share of bootstrap
# |t*| at least as large as the observed |t|. When 2^G <= B, Rademacher weights
# are fully enumerated (exact); otherwise B random draws are used.
# <<WCB_START>>
wild_cluster_bootstrap <- function(data, outcome, terms, test_terms, cluster, fe,
                                   B = 9999L, weight_type = c("rademacher", "webb"),
                                   seed = 42L, chunk = 1000L) {
  weight_type <- match.arg(weight_type)
  data <- as.data.frame(data)
  set.seed(seed)

  y <- as.numeric(data[[outcome]])
  X <- as.matrix(data[, terms, drop = FALSE])
  storage.mode(X) <- "double"
  n <- nrow(X)
  p <- ncol(X)
  g <- as.integer(factor(data[[cluster]]))
  G <- max(g)
  if (G < 3L) stop("Wild cluster bootstrap needs at least 3 clusters.", call. = FALSE)

  # Orthonormal basis of the fixed-effect space; M = I - Q Q'.
  D <- stats::model.matrix(
    stats::as.formula(paste("~", paste(sprintf("factor(%s)", fe), collapse = " + "))),
    data = data
  )
  qrD <- qr(D)
  Q <- qr.Q(qrD)[, seq_len(qrD$rank), drop = FALSE]
  annihilate <- function(A) A - Q %*% crossprod(Q, A)

  Xt <- annihilate(X)
  yt <- as.numeric(annihilate(matrix(y, ncol = 1L)))
  XtX_inv <- solve(crossprod(Xt))

  # CR1-type small-sample factor; fixed effects nested in the cluster variable
  # are not counted as estimated parameters (as in fixest's default).
  K <- p + qrD$rank - if (cluster %in% fe) G else 0L
  small_sample <- G / (G - 1) * (n - 1) / (n - K)
  cluster_var <- function(h, e) small_sample * colSums(rowsum(h * e, g)^2)

  beta_hat <- as.numeric(XtX_inv %*% crossprod(Xt, yt))
  e_hat <- yt - as.numeric(Xt %*% beta_hat)

  full_enumeration <- weight_type == "rademacher" && (2^G <= B)
  webb_support <- c(-sqrt(1.5), -1, -sqrt(0.5), sqrt(0.5), 1, sqrt(1.5))
  enumerate_weights <- function() {
    idx <- 0:(2^G - 1)
    shifts <- bitwShiftL(1L, 0:(G - 1L))
    vapply(idx, function(i) ifelse(bitwAnd(as.integer(i), shifts) > 0L, 1, -1),
           numeric(G))
  }
  draw_weights <- function(nb) {
    if (weight_type == "rademacher") {
      matrix(sample(c(-1, 1), G * nb, replace = TRUE), nrow = G)
    } else {
      matrix(sample(webb_support, G * nb, replace = TRUE), nrow = G)
    }
  }
  W_all <- if (full_enumeration) enumerate_weights() else NULL
  B_eff <- if (full_enumeration) ncol(W_all) else as.integer(B)

  results <- lapply(test_terms, function(term) {
    j <- match(term, terms)
    if (is.na(j)) stop("Unknown test term: ", term, call. = FALSE)

    # Restricted model (b_j = 0): residuals e_r.
    Xr <- Xt[, -j, drop = FALSE]
    fit_r <- if (ncol(Xr)) {
      as.numeric(Xr %*% solve(crossprod(Xr), crossprod(Xr, yt)))
    } else rep(0, n)
    e_r <- yt - fit_r

    a_j <- XtX_inv[j, ]
    h <- as.numeric(Xt %*% a_j)
    se_hat <- sqrt(cluster_var(h, e_hat))
    t_hat <- beta_hat[j] / se_hat

    t_star <- numeric(0)
    done <- 0L
    repeat {
      if (full_enumeration) {
        cols <- (done + 1L):min(done + chunk, B_eff)
        Wg <- W_all[, cols, drop = FALSE]
      } else {
        nb <- min(chunk, B_eff - done)
        cols <- seq_len(nb)
        Wg <- draw_weights(nb)
      }
      E_in <- e_r * Wg[g, , drop = FALSE]                    # n x nb
      beta_star_j <- colSums(h * E_in)                       # b*_j under H0
      e_star <- annihilate(E_in) - Xt %*% (XtX_inv %*% crossprod(Xt, E_in))
      var_star <- cluster_var(h, e_star)
      t_star <- c(t_star, beta_star_j / sqrt(var_star))
      done <- done + length(cols)
      if (done >= B_eff) break
    }

    p_boot <- if (full_enumeration) mean(abs(t_star) >= abs(t_hat))
              else (1 + sum(abs(t_star) >= abs(t_hat))) / (length(t_star) + 1)

    data.frame(
      term = term, coef = beta_hat[j], se_cr1 = se_hat, t_hat = unname(t_hat),
      p_boot = p_boot, B_effective = length(t_star), weight_type = weight_type,
      mode = if (full_enumeration) "full enumeration" else "random draws",
      G = G, seed = seed, stringsAsFactors = FALSE, row.names = NULL
    )
  })
  do.call(rbind, results)
}
# <<WCB_END>>

boot_status <- "not_run"
boot_note   <- "CFG$run_wild_bootstrap is FALSE; no bootstrap was performed."
boot_results <- NULL

if (isTRUE(CFG$run_wild_bootstrap)) {
  log_msg("INFO", sprintf("Running wild cluster bootstrap (G = %d, B = %d, weights: %s)...",
                          G_CLUSTERS, CFG$boot_reps, paste(CFG$boot_weights, collapse = ", ")))
  boot_results <- tryCatch(
    purrr::imap_dfr(CFG$boot_weights, function(w, i) {
      wild_cluster_bootstrap(
        analysis, OUTCOME, MODEL_TERMS, FOCAL_TERMS,
        cluster = CLUSTER_VAR, fe = FE_VARS,
        B = CFG$boot_reps, weight_type = w, seed = CFG$seed + as.integer(i)
      )
    }),
    error = function(e) {
      boot_status <<- "failed"
      boot_note   <<- conditionMessage(e)
      log_msg("WARN", "Wild cluster bootstrap failed: ", conditionMessage(e))
      NULL
    }
  )
  if (!is.null(boot_results)) {
    boot_status <- "completed"
    boot_note   <- "Restricted wild cluster bootstrap-t; p-values only (no inverted CIs)."
    log_msg("INFO", "Wild cluster bootstrap completed.")
  }
}

# Consistency check: the bootstrap's own cluster-robust SE against fixest's.
# The bootstrap-t uses a single estimator for observed and bootstrap
# statistics, so small differences in finite-sample factors do not bias the
# p-value; large differences would indicate a specification mismatch.
estimator_check <- NULL
if (!is.null(boot_results)) {
  estimator_check <- boot_results |>
    distinct(term, coef, se_cr1) |>
    left_join(focal_table |> select(term, coef_fixest = coef, se_fixest = std_err),
              by = "term") |>
    mutate(coef_abs_diff = abs(coef - coef_fixest),
           se_ratio_bootstrap_to_fixest = se_cr1 / se_fixest)
  write_table(estimator_check, "bootstrap_estimator_check.csv",
              dir = file.path(OUTPUT_ROOT, "diagnostics"))
  if (any(abs(estimator_check$se_ratio_bootstrap_to_fixest - 1) > 0.02) ||
      any(estimator_check$coef_abs_diff > 1e-6)) {
    log_msg("WARN", "Bootstrap-sample estimator differs from fixest by more than 2% in SE ",
            "or 1e-6 in coefficients; inspect bootstrap_estimator_check.csv.")
  }
}

# Unified inference table: every row states whether it was actually run.
analytical_rows <- bind_rows(
  focal_table |> transmute(
    term, variable_label,
    method = "Cluster-robust, t(G-1) reference (fixest SE and p-value)",
    estimate = coef, std_err, statistic = t_stat, p_value, ci_low, ci_high,
    status = "completed",
    note = sprintf("G = %d clusters; df = %d", G_CLUSTERS, DF_T)
  ),
  focal_table |> transmute(
    term, variable_label,
    method = "Cluster-robust, normal approximation (previous version; anti-conservative with small G)",
    estimate = coef, std_err, statistic = t_stat,
    p_value = 2 * stats::pnorm(-abs(t_stat)),
    ci_low = ci_low_normal, ci_high = ci_high_normal,
    status = "completed",
    note = sprintf("G = %d clusters; shown for comparison only", G_CLUSTERS)
  )
)

if (!is.null(boot_results)) {
  boot_rows <- boot_results |> transmute(
    term, variable_label = unname(LABELS[term]),
    method = sprintf("Wild cluster bootstrap-t, restricted (WCR); %s weights", weight_type),
    estimate = coef, std_err = se_cr1, statistic = t_hat, p_value = p_boot,
    ci_low = NA_real_, ci_high = NA_real_,
    status = "completed",
    note = sprintf("%s; B = %d; G = %d; seed = %d; CI by test inversion not computed",
                   mode, B_effective, G, seed)
  )
} else {
  boot_rows <- tidyr::expand_grid(term = FOCAL_TERMS, weight_type = CFG$boot_weights) |>
    transmute(
      term, variable_label = unname(LABELS[term]),
      method = sprintf("Wild cluster bootstrap-t, restricted (WCR); %s weights", weight_type),
      estimate = NA_real_, std_err = NA_real_, statistic = NA_real_, p_value = NA_real_,
      ci_low = NA_real_, ci_high = NA_real_,
      status = boot_status, note = boot_note
    )
}
inference_comparison <- bind_rows(analytical_rows, boot_rows) |>
  arrange(match(term, FOCAL_TERMS))
write_table(inference_comparison, "inference_comparison.csv")

# --- Leave-one-country-out sensitivity ---------------------------------------
loco_rows <- purrr::map_dfr(sort(unique(analysis$iso3)), function(country) {
  tryCatch({
    fit <- fixest::feols(model_formula, data = filter(analysis, iso3 != country),
                         cluster = stats::as.formula(paste("~", CLUSTER_VAR)),
                         notes = FALSE, warn = FALSE)
    tab <- fixest::coeftable(fit)
    tibble(
      dropped_country = country,
      term = FOCAL_TERMS,
      n_obs = nobs(fit),
      clusters = G_CLUSTERS - 1L,
      coef = as.numeric(tab[FOCAL_TERMS, "Estimate"]),
      std_err = as.numeric(tab[FOCAL_TERMS, se_col]),
      p_value = as.numeric(tab[FOCAL_TERMS, p_col]),
      status = "completed"
    )
  }, error = function(e) {
    tibble(dropped_country = country, term = FOCAL_TERMS, n_obs = NA_integer_,
           clusters = G_CLUSTERS - 1L, coef = NA_real_, std_err = NA_real_,
           p_value = NA_real_, status = paste("failed:", conditionMessage(e)))
  })
}) |> left_join(ssa_map, by = c("dropped_country" = "iso3"))
write_table(loco_rows, "leave_one_country_out.csv")

inference_status <- list(
  clusters_G = G_CLUSTERS,
  t_reference_df = DF_T,
  small_cluster_threshold = CFG$small_cluster_threshold,
  small_cluster_regime = G_CLUSTERS < CFG$small_cluster_threshold,
  wild_cluster_bootstrap = list(
    status = boot_status,
    note = boot_note,
    replications_requested = CFG$boot_reps,
    weight_types = CFG$boot_weights,
    seed_base = CFG$seed,
    results = if (is.null(boot_results)) NULL else boot_results
  ),
  leave_one_country_out = list(
    status = if (all(loco_rows$status == "completed")) "completed" else "partially_failed",
    countries = length(unique(loco_rows$dropped_country))
  )
)
write_json_file(inference_status, "inference_status.json")

# -----------------------------------------------------------------------------
# 10. Independent verification using explicit country and year indicators
# -----------------------------------------------------------------------------
# An independent design-matrix implementation of the same TWFE specification.
# It checks coefficient estimates, not clustered inference.
dummy_formula <- stats::as.formula(
  paste0(
    OUTCOME, " ~ ", paste(MODEL_TERMS, collapse = " + "),
    " + factor(iso3) + factor(year)"
  )
)
dummy_fit <- stats::lm(dummy_formula, data = analysis)
dummy_coefficients <- stats::coef(dummy_fit)

if (!all(FOCAL_TERMS %in% names(dummy_coefficients))) {
  stop("Independent dummy-variable OLS did not estimate all focal terms.",
       call. = FALSE)
}

verification <- tibble(
  term = FOCAL_TERMS,
  twfe_coef = focal_table$coef,
  dummy_ols_coef = as.numeric(dummy_coefficients[FOCAL_TERMS]),
  absolute_difference = abs(twfe_coef - dummy_ols_coef)
)
max_abs_difference <- max(verification$absolute_difference, na.rm = TRUE)
verification$within_tolerance <- verification$absolute_difference <= CFG$verification_tol
write_table(verification, "twfe_independent_verification.csv")

log_msg("INFO", sprintf("Maximum absolute coefficient difference: %.3e", max_abs_difference))
if (max_abs_difference > CFG$verification_tol) {
  log_msg("WARN", "TWFE and explicit-dummy OLS coefficients differ beyond tolerance.")
} else {
  log_msg("INFO", "Independent coefficient verification passed.")
}

# -----------------------------------------------------------------------------
# 11. Coefficient plot
# -----------------------------------------------------------------------------
coefficient_plot <- ggplot(
  focal_table,
  aes(x = coef, y = reorder(variable_label, coef))
) +
  geom_vline(xintercept = 0, linetype = "dashed", color = PALETTE$neutral) +
  geom_pointrange(
    aes(xmin = ci_low, xmax = ci_high),
    color = PALETTE$yale_blue, linewidth = 0.7
  ) +
  labs(
    title = "Public Debt, Interest Burdens, and Private-Sector Credit",
    subtitle = sprintf(
      "TWFE; N = %d country-years, G = %d countries; 95%% intervals use t(%d), clustered by country",
      nobs(twfe), G_CLUSTERS, DF_T),
    x = "Estimated coefficient", y = NULL,
    caption = "Few clusters: see inference_comparison.csv for wild cluster bootstrap p-values and their run status."
  ) + theme_yale()
save_figure(coefficient_plot, "twfe_focal_coefficients.png", 9, 4.5)

# -----------------------------------------------------------------------------
# 12. Diagnostics, run log, and run summary
# -----------------------------------------------------------------------------
to_json_primitive <- function(x) {
  if (inherits(x, "fixest_fitstat")) x <- unclass(x)
  if (is.factor(x)) return(as.character(x))
  if (inherits(x, c("Date", "POSIXct", "POSIXlt"))) return(as.character(x))
  if (is.list(x)) {
    out <- lapply(x, to_json_primitive)
    names(out) <- names(x)
    return(out)
  }
  if (is.atomic(x)) {
    nm <- names(x)
    out <- as.vector(x)
    if (!is.null(nm)) names(out) <- nm
    return(out)
  }
  as.character(x)
}

model_fit_stats <- tryCatch(
  to_json_primitive(fixest::fitstat(twfe, c("n", "r2", "ar2", "wr2"))),
  error = function(e) {
    list(note = paste("Could not extract fit statistics:", conditionMessage(e)))
  }
)

run_log <- list(
  project = "Yale Pre-Doctoral Fellowship — R Coding Sample",
  author = "Solomon Dejenie",
  run_timestamp = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
  r_version = as.character(getRversion()),
  platform = R.version$platform,
  study_period = c(CFG$start_year, CFG$end_year),
  world_bank_region_code = CFG$region_code,
  raw_data_source_this_run = as.list(setNames(raw_manifest$source_this_run, raw_manifest$variable)),
  country_metadata_source_this_run = metadata_source,
  indicator_codes = as.list(INDICATORS),
  outcome = OUTCOME,
  focal_exposures = as.list(FOCAL_TERMS),
  controls = as.list(CONTROLS),
  estimator = "Two-way fixed effects with country-clustered standard errors",
  formula = paste(deparse(model_formula), collapse = " "),
  sample = list(
    initial_panel = list(countries = panel_counts$countries,
                         country_year_obs = panel_counts$obs,
                         years = N_YEARS, balanced_frame = panel_is_balanced_frame),
    regression_sample = list(countries = estimation_counts$countries,
                             country_year_obs = estimation_counts$obs,
                             pct_of_initial_obs = round(100 * estimation_counts$obs / panel_counts$obs, 2)),
    flow = sample_flow,
    matches_earlier_reported_sizes = all(prior_check$matches)
  ),
  panel = panel_diagnostics,
  estimation_n = nobs(twfe),
  estimation_countries = n_analysis_countries,
  inference = inference_status,
  model_fit_statistics = model_fit_stats,
  independent_verification_max_abs_difference = max_abs_difference,
  verification_tolerance = CFG$verification_tol
)
write_json_file(run_log, "run_log.json")

session_path <- file.path(OUTPUT_ROOT, "diagnostics", "session_info.txt")
writeLines(capture.output(sessionInfo()), session_path)
register_output(session_path)

summary_path <- file.path(OUTPUT_ROOT, "logs", "RUN_SUMMARY.txt")
register_output(summary_path)
register_output(LOG_FILE)

fmt_p <- function(x) ifelse(is.na(x), "not run", sprintf("%.4f", x))
boot_summary_lines <- if (boot_status == "completed") {
  boot_results |>
    mutate(line = sprintf("  %-27s %-10s p = %s  (%s, B = %d)",
                          term, weight_type, fmt_p(p_boot), mode, B_effective)) |>
    pull(line)
} else {
  paste0("  Wild cluster bootstrap status: ", boot_status, " — ", boot_note)
}

summary_lines <- c(
  "YALE PRE-DOCTORAL R RESEARCH PIPELINE — RUN SUMMARY",
  "====================================================",
  paste("Run time:", run_log$run_timestamp),
  paste("R version:", run_log$r_version),
  paste("Study period:", CFG$start_year, "to", CFG$end_year),
  "",
  "SAMPLE TRANSPARENCY",
  sprintf("  Initial panel:     %d countries x %d years = %s country-year rows",
          panel_counts$countries, N_YEARS, format(panel_counts$obs, big.mark = ",")),
  sprintf("  Regression sample: %d countries, %s country-year observations (%.1f%% of initial rows)",
          estimation_counts$countries, format(estimation_counts$obs, big.mark = ","),
          100 * estimation_counts$obs / panel_counts$obs),
  sprintf("  Matches sizes reported in earlier drafts: %s", all(prior_check$matches)),
  "  Step-by-step attrition: outputs/tables/sample_flow.csv",
  "",
  "SMALL-CLUSTER INFERENCE",
  sprintf("  Clusters (countries) G = %d; t reference df = %d; below %d-cluster threshold: %s",
          G_CLUSTERS, DF_T, CFG$small_cluster_threshold, G_CLUSTERS < CFG$small_cluster_threshold),
  sprintf("  Cluster sizes: min %d, median %.1f, max %d observations",
          small_cluster_summary$min_obs_per_cluster,
          small_cluster_summary$median_obs_per_cluster,
          small_cluster_summary$max_obs_per_cluster),
  boot_summary_lines,
  "",
  paste("Maximum verification difference:", format(max_abs_difference, scientific = TRUE)),
  paste("Verification passed:", max_abs_difference <= CFG$verification_tol),
  "",
  "Files written by this run:",
  paste0("- ", sort(OUTPUT_FILES))
)
writeLines(summary_lines, summary_path)

log_msg("INFO", "All pipeline stages completed.")
log_msg("INFO", "Outputs saved under: ", OUTPUT_ROOT)
log_msg("INFO", "Research pipeline completed successfully.")

invisible(list(
  countries = ssa_map,
  panel = panel,
  coverage = coverage,
  descriptive_statistics = descriptive_stats,
  sample_flow = sample_flow,
  sample_by_country = sample_by_country,
  estimation_sample = analysis,
  model = twfe,
  focal_coefficients = focal_table,
  inference_comparison = inference_comparison,
  leave_one_country_out = loco_rows,
  verification = verification
))
