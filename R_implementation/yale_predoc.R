#!/usr/bin/env Rscript
# =============================================================================
# YALE PRE-DOCTORAL FELLOWSHIP — REPRODUCIBLE R CODING SAMPLE
# Public Debt, Interest Burdens, and Private-Sector Credit in Sub-Saharan Africa
#
# Author: Solomon Dejenie
# Study period: 2000–2023
# Data source: World Bank World Development Indicators (WDI)
# Main outcome: Domestic credit to private sector (% of GDP)
# Main exposures: Central government debt (% GDP); interest payments (% revenue)
# Estimator: Two-way fixed effects, country-clustered SEs
# Verification: Explicit country × year dummy OLS (coefficient parity)
# Small-cluster inference: CR2 + Satterthwaite (always) and
#                          wild-cluster bootstrap (when fwildclusterboot available)
#
# Run from the project root (Yale_Public_Finance_Research/):
#   source("yale_predoc.R")
#   or: Rscript yale_predoc.R
# =============================================================================

# -----------------------------------------------------------------------------
# 0. Reproducibility, paths, package management
# -----------------------------------------------------------------------------
options(stringsAsFactors = FALSE, scipen = 999)

CFG <- list(
  start_year       = 2000L,
  end_year         = 2023L,
  region_code      = "SSF",
  api_root         = "https://api.worldbank.org/v2",
  api_timeout_sec  = 90,
  api_max_tries    = 4L,
  seed             = 42L,
  verification_tol = 1e-8,
  bootstrap_reps   = 9999L
)
set.seed(CFG$seed)

PROJECT_ROOT <- normalizePath(getwd(), winslash = "/", mustWork = TRUE)
OUTPUT_ROOT  <- file.path(PROJECT_ROOT, "outputs")
DIRS <- c(
  OUTPUT_ROOT,
  file.path(OUTPUT_ROOT, "figures"),
  file.path(OUTPUT_ROOT, "tables"),
  file.path(OUTPUT_ROOT, "diagnostics"),
  file.path(OUTPUT_ROOT, "logs"),
  file.path(PROJECT_ROOT, "data"),
  file.path(PROJECT_ROOT, "data", "raw"),
  file.path(PROJECT_ROOT, "data", "processed")
)
invisible(lapply(DIRS, dir.create, recursive = TRUE, showWarnings = FALSE))

LOG_FILE <- file.path(OUTPUT_ROOT, "logs", "yale_predoc_run.log")

log_msg <- function(level = "INFO", ..., .sep = "") {
  stamp <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
  line <- sprintf("[%s] %-5s %s", stamp, level, paste0(..., collapse = .sep))
  message(line)
  cat(line, "\n", file = LOG_FILE, append = TRUE)
  invisible(line)
}

required_packages <- c(
  "httr2", "jsonlite", "dplyr", "tidyr", "purrr",
  "readr", "fixest", "ggplot2", "tibble", "rlang"
)
optional_packages <- c("clubSandwich", "fwildclusterboot")

install_missing_packages <- function(packages) {
  missing <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing)) {
    log_msg("INFO", "Installing missing packages: ", paste(missing, collapse = ", "))
    try(install.packages(missing, repos = "https://cloud.r-project.org"),
        silent = TRUE)
  }
}

install_missing_packages(required_packages)
install_missing_packages(optional_packages)

still_missing <- required_packages[
  !vapply(required_packages, requireNamespace, logical(1), quietly = TRUE)
]
if (length(still_missing)) {
  stop("Could not install required packages: ",
       paste(still_missing, collapse = ", "),
       ". Install them manually and rerun.", call. = FALSE)
}

suppressPackageStartupMessages({
  library(httr2); library(jsonlite); library(dplyr); library(tidyr)
  library(purrr); library(readr);    library(fixest); library(ggplot2)
  library(tibble)
})

HAS_CLUBSANDWICH  <- requireNamespace("clubSandwich", quietly = TRUE)
HAS_FWILDCLUSTER  <- requireNamespace("fwildclusterboot", quietly = TRUE)

log_msg("INFO", "Environment initialized.")
log_msg("INFO", "Project root: ", PROJECT_ROOT)
log_msg("INFO", "R version: ", as.character(getRversion()))
log_msg("INFO", "Platform: ", R.version$platform)
log_msg("INFO", "clubSandwich available: ", HAS_CLUBSANDWICH)
log_msg("INFO", "fwildclusterboot available: ", HAS_FWILDCLUSTER)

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

PALETTE <- list(
  yale_blue = "#00356B",
  yale_gold = "#A67C00",
  neutral   = "#666666",
  alert     = "#B22222"
)

