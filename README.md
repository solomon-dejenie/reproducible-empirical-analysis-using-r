# A Reproducible Empirical Analysis Using R

### Public Debt, Government Interest Burdens, and Private-Sector Credit in Sub-Saharan Africa

**Research Coding Sample | Yale Tobin Pre-Doctoral Fellowship**

**Author:** Solomon Dejenie  
**Research Area:** Public Finance and Financial Regulation  
**Programming Language:** R  
**Research Focus:** Public Finance · Panel Econometrics · Financial Development · Reproducible Research

---

## Welcome

This repository presents a reproducible empirical research project examining the relationship between public debt, government interest-payment burdens, and private-sector credit in Sub-Saharan Africa.

Prepared as a research coding sample for the **Yale Tobin Pre-Doctoral Fellowship**, the project demonstrates an applied empirical workflow using R, including data preparation, exploratory analysis, panel-data econometrics, statistical inference, robustness assessment, and research reporting.

The repository is organized to help academic reviewers efficiently examine the research implementation, methodological documentation, empirical outputs, and reproducibility materials.

## Quick Access: Reviewer Resources

The following documents provide direct access to the principal research materials.

| Resource | Description |
|---|---|
| **[R Implementation — Yale_predoc.R](R_implementation/Yale_predoc.R)** | Complete R source code for the empirical research workflow, including data preparation, statistical analysis, model estimation, and output generation. |
| **[Reviewer Report — HTML](outputs/reviewer_report.html)** | Browser-readable research report presenting the empirical analysis, findings, tables, figures, and methodological discussion. |
| **[Professional R Coding Sample — PDF](outputs/Yale_R_Code_Sample.pdf)** | Formatted academic coding sample designed for convenient review, with selected code excerpts and supporting explanations. |

> **Suggested review order:** Begin with the HTML report to understand the research, examine the PDF coding sample for a concise presentation of the implementation, and then consult the complete R source code for technical verification.

---

## 1. Research Overview

### Research motivation

Public borrowing and government debt-service obligations can influence domestic financial conditions and the availability of credit to private-sector borrowers. Understanding these relationships is particularly relevant in developing economies, where public financing requirements and financial-sector development interact.

This project investigates these relationships in a Sub-Saharan African country-panel setting.

### Main research questions

1. How is public debt associated with private-sector credit?
2. What is the relationship between government interest-payment burdens and private-sector credit?
3. How do the estimated relationships behave across alternative empirical specifications and robustness checks?

### Empirical focus

The analysis considers private-sector credit as the principal outcome variable and examines public debt and government interest-payment burdens as key explanatory variables.

Additional macroeconomic controls are incorporated according to the empirical specifications.

---

## 2. Empirical Methodology

The research follows a structured empirical workflow:

1. **Data collection and preparation** — organize country-year observations and prepare the analytical panel.
2. **Data quality assessment** — examine variable coverage, missing observations, and sample composition.
3. **Exploratory analysis** — produce descriptive statistics and visualizations.
4. **Panel-data estimation** — estimate two-way fixed-effects specifications.
5. **Statistical inference** — use country-clustered standard errors where specified.
6. **Robustness assessment** — compare alternative specifications and sensitivity checks.
7. **Research reporting** — generate tables, figures, logs, and reproducible documentation.

The implementation is intended to make the analytical workflow transparent and independently inspectable.

---

## 3. Repository Structure

```text
reproducible-empirical-analysis-using-r/
│
├── README.md
├── LICENSE
├── .gitignore
│
├── R_implementation/
│   └── Yale_predoc.R
│
├── data/
│   ├── README.md
│   ├── raw/
│   └── processed/
│
├── outputs/
│   ├── figures/
│   ├── tables/
│   ├── logs/
│   ├── reviewer_report.html
│   └── Yale_R_Code_Sample.pdf
│
└── documentation/
    ├── research_methodology.md
    └── data_sources.md
```

*The structure above describes the intended organization. Individual files and folders should be included as they become available in the published repository.*

---

## 4. Additional Research Materials

### Source code

The complete R implementation is provided for reviewers who wish to inspect the analytical procedures, model specifications, data transformations, and output-generation process.

**[Open Yale_predoc.R](R_implementation/Yale_predoc.R)**

### Reviewer report

The HTML report provides a convenient overview of the research workflow and empirical results. It is intended to be read directly in a web browser.

**[Read the Reviewer Report](outputs/reviewer_report.html)**

### PDF coding sample

The PDF presents a structured, professionally formatted coding sample for academic evaluation and convenient offline review.

**[View the R Coding Sample (PDF)](outputs/Yale_R_Code_Sample.pdf)**

### Supporting materials

- `outputs/figures/` — research visualizations and analytical figures.
- `outputs/tables/` — descriptive statistics, regression results, and supporting tables.
- `outputs/logs/` — execution records and model summaries.
- `data/README.md` — dataset documentation and data access instructions.
- `documentation/` — research methodology, variable definitions, and data-source information.

---

## 5. Reproducibility and Research Transparency

Reproducibility is an important component of this research submission.

The repository is designed to provide access to:

- The R source code used in the empirical analysis.
- Documentation of data sources and variable preparation.
- Analytical outputs, including tables and figures.
- Model specifications and statistical results.
- Supporting research reports and coding documentation.

Where raw datasets are subject to external licensing or distribution restrictions, their sources and retrieval instructions should be documented rather than redistributing restricted files.

Researchers seeking to reproduce the analysis should consult the data documentation and source-code instructions before execution.

---

## 6. Software and Tools

The project uses the R statistical computing environment for empirical analysis and research reporting.

Relevant tools and packages include:

- **R** — statistical computing and empirical analysis.
- **dplyr** — data manipulation.
- **ggplot2** — statistical visualization.
- **readr** — data import.
- **fixest** — fixed-effects econometric estimation.
- **knitr** — reproducible reporting.

The precise package versions and execution requirements should be documented in the project environment or supplementary instructions.

---

## 7. Academic and Research Purpose

This repository is submitted as a demonstration of applied quantitative research skills relevant to public finance, financial regulation, and empirical economic research.

It highlights the integration of:

- Programming and statistical computing.
- Applied econometric methods.
- Country-panel data analysis.
- Quantitative research design.
- Reproducible analytical workflows.
- Research documentation and communication.

The materials are provided to support transparent academic evaluation of the research process and implementation.

---

## 8. Author

**Solomon Dejenie**

Data Analyst | Econometrics and Time Series | Financial Engineering

MSc Financial Engineering Candidate  
Foundation of Financial Engineering — WorldQuant University

**GitHub:** [github.com/solomon-dejenie](https://github.com/solomon-dejenie)

**Research Repository:** A Reproducible Empirical Analysis Using R

---

*Prepared for academic review — Yale Tobin Pre-Doctoral Fellowship.*

*The empirical results should be interpreted in accordance with the sample coverage, model assumptions, and limitations documented in the accompanying research report.*
