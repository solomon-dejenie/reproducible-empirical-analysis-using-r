# Public Debt, Interest Burdens, and Private-Sector Credit in Sub-Saharan Africa

**A reproducible panel-econometrics research code sample, implemented in R and Python**

![R](https://img.shields.io/badge/R-fixest%20%7C%20clubSandwich-276DC3?logo=r&logoColor=white)
![Python](https://img.shields.io/badge/Python-pyfixest%20%7C%20statsmodels-3776AB?logo=python&logoColor=white)
![Data](https://img.shields.io/badge/data-World%20Bank%20WDI-00356B)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

> **Research question.** Conditional on country and year fixed effects, how are central government debt and the interest burden of that debt associated with private-sector credit in Sub-Saharan Africa?

This repository is a self-contained, fully scripted empirical project: it pulls data from the World Bank API, audits coverage, tracks every sample restriction, estimates a two-way fixed-effects model, **verifies the estimates independently**, and applies **small-cluster inference corrections**. It is written to be read, rerun and checked.

| Implementation | File | Stack |
|---|---|---|
| **R** (primary coding sample) | [`yale_predoc.R`](yale_predoc.R) | `fixest`, `clubSandwich`, `fwildclusterboot`, `ggplot2` |
| **Python** (notebook, same outputs) | [`Yale_Public_Finance_Reproducible_Analysis.ipynb`](Yale_Public_Finance_Reproducible_Analysis.ipynb) | `pandas`, `pyfixest`, `statsmodels` |

---

## What makes this sample rigorous

- **Sample transparency.** The nominal panel and the estimation sample are different objects, and the pipeline reports both. Every stage that drops observations is logged, charted and written to disk (`sample_flow.csv`, `sample_flow.png`, `sample_selection.md`).
- **Independent verification.** The two-way fixed-effects coefficients are re-derived with explicit country × year dummy OLS and must agree to a tolerance of 1e-8. The check is part of every run and is recorded in the run log.
- **Honest small-cluster inference.** The estimation sample has few clusters, so conventional cluster-robust standard errors over-reject. The pipeline adds **CR2 + Satterthwaite** (Pustejovsky & Tipton 2018) and a **wild cluster bootstrap with Webb weights** (Cameron, Gelbach & Miller 2008; MacKinnon & Webb 2017). A method that cannot run is reported as `unavailable` or `failed`; no results are fabricated for it.
- **Specification comparison.** Full, debt-only, interest-only and controls-only models are reported side by side, so no coefficient is shown without the context that explains it.
- **Cross-language parity.** The Python notebook ends with a check that compares its sample counts, coefficients and CR2 results against the R outputs.
- **Conditional associations, not causal claims.** Interpretation is limited accordingly throughout.

## Research design

| Role | Variable | WDI indicator |
|---|---|---|
| Outcome | Domestic credit to private sector (% of GDP) | `FS.AST.PRVT.GD.ZS` |
| Main exposure | Central government debt (% of GDP) | `GC.DOD.TOTL.GD.ZS` |
| Secondary exposure | Interest payments (% of revenue) | `GC.XPN.INTP.RV.ZS` |
| Control | GDP growth (annual %) | `NY.GDP.MKTP.KD.ZG` |
| Control | Inflation, consumer prices (annual %) | `FP.CPI.TOTL.ZG` |
| Control | Tax revenue (% of GDP) | `GC.TAX.TOTL.GD.ZS` |

**Panel:** 48 Sub-Saharan African economies (World Bank region `SSF`), 2000–2023.

**Estimator:** two-way fixed effects with country-clustered standard errors,

```
PrivateCredit_it = β₁ · Debt_it + β₂ · InterestBurden_it + X_it′γ + α_i + δ_t + ε_it
```

where `α_i` and `δ_t` are country and year fixed effects and `X_it` collects the three controls. The coefficients β₁ and β₂ are identified from within-country variation over time.

## Sample transparency

Fiscal data in the region are sparse, so the estimation sample is a small fraction of the nominal panel. The reference R run produced:

| Stage | Countries | Observations |
|---|---:|---:|
| Raw panel (all SSA economies) | 48 | 1,152 |
| Complete cases (outcome, both exposures, controls) | 13 | 114 |
| Model estimation sample (after fixed-effect singleton removal) | 11 | 107 |

Seven observations are removed by fixed-effect singleton handling. The binding constraint is central government debt coverage. The estimates therefore describe the economies with complete fiscal accounts, **not Sub-Saharan Africa as a whole**, and the pipeline says so explicitly in `outputs/diagnostics/sample_selection.md`.

![Sample flow](outputs/diagnostics/sample_flow.png)

## Estimates

![TWFE focal coefficients](outputs/figures/twfe_focal_coefficients.png)

Full tables are generated on every run:

| Table | Contents |
|---|---|
| `outputs/tables/twfe_focal_coefs.csv` | Focal coefficients, clustered SEs, 95% CIs |
| `outputs/tables/twfe_full_table.csv` | Full coefficient table (all regressors) |
| `outputs/tables/specification_comparison.csv` | Full / debt-only / interest-only / controls-only |
| `outputs/tables/small_cluster_inference.csv` | CR2 + Satterthwaite and wild bootstrap results |
| `outputs/tables/inference_comparison.csv` | Cluster-robust *t*(G − 1), normal approximation and wild bootstrap-t, side by side |
| `outputs/tables/small_cluster_summary.csv` | Number of clusters, reference df, cluster-size distribution |
| `outputs/tables/twfe_independent_verification.csv` | TWFE vs. dummy-OLS coefficient parity |

### Headline results

Two-way fixed effects, 107 country-years across 11 countries. Standard errors are clustered by country; the p-value and 95% CI use a *t* reference with G − 1 = 10 degrees of freedom. Bootstrap p-values come from the restricted wild cluster bootstrap-t.

| Exposure | Estimate | Cluster-robust SE | p (t, 10 df) | 95% CI (t, 10 df) | Wild bootstrap p (Rademacher) | Wild bootstrap p (Webb) |
|---|---:|---:|---:|---|---:|---:|
| Central government debt (% GDP) | −0.160 | 0.116 | 0.197 | [−0.418, 0.098] | 0.302 | 0.296 |
| Interest payments (% revenue) | 0.297 | 0.199 | 0.168 | [−0.148, 0.741] | 0.249 | 0.257 |

**Reading the results.** Neither exposure is statistically distinguishable from zero under any of the inference methods, and the confidence intervals are wide. The debt coefficient is negative and the interest coefficient positive, but both intervals contain zero (and values of either sign), so the sample does not support a firm conclusion in either direction. With so few clusters the data cannot rule out economically meaningful effects, nor confirm them. These are conditional associations, not causal estimates.

**Why the inference method matters here.** The estimation sample has 11 clusters (2 to 18 observations each, median 10; the largest contributes 16.8% of observations), well below the roughly 30 clusters often cited as a threshold for reliable cluster-robust asymptotics. A normal approximation gives smaller p-values (0.167 for debt, 0.137 for interest) than the *t* reference or the bootstrap, which is why the pipeline reports the more conservative versions and keeps the normal approximation only for comparison. The Rademacher bootstrap uses full enumeration of all 2,048 sign patterns; the Webb bootstrap uses 9,999 random draws. Bootstrap confidence intervals by test inversion are not computed.

Full side-by-side output: `outputs/tables/inference_comparison.csv` and `outputs/tables/small_cluster_summary.csv`.

## Workflow

```mermaid
flowchart LR
    A[World Bank WDI API] --> B[SSA panel<br/>48 economies, 2000-2023]
    B --> C[Coverage audit<br/>and descriptives]
    C --> D[Sample flow<br/>48 → 13 → 11 countries]
    D --> E[TWFE with<br/>clustered SEs]
    E --> F[Specification<br/>comparison]
    E --> G[Independent verification<br/>dummy OLS]
    E --> H[Small-cluster inference<br/>CR2 + wild bootstrap]
    F --> I[Tables, figures,<br/>run log]
    G --> I
    H --> I
```

## Repository structure

```
Yale_Public_Finance_Research/
├── yale_predoc.R                                       # R pipeline (primary coding sample)
├── Yale_Public_Finance_Reproducible_Analysis.ipynb     # Python implementation, same outputs
├── README.md
├── REPRODUCIBILITY.md                                  # environment, determinism, verification layers
├── CITATION.cff
├── LICENSE
├── requirements.R                                      # R dependencies
├── requirements.txt                                    # Python dependencies
├── data/
│   ├── raw/                                            # cached WDI downloads (Python)
│   └── processed/                                      # analysis panels
├── outputs/                                            # R outputs
│   ├── figures/  tables/  diagnostics/  logs/
│   └── RUN_SUMMARY.txt
└── outputs_python/                                     # Python outputs (never overwrites R outputs)
```

## Reproduce

Run everything from the project root.

**R** (4.1 or later; the script installs missing packages automatically)

```bash
Rscript yale_predoc.R
```

Optional packages enable the small-cluster methods: `clubSandwich` (CR2 + Satterthwaite) and `fwildclusterboot` (wild bootstrap; install with `remotes::install_github("s3alfisc/fwildclusterboot")`, which needs Rtools on Windows). `requirements.R` installs the CRAN packages in one step.

**Python** (3.10 or later)

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
jupyter nbconvert --to notebook --execute Yale_Public_Finance_Reproducible_Analysis.ipynb --inplace
```

Both pipelines log package versions, sample counts and a data fingerprint. See [`REPRODUCIBILITY.md`](REPRODUCIBILITY.md) for details.

> **Data vintage.** WDI values are revised over time, so a later download can change coverage and estimates. The run logs record when the data were retrieved.

## Limitations

- **Selected, small estimation sample.** Economies with complete fiscal reporting differ systematically from those without.
- **Few clusters.** Inference is fragile at this cluster count even with CR2 and bootstrap corrections; estimates should be read as indicative.
- **Association, not causation.** Reverse causality, omitted time-varying shocks and measurement error are not ruled out by fixed effects.
- **Related exposures.** Debt stock and interest burden move together, which is why the debt-only and interest-only specifications are reported alongside the full model.

## Skills demonstrated

Panel econometrics (two-way fixed effects, clustered inference) · small-sample inference (CR2, Satterthwaite, wild cluster bootstrap) · sample-selection and missing-data accounting · API-based data acquisition with retries and integrity checks · independent estimator verification · reproducible research engineering · dual-language implementation and cross-language validation (R and Python)

## Citation

See [`CITATION.cff`](CITATION.cff). Data: World Bank, *World Development Indicators*, https://databank.worldbank.org/source/world-development-indicators.

**References**

- Cameron, A. C., Gelbach, J. B., & Miller, D. L. (2008). Bootstrap-based improvements for inference with clustered errors. *Review of Economics and Statistics*, 90(3), 414–427.
- MacKinnon, J. G., & Webb, M. D. (2017). Wild bootstrap inference for wildly different cluster sizes. *Journal of Applied Econometrics*, 32(2), 233–254.
- Pustejovsky, J. E., & Tipton, E. (2018). Small-sample methods for cluster-robust variance estimation and hypothesis testing in fixed effects models. *Journal of Business & Economic Statistics*, 36(4), 672–683.

## Author

**Solomon Dejenie** · Computer Science and Data Instructor, Kombolcha Polytechnic College · MScFE candidate, WorldQuant University

Contact: *add email, LinkedIn and GitHub profile links*