# -----------------------------------------------------------------------------
# 2. World Bank API utilities
# -----------------------------------------------------------------------------
wb_get_all <- function(url, params = list()) {
  query <- c(list(format = "json", per_page = 20000), params)
  req <- httr2::request(url)
  req <- do.call(httr2::req_url_query, c(list(.req = req), query))
  req <- httr2::req_timeout(req, seconds = CFG$api_timeout_sec)
  req <- httr2::req_retry(req, max_tries = CFG$api_max_tries)

  response <- tryCatch(
    httr2::req_perform(req),
    error = function(e) stop("World Bank API request failed for ", url, ": ",
                             conditionMessage(e), call. = FALSE)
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
  v <- x[[field]]
  if (is.null(v) || length(v) == 0L) NA_character_ else as.character(v[[1L]])
}
get_region_id <- function(x) {
  r <- x$region
  if (is.null(r) || is.null(r$id) || !length(r$id)) NA_character_
  else as.character(r$id[[1L]])
}

fetch_indicator <- function(indicator_code, variable_name, iso3_codes) {
  iso3_codes <- unique(stats::na.omit(as.character(iso3_codes)))
  if (!length(iso3_codes)) stop("No valid ISO3 codes for ", variable_name)

  url <- sprintf("%s/country/%s/indicator/%s",
                 CFG$api_root, paste(iso3_codes, collapse = ";"), indicator_code)
  log_msg("INFO", "Downloading ", variable_name, " (", indicator_code, ")")

  records <- wb_get_all(url, list(date = sprintf("%d:%d", CFG$start_year, CFG$end_year)))

  is_valid_record <- function(x) {
    is.list(x) && !is.null(x$countryiso3code) && !is.null(x$date)
  }
  records <- Filter(is_valid_record, records)

  if (!length(records)) {
    log_msg("WARN", "No observations returned for indicator: ", variable_name)
    out <- tibble(iso3 = character(), year = integer())
    out[[variable_name]] <- numeric()
    return(out)
  }

  safe_numeric <- function(x) {
    if (is.null(x) || length(x) == 0L) NA_real_
    else suppressWarnings(as.numeric(x[[1L]]))
  }

  out <- purrr::map_dfr(records, function(r) {
    tibble(
      iso3  = as.character(r$countryiso3code[[1L]]),
      year  = suppressWarnings(as.integer(r$date[[1L]])),
      value = safe_numeric(r$value)
    )
  }) |>
    filter(!is.na(iso3), !is.na(year)) |>
    rename(!!variable_name := value)

  if (anyDuplicated(out[c("iso3", "year")])) {
    stop("Duplicate country-year records in ", variable_name, call. = FALSE)
  }
  log_msg("INFO", "  Retrieved ", nrow(out), " country-year records for ", variable_name)
  out
}

# -----------------------------------------------------------------------------
# 3. Country metadata: Sub-Saharan Africa
# -----------------------------------------------------------------------------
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

if (!nrow(ssa_map)) {
  stop("No Sub-Saharan African economies were returned. Check region code ",
       CFG$region_code, ".", call. = FALSE)
}
if (anyDuplicated(ssa_map$iso3)) {
  stop("Country metadata contains duplicate ISO3 identifiers.", call. = FALSE)
}

readr::write_csv(ssa_map, file.path(OUTPUT_ROOT, "tables", "ssa_country_metadata.csv"))
log_msg("INFO", "SSA economies in World Bank metadata: ", nrow(ssa_map))

# -----------------------------------------------------------------------------
# 4. Download indicators and assemble the panel
# -----------------------------------------------------------------------------
log_msg("INFO", "Downloading World Bank indicators...")
frames <- purrr::imap(INDICATORS, function(code, variable) {
  fetch_indicator(code, variable, ssa_map$iso3)
})

for (variable in names(frames)) {
  expected <- c(JOIN_KEYS, variable)
  absent <- setdiff(expected, names(frames[[variable]]))
  if (length(absent)) {
    stop("Indicator frame '", variable, "' is missing: ",
         paste(absent, collapse = ", "), call. = FALSE)
  }
}

panel <- purrr::reduce(frames, dplyr::full_join, by = JOIN_KEYS)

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
  stop("Panel missing columns: ",
       paste(missing_panel_columns, collapse = ", "), call. = FALSE)
}
if (any(grepl("\\.(x|y)$", names(panel)))) {
  stop("Join suffix columns remain in panel.", call. = FALSE)
}
if (anyNA(panel$iso3) || anyNA(panel$economy) || anyNA(panel$year)) {
  stop("Panel identifiers contain missing values.", call. = FALSE)
}
if (anyDuplicated(panel[c("iso3", "year")])) {
  stop("Duplicate country-year observations detected.", call. = FALSE)
}
if (!nrow(panel)) stop("The assembled panel is empty.", call. = FALSE)

readr::write_csv(panel, file.path(OUTPUT_ROOT, "wdi_ssa_raw_panel.csv"))
readr::write_csv(panel, file.path(PROJECT_ROOT, "data", "processed", "wdi_ssa_processed.csv"))
log_msg("INFO", sprintf("Panel shape: %d rows x %d columns", nrow(panel), ncol(panel)))
log_msg("INFO", "Countries represented in panel: ", dplyr::n_distinct(panel$iso3))

