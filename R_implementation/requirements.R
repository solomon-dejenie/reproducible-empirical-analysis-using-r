# Installs the CRAN dependencies of yale_predoc.R (R >= 4.1; the script uses the native pipe |>).
# yale_predoc.R also installs missing packages automatically; this file makes setup explicit.

required <- c("httr2", "jsonlite", "dplyr", "tidyr", "purrr",
              "readr", "fixest", "ggplot2", "tibble", "rlang")
optional <- c("clubSandwich")   # CR2 + Satterthwaite small-cluster inference

install_if_missing <- function(pkgs) {
  missing <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing)) install.packages(missing, repos = "https://cloud.r-project.org")
}
install_if_missing(required)
install_if_missing(optional)

# Optional: wild cluster bootstrap (needs Rtools on Windows)
if (!requireNamespace("fwildclusterboot", quietly = TRUE)) {
  install_if_missing("remotes")
  try(remotes::install_github("s3alfisc/fwildclusterboot"), silent = TRUE)
}
