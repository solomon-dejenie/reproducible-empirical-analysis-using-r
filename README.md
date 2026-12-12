# A Reproducible Empirical Analysis Using R and Python

### Public Debt, Government Interest Burdens, and Private-Sector Credit in Sub-Saharan Africa

**Research Coding Sample | Yale Tobin Pre-Doctoral Fellowship**

| Project Information | Details |
|---|---|
| **Author** | Solomon Dejenie |
| **Research Area** | Public Finance and Financial Regulation |
| **Programming Languages** | R and Python |
| **Research Methods** | Panel Econometrics, Fixed-Effects Estimation, Robustness Analysis |
| **Geographic Focus** | Sub-Saharan Africa |

---

## Welcome

This repository presents a reproducible empirical research project examining the relationship between public debt, government interest-payment burdens, and private-sector credit in Sub-Saharan Africa.

Prepared as a research coding sample for the **Yale Tobin Pre-Doctoral Fellowship**, the project demonstrates an applied quantitative research workflow implemented in both **R and Python**.

The research combines data preparation, exploratory analysis, panel-data econometrics, statistical inference, robustness assessment, visualization, and research reporting.

The repository is structured to enable academic reviewers to access the research implementation, inspect the empirical outputs, understand the methodology, and follow the steps required to reproduce the analysis.

## Quick Access — Reviewer Resources

The following resources provide direct access to the principal research materials.

| Resource | Description |
|---|---|
| **[Reviewer Report (HTML)](outputs/reviewer_report.html)** | Browser-readable report presenting the research design, empirical analysis, results, tables, figures, and methodological discussion. |
| **[Professional Coding Sample (PDF)](outputs/Yale_R_Code_Sample.pdf)** | Formatted academic coding sample with selected code excerpts and explanations. |
| **[R Implementation](R_implementation/Yale_predoc.R)** | R source code for data preparation, econometric estimation, statistical inference, and analytical output generation. |
| **[Python Implementation](Python_implementation/Yale_Public_Finance_Reproducible_Analysis.ipynb)** | Jupyter Notebook implementation demonstrating the empirical workflow using Python. |
| **[Reproducibility Guide](documentation/reproducibility.md)** | Instructions covering the software environment, data requirements, execution steps, and research-output generation. |

### Recommended reviewer navigation

1. Read the **Reviewer Report** for the research motivation, empirical approach, and findings.
2. Examine the **PDF Coding Sample** for a concise presentation of the implementation.
3. Review the **R and Python source code** to inspect the analytical procedures.
4. Consult the **Reproducibility Guide** to understand the computational workflow and reproduce the analysis.

---

## 1. Research Overview

### Research motivation

Public borrowing and government debt-service obligations may influence domestic financial conditions and the availability of credit to private-sector borrowers.

Understanding these relationships is particularly relevant in developing economies, where public financing requirements and financial-sector development interact.

This project investigates these relationships using country-level panel data for Sub-Saharan Africa.

### Main research questions

1. How is public debt associated with private-sector credit?
2. What relationship exists between government interest-payment burdens and private-sector credit?
3. How robust are the estimated relationships across alternative empirical specifications and sensitivity analyses?

### Empirical focus

The analysis uses private-sector credit as the principal outcome variable and examines public debt and government interest-payment burdens as key explanatory variables.

Additional macroeconomic controls are incorporated according to the empirical specifications.

---

## 2. Empirical Methodology

The research follows a structured empirical workflow:

1. **Data collection and preparation** — organize country-year observations and prepare the analytical panel.
2. **Data quality assessment** — examine variable coverage, missing observations, and sample composition.
3. **Exploratory analysis** — produce descriptive statistics and research visualizations.
4. **Panel-data estimation** — estimate two-way fixed-effects specifications.
5. **Statistical inference** — apply country-clustered standard errors where specified.
6. **Robustness assessment** — compare alternative specifications and sensitivity checks.
7. **Research reporting** — generate analytical tables, figures, logs, and supporting documentation.

The implementation is designed to make the analytical workflow transparent and independently inspectable.

---

## 3. Programming Implementations

The repository includes R and Python implementations to demonstrate applied programming and quantitative research capabilities.

### 3.1 R implementation

**[Open the complete R implementation — Yale_predoc.R](R_implementation/Yale_predoc.R)**

The R implementation provides the principal empirical workflow, including:

