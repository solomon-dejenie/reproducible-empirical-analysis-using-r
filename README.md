<div align="center">

# A Reproducible Empirical Analysis Using R

### Public Debt, Government Interest Burdens, and Private-Sector Credit in Sub-Saharan Africa

**Research Coding Sample · Yale Tobin Pre-Doctoral Fellowship**

[![R](https://img.shields.io/badge/Language-R-276DC3?logo=r&logoColor=white)](R_implementation/Yale_predoc.R)
[![Method](https://img.shields.io/badge/Method-Panel%20Econometrics-00356B)](#-empirical-methodology)
[![Reproducible](https://img.shields.io/badge/Research-Reproducible-B39A5B)](#-reproducibility-and-transparency)

**Solomon Dejenie** · Public Finance and Financial Regulation

</div>

---

## 🚀 Start Here: Reviewer Resources

Click any button to open the material directly. Everything needed for a full review is in these three documents.

<div align="center">

## Research Documentation & Reproducible Materials

The following materials provide access to the academic coding sample, empirical findings, and complete research implementation.

| Resource | Description | Access |
|:---:|---|:---:|
| 📄 **Coding Sample (PDF)** | Professionally formatted academic document presenting the research question, methodology, selected line-numbered code excerpts, empirical tables, figures, reproducibility procedures, and research limitations. | [View PDF]([outputs/Yale_R_Code_Sample.pdf](https://solomon-dejenie.github.io/reproducible-empirical-analysis-using-r/outputs/Yale_R_Code_Sample.pdf?utm_source=chatgpt.com)) · [Download PDF](outputs/Yale_R_Code_Sample.pdf) |
| 🌐 **Reviewer Report (HTML)** | Browser-based research report presenting the empirical analysis, regression tables, visualizations, and methodological discussion. | [View HTML Report](https://htmlpreview.github.io/?https://github.com/solomon-dejenie/reproducible-empirical-analysis-using-r/blob/main/outputs/reviewer_report.html) |
| 💻 **R Implementation** | Complete reproducible R source code covering data preparation, econometric estimation, statistical inference, model verification, and output generation. | [View R Source](https://github.com/solomon-dejenie/reproducible-empirical-analysis-using-r/blob/main/yale_predoc.R) |

**Reproducibility:** The complete implementation and supporting research materials are provided to facilitate independent examination and replication of the empirical workflow.
</div>

> **Suggested review path (about 20 minutes):** 🌐 read the **Reviewer Report** for the research story → 📄 open the **PDF** for a concise view of the implementation → 💻 consult the **R source** to verify any step.
>
> *HTML report not rendering?* Download the raw file from [`outputs/reviewer_report.html`](outputs/reviewer_report.html) and open it locally in a browser.

---

## 📚 Quick Navigation

| Section | Jump to |
|---|---|
| 🔎 Research overview | [Go](#-research-overview) |
| 🧪 Empirical methodology | [Go](#-empirical-methodology) |
| 🗂️ Repository structure | [Go](#%EF%B8%8F-repository-structure) |
| 📦 Outputs and supporting files | [Go](#-outputs-and-supporting-files) |
| ♻️ Reproducibility | [Go](#%EF%B8%8F-reproducibility-and-transparency) |
| 🛠️ Software | [Go](#%EF%B8%8F-software-and-tools) |
| 👤 Author | [Go](#-author) |

---

## 🔎 Research Overview

Public borrowing and government debt-service obligations can influence domestic financial conditions and the availability of credit to private borrowers. This is especially relevant in developing economies, where public financing needs and financial-sector development interact.

**Research questions**

1. How is public debt associated with private-sector credit?
2. How are government interest-payment burdens associated with private-sector credit?
3. How do these relationships behave across alternative specifications and robustness checks?

**Empirical focus.** Private-sector credit is the principal outcome. Public debt and government interest-payment burdens are the key explanatory variables, with macroeconomic controls added according to each specification.

---

## 🧪 Empirical Methodology

| Step | Stage | Description |
|:-:|---|---|
| 1 | **Data preparation** | Organize country-year observations into an analytical panel. |
| 2 | **Data quality** | Examine variable coverage, missing observations, and sample composition. |
| 3 | **Exploratory analysis** | Descriptive statistics and visualizations. |
| 4 | **Panel estimation** | Two-way fixed-effects (country and year) specifications. |
| 5 | **Inference** | Country-clustered standard errors, with small-sample alternatives where specified. |
| 6 | **Robustness** | Alternative specifications and sensitivity checks. |
| 7 | **Reporting** | Tables, figures, logs, and reproducible documentation. |

Estimates are conditional associations and should not be read as causal effects. See the limitations in the [Reviewer Report](https://htmlpreview.github.io/?https://github.com/solomon-dejenie/reproducible-empirical-analysis-using-r/blob/main/outputs/reviewer_report.html) and the [PDF](outputs/Yale_R_Code_Sample.pdf).

---

## 🗂️ Repository Structure

```text
reproducible-empirical-analysis-using-r/
├── README.md
├── LICENSE
├── .gitignore
├── R_implementation/
│   └── Yale_predoc.R               ← complete R source
├── data/
│   ├── README.md                   ← data documentation
│   ├── raw/
│   └── processed/
├── outputs/
│   ├── reviewer_report.html        ← browser-readable report
│   ├── Yale_R_Code_Sample.pdf      ← formatted coding sample
│   ├── figures/
│   ├── tables/
│   └── logs/
└── documentation/
    ├── research_methodology.md
    └── data_sources.md
```

---

## 📦 Outputs and Supporting Files

| Folder | Contents |
|---|---|
| [`outputs/figures/`](outputs/figures/) | Research visualizations and diagnostic figures. |
| [`outputs/tables/`](outputs/tables/) | Descriptive statistics, regression results, and supporting tables (CSV). |
| [`outputs/logs/`](outputs/logs/) | Execution records and model summaries. |
| [`R_implementation/`](R_implementation/) | R source code. |
| [`data/`](data/) | Dataset documentation and, where permitted, processed data. |
| [`documentation/`](documentation/) | Methodology notes, variable definitions, and data sources. |

---

## ♻️ Reproducibility and Transparency

This repository provides the R source, data-source documentation, analytical outputs, and supporting reports needed to inspect the workflow.

- Run `R_implementation/Yale_predoc.R` from the repository root so relative paths resolve.
- Tables, figures, and logs are written to `outputs/`.
- Where raw data carry licensing or redistribution limits, sources and retrieval instructions are documented instead of redistributing the files.
- Package versions and execution requirements should be recorded in the project environment (for example, with `renv`).

---

## 🛠️ Software and Tools

| Tool | Purpose |
|---|---|
| **R** | Statistical computing and empirical analysis |
| **dplyr** | Data manipulation |
| **readr** | Data import |
| **fixest** | Fixed-effects econometric estimation |
| **ggplot2** | Statistical visualization |
| **knitr** | Reproducible reporting |

---

## 🎓 Academic and Research Purpose

This repository demonstrates applied quantitative research skills relevant to public finance, financial regulation, and empirical economics: programming and statistical computing, applied econometrics, country-panel analysis, reproducible workflows, and research communication.

---

## 👤 Author

**Solomon Dejenie**
Data Analyst · Econometrics and Time Series · Financial Engineering
MSc Financial Engineering Candidate, WorldQuant University

[![GitHub](https://img.shields.io/badge/GitHub-solomon--dejenie-181717?logo=github)](https://github.com/solomon-dejenie)

---

<div align="center">

<sub>Prepared for academic review · Yale Tobin Pre-Doctoral Fellowship.<br>
Results should be interpreted in light of the sample coverage, model assumptions, and limitations documented in the accompanying report.</sub>

[⬆ Back to top](#a-reproducible-empirical-analysis-using-r)

</div>
