# AGENT.md — Breast Cancer Survival Analysis (`RREAAAPP`)

This file defines the binding rules, environment constraints, analytical standards, and deliverable conventions for agents working in this workspace (`SURVIVAL PRACTISE`).

---

## 1. Project Identity & Framework
- **Project:** Breast Cancer Survival Analysis (`Breast_cancer_survival_AAA.sav`)
- **Methodology Framework:** **RREAAAPP** (8 mandatory sequential stages):
  1. **R**eason — Define research question, outcome endpoint, and predictor scope.
  2. **R**ead — Import data, clean variable names, convert labelled values safely, and run schema checks.
  3. **E**xplore — Audit missingness, outliers, distributions, and entry errors; produce EDA visuals and baseline summaries.
  4. **A**ssume — Document and evaluate survival analysis assumptions (and explicitly flag unverifiable ones).
  5. **A**nalyse — Perform Kaplan–Meier estimation, survival landmarks (1-/3-/5-year, RMST, median + 95% CI), and log-rank tests.
  6. **A**ssess — Fit univariable & *a priori* multivariable Cox PH models, check functional form, interactions, PH assumption, diagnostics, and sensitivity models using `broom`.
  7. **P**resent — Compile publication-ready tables, aligned KM + number-at-risk plots, PH/diagnostic visuals, and narrative interpretations.
  8. **P**ublish — Deliver reproducible code, copied source dataset, HTML report, exported 300 DPI PNG figures, Word tables, and `session_info.txt`.

---

## 2. Locked Analytical Decisions
- **Survival endpoint:** `Surv(time, status == 1)` where:
  - `time` = follow-up time in months (`numeric`, observed range `2.633–133.800`).
  - `status` = event indicator (`0 = Censored`, `1 = Died`).
  - *Note:* There is no column literally named `outcome` in the source `.sav` file.
- **Identifier exclusion:** `id` is strictly a patient identifier and must **never** be included in regression or KM stratification. Document skipped IDs (`1–1266` vs `1,207` rows).
- **Missing data strategy:**
  - **Primary model:** Complete-case analysis.
  - **Sensitivity analysis:** Retain patients with missing `histgrad`, `er`, or `pr` using an explicit `"Unknown"` factor level (and report exact `n` and event counts for every model).
- **Paired continuous vs. categorical predictors:**
  - Never include both members of a redundant pair simultaneously in the same multivariable Cox model:
    - Tumor size: `pathsize` (continuous, cm) **vs.** `pathscat` (categorical: `<= 2 cm`, `2–5 cm`, `> 5 cm`; drop empty `0 cm` level after documenting it).
    - Lymph nodes: `lnpos` (continuous count, `0–35`) **vs.** `ln_yesno` (binary: `No` / `Yes`).
  - Evaluate **both** versions in univariable and multivariable sensitivity analyses.
- **Model building strategy:** Use ***a priori* clinical variables** rather than automated stepwise screening. Respect events-per-variable (EPV) constraints rigorously (only `72` total deaths in the full cohort, fewer in complete-case models).
- **Low event rate reporting:** Alongside median survival (95% CI, labeled `NR` if not reached), always report **1-, 3-, and 5-year survival probabilities (95% CI)**, reverse-KM median follow-up, and restricted mean survival time (RMST, `tau = 60` months).
- **Significance threshold:** Two-sided `alpha = 0.05`. Always report exact effect estimates, 95% confidence intervals, and p-values (avoid relying solely on significance stars).

---

## 3. Environment & Strict Package Constraints
- **R version:** `R 4.6.1` (`C:\Program Files\R\R-4.6.1\bin\Rscript.exe`).
- **Rule:** **Do NOT install new R packages.** Work strictly with already-installed packages.
- **Verified installed core packages:**
  - Import & wrangling: `haven`, `tidyverse`, `janitor`, `scales`, `splines`, `MASS`
  - Summaries & tables: `gtsummary`, `gt`, `cardx`, `broom.helpers`, `knitr`
  - Survival & tidying: `survival`, `broom`
  - Plotting & layout: `ggplot2` (via `tidyverse`), `patchwork`, `gridExtra`, `ragg`
  - Report rendering: `rmarkdown`, `markdown`, `commonmark`, `litedown`, `htmltools`, `base64enc`, `xfun`, `xml2`
- **Confirmed NOT installed (do NOT load or require):** `survminer`, `ggsurvfit`, `flextable`, `officer`, `huxtable`, `kableExtra`, `naniar`, `VIM`, `car`, `cowplot`, `GGally`, `corrplot`, `survRM2`, `adjustedCurves`, `openxlsx`, `quarto`.
- **Pandoc note:** `rmarkdown::pandoc_available()` is currently `FALSE` on this machine.
  - Render the `.Rmd` HTML report using installed `knitr` + `markdown` / `litedown` (no Pandoc required), while keeping YAML/markdown clean so it also knits in RStudio if opened later.
  - Build editable Word `.docx` tables via `gt::as_word()` wrapped in minimal OOXML using built-in .NET `System.IO.Compression.ZipFile` (and save companion `.csv` / `.rtf` tables via `gt::gtsave()` as needed). No external packages required.

---

## 4. Directory Layout & Reproducibility Standards
```text
SURVIVAL PRACTISE/
├── AGENT.md
├── implementation.md
├── data/
│   └── Breast_cancer_survival_AAA.sav   # Copied raw source file (never mutate!)
├── R/
│   └── breast_cancer_survival_RREAAAPP.R
├── reports/
│   ├── breast_cancer_survival_report.Rmd
│   └── breast_cancer_survival_report.html
└── outputs/
    ├── figures/                          # 300 DPI PNG exports
    ├── tables/                           # Word (.docx) + companion (.csv / .rtf) tables
    └── session_info.txt
```
- **Raw data immutability:** Never modify `data/Breast_cancer_survival_AAA.sav`. Use relative paths anchored at the project root.
- **Reproducibility:** Set `set.seed(20261219)` at the top of the analysis script even for deterministic steps, and record `sessionInfo()` at the end.
- **Reporting standard:** Align narrative and tables with STROBE cohort-study reporting guidance (transparent `n`, events, missingness, unadjusted vs adjusted estimates, limitations, and unverifiable assumptions).
- **Code quality:** Use explicit `dplyr`/`tidyr`/`ggplot2` tidyverse pipelines, `broom::tidy()` / `broom::glance()` for model outputs, descriptive labels, consistent ggplot theme (`theme_minimal()` base), and colorblind-safe palettes.

---

## 5. Execution Guardrail
- Never execute analysis code or overwrite deliverables until the user approves `implementation.md`.
- On any unexpected data anomaly, model convergence warning, or PH violation, document it transparently and follow the remediation strategy defined in `implementation.md`.