- Data preparation and transformation.
- Descriptive statistics and visualization.
- Panel-data econometric estimation.
- Two-way fixed-effects models.
- Country-clustered statistical inference.
- Robustness and sensitivity analysis.
- Research output generation.

### 3.2 Python implementation

**[Open the Python implementation — Jupyter Notebook](Python_implementation/Yale_Public_Finance_Reproducible_Analysis.ipynb)**

The Python implementation demonstrates the empirical workflow using Python-based statistical computing and data analysis.

It provides reviewers with an additional implementation to inspect, including:

- Data manipulation and analytical preparation.
- Statistical analysis and visualization.
- Econometric model implementation.
- Research-output generation.
- Computational verification and reproducibility components, where implemented.

The two implementations should be interpreted according to their documented specifications. Differences in samples, estimators, or inference procedures should be checked before treating their numerical results as directly equivalent.

---

## 4. Research Report and Supporting Outputs

### Reviewer report

**[Read the complete Reviewer Report (HTML)](outputs/reviewer_report.html)**

The HTML report provides a convenient browser-based presentation of the research, including the empirical workflow, methodological discussion, tables, figures, and reported results.

### PDF coding sample

**[View the Professional R Coding Sample (PDF)](outputs/Yale_R_Code_Sample.pdf)**

The PDF provides a structured academic presentation of the implementation, with selected source-code excerpts and supporting explanations.

### Supporting analytical materials

- `outputs/figures/` — research visualizations and analytical figures.
- `outputs/tables/` — descriptive statistics, regression results, and supporting tables.
- `outputs/logs/` — execution records and model summaries.

---

## 5. Reproducibility and Research Transparency

Reproducibility is a central component of this research submission.

A dedicated guide is provided to help reviewers understand the computational environment, data requirements, execution process, and expected analytical outputs.

**[Read the Reproducibility Guide — reproducibility.md](documentation/reproducibility.md)**

The guide should document:

- Required software and package dependencies.
- Data sources and access instructions.
- Data preparation and variable definitions.
- Steps for executing the R implementation.
- Steps for executing the Python notebook.
- Expected outputs and output-directory structure.
- Random seeds and computational settings, where applicable.
- Known limitations and instructions for interpreting results.

Where datasets are subject to external licensing or distribution restrictions, their sources and retrieval instructions should be documented rather than redistributing restricted data.

---

## 6. Repository Structure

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
├── Python_implementation/
│   └── Yale_Public_Finance_Reproducible_Analysis.ipynb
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
    ├── data_sources.md
    └── reproducibility.md
```

*This is the intended repository organization. Ensure that the published file locations match the links above.*

---

## 7. Software and Analytical Tools

The project uses the following computational tools and libraries, as applicable to each implementation.

### R environment

- R — statistical computing and empirical analysis.
- `dplyr` — data manipulation.
- `ggplot2` — statistical visualization.
- `readr` — data import.
- `fixest` — fixed-effects econometric estimation.
- `knitr` — reproducible reporting.

### Python environment

- Python — scientific and statistical computing.
- `pandas` — data manipulation.
- `NumPy` — numerical computing.
- `Matplotlib` — data visualization.
- `statsmodels` — statistical and econometric analysis.
- `Jupyter Notebook` — interactive research development and documentation.

The precise package versions and execution requirements should be specified in the reproducibility documentation or environment files.

---

## 8. Academic and Research Purpose

This repository is submitted as a demonstration of applied quantitative research skills relevant to public finance, financial regulation, and empirical economic research.

It highlights the integration of:

- Programming and statistical computing.
- Applied econometric methods.
- Country-panel data analysis.
- Quantitative research design.
- R and Python implementation.
- Reproducible analytical workflows.
- Research documentation and communication.

The materials are provided to support transparent academic evaluation of the research process, computational implementation, and empirical analysis.

---

## 9. Author

**Solomon Dejenie**

Data Analyst | Econometrics and Time Series | Financial Engineering

MSc Financial Engineering Candidate  
Foundation of Financial Engineering — WorldQuant University

**GitHub Profile:** [github.com/solomon-dejenie](https://github.com/solomon-dejenie)

**Research Repository:** A Reproducible Empirical Analysis Using R and Python

---

*Prepared for academic review — Yale Tobin Pre-Doctoral Fellowship.*

*Empirical findings should be interpreted in accordance with the sample coverage, model assumptions, empirical specifications, and limitations documented in the accompanying research materials.*