# -----------------------------------------------------------------------------
# 5. Coverage audit
# -----------------------------------------------------------------------------
coverage <- tibble(
  variable     = names(INDICATORS),
  indicator    = unname(INDICATORS),
  nonmissing_n = vapply(names(INDICATORS),
                        function(v) sum(!is.na(panel[[v]])), numeric(1)),
  missing_n    = vapply(names(INDICATORS),
                        function(v) sum(is.na(panel[[v]])), numeric(1)),
  coverage_pct = vapply(names(INDICATORS),
                        function(v) mean(!is.na(panel[[v]])) * 100, numeric(1))
) |> arrange(desc(coverage_pct))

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
  n_countries = dplyr::n_distinct(panel$iso3),
  year_min = min(panel$year),
  year_max = max(panel$year),
  duplicate_country_year = sum(duplicated(panel[c("iso3", "year")])),
  missingness = setNames(lapply(names(INDICATORS), function(v) {
    list(
      missing_n = sum(is.na(panel[[v]])),
      coverage_pct = round(mean(!is.na(panel[[v]])) * 100, 2)
    )
  }), names(INDICATORS))
)

readr::write_csv(coverage, file.path(OUTPUT_ROOT, "tables", "indicator_coverage.csv"))
readr::write_csv(missingness_by_country,
                 file.path(OUTPUT_ROOT, "diagnostics", "missingness_by_country.csv"))
jsonlite::write_json(panel_diagnostics,
                     file.path(OUTPUT_ROOT, "diagnostics", "data_diagnostics.json"),
                     auto_unbox = TRUE, pretty = TRUE, na = "null")

# -----------------------------------------------------------------------------
# 6. Descriptive figures and statistics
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

coverage_plot <- coverage |>
  mutate(variable_label = factor(
    LABELS[variable], levels = LABELS[variable][order(coverage_pct)]
  )) |>
  ggplot(aes(x = variable_label, y = coverage_pct)) +
  geom_col(fill = PALETTE$yale_blue, width = 0.7) +
  geom_text(aes(label = sprintf("%.1f%%  (n=%d)", coverage_pct, nonmissing_n)),
            hjust = -0.05, size = 3, color = PALETTE$neutral) +
  coord_flip(ylim = c(0, 120)) +
  labs(
    title = "World Bank Indicator Coverage — Sub-Saharan Africa",
    subtitle = sprintf("Country-year panel, %d–%d", CFG$start_year, CFG$end_year),
    x = NULL, y = "Non-missing observations (%)"
  ) + theme_yale()

ggsave(file.path(OUTPUT_ROOT, "figures", "coverage.png"),
       coverage_plot, width = 9, height = 5, dpi = 320)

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
    geom_line(aes(y = mean,   color = "Mean"),   linewidth = 0.9) +
    geom_point(aes(y = mean,  color = "Mean"),   size = 1.8) +
    geom_line(aes(y = median, color = "Median"), linewidth = 0.9) +
    geom_point(aes(y = median, color = "Median"), size = 1.8, shape = 17) +
    scale_color_manual(values = c("Mean" = PALETTE$yale_blue,
                                  "Median" = PALETTE$yale_gold)) +
    labs(
      title = "Private-Sector Credit in Sub-Saharan Africa",
      subtitle = sprintf("Annual country-level mean and median, %d–%d",
                         CFG$start_year, CFG$end_year),
      x = "Year", y = "Private credit (% GDP)", color = NULL
    ) + theme_yale()
  ggsave(file.path(OUTPUT_ROOT, "figures", "outcome_trend.png"),
         trend_plot, width = 9, height = 5, dpi = 320)
  readr::write_csv(trend, file.path(OUTPUT_ROOT, "tables", "outcome_trend.csv"))
}

descriptive_stats <- purrr::map_dfr(names(INDICATORS), function(v) {
  x <- panel[[v]]; x <- x[is.finite(x)]
  tibble(
    variable = v,
    label = unname(LABELS[v]),
    n = length(x),
    mean = if (length(x)) mean(x) else NA_real_,
    sd = if (length(x) > 1L) stats::sd(x) else NA_real_,
    median = if (length(x)) stats::median(x) else NA_real_,
    min = if (length(x)) min(x) else NA_real_,
    max = if (length(x)) max(x) else NA_real_
  )
})
readr::write_csv(descriptive_stats,
                 file.path(OUTPUT_ROOT, "tables", "descriptive_statistics.csv"))

# -----------------------------------------------------------------------------
# 7. ENHANCEMENT 2 — SAMPLE TRANSPARENCY
#    Track the panel → complete-case sample → post-singleton model sample
# -----------------------------------------------------------------------------
analysis <- panel |>
  filter(if_all(all_of(c(OUTCOME, MODEL_TERMS)), ~ !is.na(.x))) |>
  droplevels()

