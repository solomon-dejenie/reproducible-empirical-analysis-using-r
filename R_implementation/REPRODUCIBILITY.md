# Reproducibility

This document describes how to rerun the analysis, what is deterministic, and how the results are checked.

## Environments

| | R pipeline | Python pipeline |
|---|---|---|
| Entry point | `yale_predoc.R` | `Yale_Public_Finance_Reproducible_Analysis.ipynb` |
| Language | R ≥ 4.1 (native pipe `\|>`) | Python ≥ 3.10 (tested with 3.12) |
| Dependencies | `requirements.R` (script also self-installs) | `requirements.txt` |
| Output root | `outputs/` | `outputs_python/` |
| Run from | project root | project root |

## Running

```bash
Rscript yale_predoc.R                       # R
jupyter nbconvert --to notebook --execute \
    Yale_Public_Finance_Reproducible_Analysis.ipynb --inplace    # Python
```

## Determinism

- **Seed.** Both pipelines use seed `42`.
- **Bootstrap.** Wild cluster bootstrap: Webb weights, 9,999 replications. R and Python use different random-number streams, so bootstrap p-values agree only up to Monte Carlo error.
- **Data.** Both pipelines download from the World Bank API v2. The Python notebook caches each download in `data/raw/` (set `REFRESH = True` to re-query) and records a SHA-256 hash of every cached file in `outputs_python/diagnostics/run_log.json`.
- **Data vintage.** WDI values are revised. A later download may change coverage, the sample and the estimates. Record the retrieval date alongside any reported result.

## Verification layers

1. **Integrity checks on the data.** Required columns, no join-suffix leftovers, no missing identifiers, no duplicate country-years, non-empty panel.
2. **Independent coefficient verification.** Focal TWFE coefficients are compared with an explicit country × year dummy OLS on the complete-case sample (tolerance `1e-8`). Result is stored in `twfe_independent_verification.csv` and `run_log.json`.
3. **Sample accounting.** Raw panel → complete cases → estimation sample after singleton removal, written to `sample_flow.csv` and `sample_selection.md`.
4. **Inference status.** `small_cluster_status.md` states which small-cluster methods ran, were unavailable or failed.
5. **Cross-language parity** (Python notebook, last section). When `outputs/` from the R run is present, the notebook compares sample counts, focal coefficients and CR2 results and writes `outputs_python/diagnostics/r_python_parity.csv`. Coefficients and counts should match to numerical tolerance; standard errors may differ in later digits because the libraries implement small-sample corrections through different code paths.
6. **Self-test of the Python CR2 implementation.** The notebook implements CR2 + Satterthwaite directly (R uses `clubSandwich`). Before use it asserts two analytic properties: for an intercept-only model with equal-sized clusters the CR2 variance equals the unbiased cluster-mean variance and the Satterthwaite degrees of freedom equal G − 1; and the CR2 adjustment satisfies its unbiasedness identity, including in a design with cluster fixed effects.

## Known differences between the two implementations

- **Wild bootstrap confidence intervals.** `fwildclusterboot` returns a bootstrap CI; the Python backend returns the bootstrap t statistic and p-value only, so CI columns are empty for that method in the Python output.
- **Bootstrap p-values of zero.** A reported p-value of 0 means the value is below 1/(reps + 1).
- **Nested fixed effects.** With country fixed effects nested in clusters, `I − H_gg` is singular. The Python CR2 uses the Moore–Penrose inverse square root, as is standard for absorbed effects.

## Troubleshooting

- `fwildclusterboot` fails to install: it needs a compiler toolchain (Rtools on Windows). The R pipeline still runs and reports the method as `unavailable`.
- `wildboottest` missing in Python: install with `pip install wildboottest`. The notebook reports the method as `failed` and continues.
- World Bank API timeouts: both pipelines retry with back-off. For Python, rerun the notebook; completed downloads are cached.