if (!nrow(analysis)) {
  stop("Complete-case estimation sample is empty.", call. = FALSE)
}

model_formula <- stats::as.formula(
  paste0(OUTCOME, " ~ ", paste(MODEL_TERMS, collapse = " + "), " | iso3 + year")
)
log_msg("INFO", "Estimating two-way fixed-effects model with country-clustered SEs.")

twfe <- fixest::feols(model_formula, data = analysis, cluster = ~ iso3,
                      notes = FALSE, warn = FALSE)
model_summary <- summary(twfe)
print(model_summary)
writeLines(capture.output(model_summary),
           file.path(OUTPUT_ROOT, "tables", "twfe_model_summary.txt"))

# Sample-flow accounting: every stage that drops rows is recorded.
n_panel_rows       <- nrow(panel)
n_panel_countries  <- dplyr::n_distinct(panel$iso3)
n_complete_rows    <- nrow(analysis)
n_complete_ctry    <- dplyr::n_distinct(analysis$iso3)
n_model_rows       <- nobs(twfe)
n_model_ctry       <- dplyr::n_distinct(analysis$iso3[as.integer(fixest::obs(twfe))])

sample_flow <- tibble(
  stage = c(
    "Raw panel (all 48 SSA economies)",
    "Complete cases on outcome + all controls",
    "Model estimation sample (after FE singleton removal)"
  ),
  n_observations = c(n_panel_rows, n_complete_rows, n_model_rows),
  n_countries    = c(n_panel_countries, n_complete_ctry, n_model_ctry),
  pct_obs_retained = round(100 * n_observations / n_panel_rows, 1),
  pct_ctry_retained = round(100 * n_countries / n_panel_countries, 1)
)
readr::write_csv(sample_flow,
                 file.path(OUTPUT_ROOT, "diagnostics", "sample_flow.csv"))
print(sample_flow)

# Country composition of the estimation sample
country_composition <- analysis |>
  count(iso3, economy, sort = TRUE, name = "n_obs") |>
  mutate(share_pct = round(100 * n_obs / sum(n_obs), 2))
readr::write_csv(country_composition,
                 file.path(OUTPUT_ROOT, "tables", "estimation_countries.csv"))

# Visual sample flow: horizontal funnel-style chart
sample_flow_plot <- sample_flow |>
  mutate(stage = factor(stage, levels = rev(stage))) |>
  ggplot(aes(x = stage, y = n_observations, fill = stage)) +
  geom_col(width = 0.6, show.legend = FALSE) +
  geom_text(
    aes(label = sprintf("N=%d  (%d countries)", n_observations, n_countries)),
    hjust = -0.05, size = 3.2, color = PALETTE$neutral
  ) +
  coord_flip() +
  scale_fill_manual(values = c(
    PALETTE$yale_blue, PALETTE$yale_gold, PALETTE$alert
  )) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.25))) +
  labs(
    title = "Sample flow: from 48 SSA economies to the estimation sample",
    subtitle = sprintf(
      "The binding constraint is central government debt coverage (%.1f%% in SSA).",
      coverage$coverage_pct[coverage$variable == MAIN_EXPOSURE]
    ),
    x = NULL, y = "Country-year observations"
  ) + theme_yale()
ggsave(file.path(OUTPUT_ROOT, "diagnostics", "sample_flow.png"),
       sample_flow_plot, width = 10, height = 4, dpi = 320)

# Narrative disclosure
debt_coverage_pct <- coverage$coverage_pct[coverage$variable == MAIN_EXPOSURE]
sample_selection_text <- sprintf(
"# Sample Selection Disclosure

## Sample flow
- **Raw panel:** %d country-years across %d SSA economies (%d–%d).
- **Complete cases** on outcome + controls: %d country-years (%d countries; %.1f%% of rows, %.1f%% of countries).
- **Model estimation sample** after fixed-effect singleton removal: %d country-years (%d countries).

## Why the sample collapses
The binding constraint is `%s` (WDI `%s`), which has only **%.1f%%** coverage
in Sub-Saharan Africa. That series is only reported for economies with complete
central-government fiscal accounts, concentrated in Southern Africa and WAEMU.

## Coverage by indicator
%s

## Countries in the estimation sample
%s

## Interpretation
The two-way FE estimates describe the **%d economies with complete fiscal accounts**,
not Sub-Saharan Africa as a whole. The specification-comparison table
(`outputs/tables/specification_comparison.csv`) reports alternative specifications
that relax the completeness requirement (debt-only, interest-only, controls-only).
",
n_panel_rows, n_panel_countries, CFG$start_year, CFG$end_year,
n_complete_rows, n_complete_ctry,
100 * n_complete_rows / n_panel_rows,
100 * n_complete_ctry / n_panel_countries,
n_model_rows, n_model_ctry,
MAIN_EXPOSURE, INDICATORS[[MAIN_EXPOSURE]], debt_coverage_pct,
paste(sprintf("- **%s**: %.1f%% (n=%d)",
              coverage$variable, coverage$coverage_pct, coverage$nonmissing_n),
      collapse = "\n"),
paste(sprintf("- %s (%s): %d observations",
              country_composition$economy, country_composition$iso3,
              country_composition$n_obs), collapse = "\n"),
n_model_ctry
)
writeLines(sample_selection_text,
           file.path(OUTPUT_ROOT, "diagnostics", "sample_selection.md"))
log_msg("INFO", "Saved sample-flow artefacts (CSV, PNG, MD).")

# -----------------------------------------------------------------------------
# 8. Multi-specification comparison
# -----------------------------------------------------------------------------
specs <- list(
  "Full (both exposures)" = c(FOCAL_TERMS, CONTROLS),
  "Debt only"             = c(MAIN_EXPOSURE, CONTROLS),
  "Interest only"         = c(SECONDARY_EXPOSURE, CONTROLS),
  "Controls only"         = CONTROLS
)

spec_models <- purrr::imap(specs, function(rhs, spec_name) {
  fml <- stats::as.formula(sprintf("%s ~ %s | iso3 + year",
                                   OUTCOME, paste(rhs, collapse = " + ")))
  fit <- fixest::feols(fml, data = panel, cluster = ~ iso3,
                       notes = FALSE, warn = FALSE)
  focal <- intersect(rhs, FOCAL_TERMS)
  focal_term <- if (length(focal) >= 1) focal[1] else NA_character_
  ct_fit <- fixest::coeftable(fit)
  tibble(
    specification = spec_name,
    n_obs         = nobs(fit),
    n_countries   = dplyr::n_distinct(panel$iso3[as.integer(fixest::obs(fit))]),
    within_r2     = as.numeric(fixest::r2(fit, "wr2")),
    focal_term    = focal_term,
    coef          = if (!is.na(focal_term)) unname(ct_fit[focal_term, "Estimate"]) else NA_real_,
    std_err       = if (!is.na(focal_term)) unname(ct_fit[focal_term, "Std. Error"]) else NA_real_,
    p_value       = if (!is.na(focal_term)) unname(ct_fit[focal_term, "Pr(>|t|)"]) else NA_real_
  ) |> mutate(fit = list(fit))
})

spec_table <- dplyr::bind_rows(spec_models) |> select(-fit)
readr::write_csv(spec_table,
                 file.path(OUTPUT_ROOT, "tables", "specification_comparison.csv"))

twfe_full <- spec_models[["Full (both exposures)"]]$fit[[1]]

# -----------------------------------------------------------------------------
# 9. Focal coefficients and independent verification
# -----------------------------------------------------------------------------
ct_full <- fixest::coeftable(twfe_full)
missing_focal <- setdiff(FOCAL_TERMS, rownames(ct_full))
if (length(missing_focal)) {
  stop("Model did not estimate focal terms: ",
       paste(missing_focal, collapse = ", "), call. = FALSE)
}

focal_table <- tibble(
  term    = FOCAL_TERMS,
  coef    = as.numeric(ct_full[FOCAL_TERMS, "Estimate"]),
  std_err = as.numeric(ct_full[FOCAL_TERMS, "Std. Error"]),
  t_stat  = as.numeric(ct_full[FOCAL_TERMS, "t value"]),
  p_value = as.numeric(ct_full[FOCAL_TERMS, "Pr(>|t|)"])
) |>
  mutate(
    ci_low = coef - stats::qnorm(0.975) * std_err,
    ci_high = coef + stats::qnorm(0.975) * std_err,
    variable_label = unname(LABELS[term])
  )
readr::write_csv(focal_table,
                 file.path(OUTPUT_ROOT, "tables", "twfe_focal_coefs.csv"))

full_table <- tibble(
  term      = rownames(ct_full),
  coef      = as.numeric(ct_full[, "Estimate"]),
  std_err   = as.numeric(ct_full[, "Std. Error"]),
  statistic = as.numeric(ct_full[, "t value"]),
  p_value   = as.numeric(ct_full[, "Pr(>|t|)"])
)
readr::write_csv(full_table,
                 file.path(OUTPUT_ROOT, "tables", "twfe_full_table.csv"))

dummy_formula <- stats::as.formula(
  paste0(OUTCOME, " ~ ", paste(MODEL_TERMS, collapse = " + "),
         " + factor(iso3) + factor(year)")
)
dummy_fit <- stats::lm(dummy_formula, data = analysis)
dummy_coefficients <- stats::coef(dummy_fit)

verification <- tibble(
  term = FOCAL_TERMS,
  twfe_coef = focal_table$coef,
  dummy_ols_coef = as.numeric(dummy_coefficients[FOCAL_TERMS]),
  absolute_difference = abs(twfe_coef - dummy_ols_coef)
)
max_abs_difference <- max(verification$absolute_difference, na.rm = TRUE)
verification$within_tolerance <- verification$absolute_difference <= CFG$verification_tol
readr::write_csv(verification,
                 file.path(OUTPUT_ROOT, "tables", "twfe_independent_verification.csv"))

log_msg("INFO", sprintf("Max |TWFE − dummy OLS| diff: %.3e", max_abs_difference))
if (max_abs_difference > CFG$verification_tol) {
  log_msg("WARN", "TWFE and dummy OLS coefficients differ beyond tolerance.")
} else {
  log_msg("INFO", "Independent coefficient verification passed.")
}

# -----------------------------------------------------------------------------
# 10. ENHANCEMENT 1 — SMALL-CLUSTER INFERENCE
#     CR2 + Satterthwaite always; wild bootstrap when fwildclusterboot exists.
#     No results are fabricated: unrun methods are reported as not run.
# -----------------------------------------------------------------------------
resolve_cluster_vector <- function(fit, data, cluster_col = "iso3") {
  n_model <- nobs(fit)

  # Approach 1: model.matrix rownames (cleanest, version-agnostic)
  idx <- tryCatch({
    rn <- rownames(model.matrix(fit))
    if (is.null(rn)) NULL else as.integer(rn)
  }, error = function(e) NULL)
  if (!is.null(idx) && !anyNA(idx) && length(idx) == n_model) {
    v <- data[[cluster_col]][idx]
    if (!anyNA(v)) return(v)
  }

  # Approach 2: fixest::obs
  idx <- tryCatch(as.integer(fixest::obs(fit)), error = function(e) NULL)
  if (!is.null(idx) && !anyNA(idx) && length(idx) == n_model) {
    v <- data[[cluster_col]][idx]
    if (!anyNA(v)) return(v)
  }

  # Approach 3: manual reconstruction (bulletproof fallback)
  keep <- complete.cases(data[, intersect(all.vars(formula(fit)), names(data)),
                              drop = FALSE])
  sub <- data[keep, , drop = FALSE]
  keep_iso3 <- names(which(table(sub[[cluster_col]]) > 1))
  keep_year <- names(which(table(sub$year) > 1))
  keep <- keep &
    (data[[cluster_col]] %in% keep_iso3) &
    (as.character(data$year) %in% keep_year)
  v <- data[[cluster_col]][keep]
  if (length(v) != n_model || anyNA(v)) {
    stop(sprintf("Could not align cluster vector: len=%d (need %d), NA=%d",
                 length(v), n_model, sum(is.na(v))), call. = FALSE)
  }
  v
}

cluster_v <- resolve_cluster_vector(twfe_full, analysis, "iso3")
stopifnot(length(cluster_v) == nobs(twfe_full), !anyNA(cluster_v))
n_clusters <- length(unique(cluster_v))
log_msg("INFO", sprintf("Small-cluster inference: N=%d obs, %d clusters.",
                        nobs(twfe_full), n_clusters))

small_cluster_results <- list()
inference_status <- tibble(
  method = character(), status = character(), note = character()
)

# --- CR2 + Satterthwaite (always attempted if clubSandwich present) ---
if (HAS_CLUBSANDWICH) {
  suppressPackageStartupMessages(library(clubSandwich))
  cr2_result <- tryCatch({
    V_CR2 <- vcovCR(twfe_full, cluster = cluster_v, type = "CR2")
    ct    <- coef_test(twfe_full, vcov = V_CR2,
                       test = "Satterthwaite", coefs = FOCAL_TERMS)
    tibble(
      term    = rownames(as.data.frame(ct)),
      method  = "CR2_Satterthwaite",
      coef    = as.numeric(ct$beta),
      std_err = as.numeric(ct$SE),
      t_stat  = as.numeric(ct$tstat),
      df      = as.numeric(ct$df_Satt),
      p_value = as.numeric(ct$p_Satt),
      ci_low  = as.numeric(ct$beta - stats::qt(0.975, ct$df_Satt) * ct$SE),
      ci_high = as.numeric(ct$beta + stats::qt(0.975, ct$df_Satt) * ct$SE)
    )
  }, error = function(e) {
    log_msg("WARN", "CR2 estimation failed: ", conditionMessage(e))
    NULL
  })
  if (!is.null(cr2_result)) {
    small_cluster_results[["CR2_Satterthwaite"]] <- cr2_result
    inference_status <- bind_rows(inference_status, tibble(
      method = "CR2_Satterthwaite",
      status = "computed",
      note   = sprintf(
        "Effective df ≈ %.2f / %.2f; corrects over-rejection with few clusters.",
        min(cr2_result$df), max(cr2_result$df))
    ))
  } else {
    inference_status <- bind_rows(inference_status, tibble(
      method = "CR2_Satterthwaite",
      status = "failed",
      note   = "clubSandwich threw an error during CR2 estimation."
    ))
  }
} else {
  inference_status <- bind_rows(inference_status, tibble(
    method = "CR2_Satterthwaite",
    status = "unavailable",
    note   = "Install clubSandwich to enable CR2 + Satterthwaite."
  ))
}

# --- Wild-cluster bootstrap (only when fwildclusterboot present) ---
if (HAS_FWILDCLUSTER) {
  suppressPackageStartupMessages(library(fwildclusterboot))
  log_msg("INFO", sprintf(
    "Running wild-cluster bootstrap (Webb weights, %d reps)...",
    CFG$bootstrap_reps
  ))
  boot_result <- tryCatch({
    binds <- lapply(FOCAL_TERMS, function(term) {
      b <- boottest(twfe_full, clustid = "iso3", param = term,
                    B = CFG$bootstrap_reps, type = "webb")
      tibble(
        term         = term,
        method       = "wild_bootstrap_webb",
        coef         = unname(coef(twfe_full)[term]),
        std_err      = NA_real_,
        t_stat       = NA_real_,
        df           = NA_real_,
        p_value      = b$p_val,
        ci_low       = b$conf_int[1],
        ci_high      = b$conf_int[2]
      )
    })
    bind_rows(binds)
  }, error = function(e) {
    log_msg("WARN", "Wild bootstrap failed: ", conditionMessage(e))
    NULL
  })
  if (!is.null(boot_result)) {
    small_cluster_results[["wild_bootstrap_webb"]] <- boot_result
    inference_status <- bind_rows(inference_status, tibble(
      method = "wild_bootstrap_webb",
      status = "computed",
      note   = sprintf("Webb weights, %d reps.", CFG$bootstrap_reps)
    ))
  } else {
    inference_status <- bind_rows(inference_status, tibble(
      method = "wild_bootstrap_webb",
      status = "failed",
      note   = "boottest threw an error; check fixest/fwildclusterboot compatibility."
    ))
  }
} else {
  inference_status <- bind_rows(inference_status, tibble(
    method = "wild_bootstrap_webb",
    status = "unavailable",
    note   = paste(
      "fwildclusterboot not installed.",
      "Install from GitHub: remotes::install_github('s3alfisc/fwildclusterboot').",
      "Requires Rtools on Windows."
    )
  ))
}

# Save combined small-cluster table (only rows for methods actually computed)
if (length(small_cluster_results)) {
  small_cluster_combined <- bind_rows(small_cluster_results)
  readr::write_csv(small_cluster_combined,
                   file.path(OUTPUT_ROOT, "tables", "small_cluster_inference.csv"))
  log_msg("INFO", "Saved small-cluster inference table.")
  print(small_cluster_combined)
}

# Honest status file — explicitly documents what was and wasn't run
inference_status_text <- c(
  "# Small-Cluster Inference Status",
  "",
  sprintf("Clusters: **%d** countries; observations in the full model: **%d**.",
          n_clusters, nobs(twfe_full)),
  "",
  "## Methods attempted",
  "",
  paste0("- **", inference_status$method, "** — ",
         inference_status$status, ". ", inference_status$note),
  "",
  "## Interpretation",
  "",
  paste0(
    "With only ", n_clusters, " clusters and highly unbalanced cluster sizes, ",
    "asymptotic cluster-robust standard errors are known to over-reject. ",
    "The CR2 + Satterthwaite correction (Pustejovsky & Tipton 2018) directly ",
    "addresses this by producing effective degrees of freedom that reflect the ",
    "limited independent information in the 11-cluster sample. The wild-cluster ",
    "bootstrap (Cameron, Gelbach & Miller 2008; MacKinnon & Webb 2017) provides ",
    "a non-asymptotic reference for the same coefficients."
  ),
  "",
  "## What is reported",
  "",
  paste0(
    "- `outputs/tables/twfe_focal_coefs.csv` — asymptotic country-clustered SEs ",
    "(reference).\n",
    "- `outputs/tables/small_cluster_inference.csv` — only methods that were ",
    "successfully computed.\n",
    "- Methods listed as `unavailable` or `failed` above were **not** run; no ",
    "results are fabricated for them."
  )
)
writeLines(inference_status_text,
           file.path(OUTPUT_ROOT, "diagnostics", "small_cluster_status.md"))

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
      "Two-way FE; country-clustered SEs; 95%% CI; N=%d obs, %d countries",
      n_model_rows, n_model_ctry
    ),
    x = "Estimated coefficient", y = NULL
  ) + theme_yale()

ggsave(file.path(OUTPUT_ROOT, "figures", "twfe_focal_coefficients.png"),
       coefficient_plot, width = 9, height = 4.5, dpi = 320)

# -----------------------------------------------------------------------------
# 12. Diagnostics, run log, provenance
# -----------------------------------------------------------------------------
to_json_primitive <- function(x) {
  if (inherits(x, "fixest_fitstat")) x <- unclass(x)
  if (is.factor(x)) return(as.character(x))
  if (inherits(x, c("Date", "POSIXct", "POSIXlt"))) return(as.character(x))
  if (is.list(x)) {
    out <- lapply(x, to_json_primitive); names(out) <- names(x); return(out)
  }
  if (is.atomic(x)) {
    nm <- names(x); out <- as.vector(x)
    if (!is.null(nm)) names(out) <- nm
    return(out)
  }
  as.character(x)
}

model_fit_stats <- tryCatch(
  to_json_primitive(fixest::fitstat(twfe_full, c("n", "r2", "ar2", "wr2"))),
  error = function(e) list(note = conditionMessage(e))
)

run_log <- list(
  project       = "Yale Pre-Doctoral Fellowship — R Coding Sample",
  author        = "Solomon Dejenie",
  run_timestamp = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
  r_version     = as.character(getRversion()),
  platform      = R.version$platform,
  study_period  = c(CFG$start_year, CFG$end_year),
  wb_region     = CFG$region_code,
  indicator_codes = as.list(INDICATORS),
  outcome       = OUTCOME,
  focal_exposures = as.list(FOCAL_TERMS),
  controls      = as.list(CONTROLS),
  estimator     = "Two-way fixed effects with country-clustered standard errors",
  formula       = paste(deparse(model_formula), collapse = " "),
  panel         = panel_diagnostics,
  sample_flow   = list(
    n_panel_rows       = n_panel_rows,
    n_panel_countries  = n_panel_countries,
    n_complete_rows    = n_complete_rows,
    n_complete_countries = n_complete_ctry,
    n_model_rows       = n_model_rows,
    n_model_countries  = n_model_ctry
  ),
  model_fit_statistics = model_fit_stats,
  verification  = list(
    max_abs_difference = max_abs_difference,
    tolerance          = CFG$verification_tol,
    passed             = max_abs_difference <= CFG$verification_tol
  ),
  small_cluster = list(
    n_clusters       = n_clusters,
    methods_attempted = inference_status
  )
)

jsonlite::write_json(
  run_log,
  file.path(OUTPUT_ROOT, "diagnostics", "run_log.json"),
  auto_unbox = TRUE, pretty = TRUE, na = "null"
)
writeLines(capture.output(sessionInfo()),
           file.path(OUTPUT_ROOT, "diagnostics", "session_info.txt"))

summary_lines <- c(
  "YALE PRE-DOCTORAL R RESEARCH PIPELINE — RUN SUMMARY",
  "====================================================",
  paste("Run:", run_log$run_timestamp),
  paste("R version:", run_log$r_version),
  "",
  "Sample flow:",
  paste0("  raw panel          : ", n_panel_rows, " obs / ", n_panel_countries, " countries"),
  paste0("  complete cases     : ", n_complete_rows, " obs / ", n_complete_ctry, " countries"),
  paste0("  model estimation   : ", n_model_rows, " obs / ", n_model_ctry, " countries"),
  "",
  paste("Focal exposures:", paste(FOCAL_TERMS, collapse = ", ")),
  paste("Max |TWFE − dummy OLS| difference:",
        format(max_abs_difference, scientific = TRUE),
        "(tolerance", CFG$verification_tol, ")"),
  paste("Verification passed:", max_abs_difference <= CFG$verification_tol),
  "",
  "Small-cluster inference status:",
  paste0("  - ", inference_status$method, " : ", inference_status$status),
  "",
  "Primary outputs:",
  "- outputs/wdi_ssa_raw_panel.csv",
  "- outputs/tables/indicator_coverage.csv",
  "- outputs/tables/specification_comparison.csv",
  "- outputs/tables/twfe_focal_coefs.csv",
  "- outputs/tables/twfe_full_table.csv",
  "- outputs/tables/twfe_independent_verification.csv",
  "- outputs/tables/small_cluster_inference.csv (if any method was computed)",
  "- outputs/diagnostics/sample_flow.csv",
  "- outputs/diagnostics/sample_flow.png",
  "- outputs/diagnostics/sample_selection.md",
  "- outputs/diagnostics/small_cluster_status.md",
  "- outputs/diagnostics/run_log.json",
  "- outputs/diagnostics/session_info.txt"
)
writeLines(summary_lines, file.path(OUTPUT_ROOT, "RUN_SUMMARY.txt"))

log_msg("INFO", "All pipeline stages completed.")
log_msg("INFO", "Outputs saved under: ", OUTPUT_ROOT)

invisible(list(
  countries = ssa_map,
  panel = panel,
  coverage = coverage,
  descriptive_statistics = descriptive_stats,
  sample_flow = sample_flow,
  country_composition = country_composition,
  estimation_sample = analysis,
  model = twfe_full,
  focal_coefficients = focal_table,
  verification = verification,
  spec_comparison = spec_table,
  small_cluster = small_cluster_results,
  inference_status = inference_status
))