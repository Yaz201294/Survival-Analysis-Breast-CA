# Implementation Plan — Breast Cancer Survival Analysis (`RREAAAPP`)

> **Status:** Executed and verified (2026-12-19) — all RREAAAPP stages completed using strictly pre-installed packages (`R 4.6.1`).
> **Notes on execution:** Placed explicit clinical interior knots `splines::ns(lnpos, knots = c(1, 3))` because >75% of `lnpos` values equal `0`; built valid OPC forward-slash `.docx` archives via .NET `ZipArchive`; rendered self-contained HTML report via `R/render_report.R` (`knitr` + `markdown`, no Pandoc required).
> **Rules & constraints:** See [AGENT.md](file:///c:/Users/Acer/OneDrive/Desktop/SURVIVAL%20PRACTISE/AGENT.md).

---

## Verified Starting Snapshot (Metadata Only)
A read-only metadata check of the uploaded `Breast_cancer_survival_AAA.sav` established:
- **Dimensions:** `1,207` rows × `11` columns (`id` spans `1–1,266`; `59` IDs are absent).
- **Survival outcome:** `status` (`0 = Censored`: `1,135` [94.0%]; `1 = Died`: `72` [6.0%]) and `time` (`Time (months)`, range `2.633–133.800`, median `42.967`). No variable is literally named `outcome`.
- **Variables & missingness (all labelled `Unknown` codes are already stored as `NA`):**
  - `id` — numeric (`0` NA; `1,207` unique) — patient identifier, excluded from modeling
  - `age` — numeric, *Age (years)* (`0` NA; range `22–88`, median `56`)
  - `pathsize` — numeric, *Pathologic Tumor Size (cm)* (`86` NA [7.1%]; range `0.1–7.0`, median `1.5`)
  - `lnpos` — numeric, *Positive Axillary Lymph Nodes* (`0` NA; range `0–35`, median `0`)
  - `histgrad` — labelled, *Histologic Grade* (`287` NA [23.8%]; `1`: `79`, `2`: `514`, `3`: `327`; label `4=Unknown` unused)
  - `er` — labelled, *Estrogen Receptor Status* (`338` NA [28.0%]; `0=Neg`: `338`, `1=Pos`: `531`; label `2=Unknown` unused)
  - `pr` — labelled, *Progesterone Receptor Status* (`356` NA [29.5%]; `0=Neg`: `389`, `1=Pos`: `462`; label `2=Unknown` unused)
  - `status` — labelled, *Status* (`0` NA; `0=Censored`: `1,135`, `1=Died`: `72`)
  - `pathscat` — labelled, *Pathological Tumor Size (Categories)* (`86` NA [7.1%]; `1=<=2 cm`: `826`, `2=2–5 cm`: `283`, `3=>5 cm`: `12`; label `0=0 cm` has `0` rows)
  - `ln_yesno` — labelled, *Lymph Nodes?* (`0` NA; `0=No`: `929`, `1=Yes`: `278`)
  - `time` — numeric, *Time (months)* (`0` NA; range `2.633–133.800`, median `42.967`)
- **Environment:** `R 4.6.1`; strictly using already-installed packages (`haven`, `tidyverse`, `janitor`, `gtsummary`, `gt`, `survival`, `broom`, `broom.helpers`, `cardx`, `patchwork`, `gridExtra`, `scales`, `splines`, `MASS`, `ragg`, `knitr`, `markdown`, `litedown`, `rmarkdown`, `xml2`). **No new packages will be installed.**
- **Pandoc status:** Not currently detected (`pandoc_available() == FALSE`), so HTML report rendering uses `knitr` + `markdown`/`litedown`, and Word `.docx` tables are assembled from `gt::as_word()` OOXML via built-in .NET zip (with companion `.csv`/`.rtf` files).

---

## Step 0 — Project Setup (Reproducibility)
1. Create project subdirectories: `data/`, `R/`, `reports/`, `outputs/figures/`, `outputs/tables/`.
2. Copy the uploaded `.sav` file into `data/Breast_cancer_survival_AAA.sav` without modifying it.
3. Verify file integrity (byte size & row/column count on import).

---

## Stage 1 — **R**eason
- **Primary research question:** Which clinicopathologic factors (`age`, tumor size, axillary lymph node involvement, histologic grade, estrogen receptor status, progesterone receptor status) are associated with overall survival time in this breast cancer cohort?
- **Outcome definition:** Right-censored time-to-event endpoint `Surv(time, status == 1)`, where `time` is months of follow-up and `status == 1` indicates death (`0` = censored).
- **Predictor scope:** `age`, `pathsize`/`pathscat`, `lnpos`/`ln_yesno`, `histgrad`, `er`, `pr`. Exclude `id` from all modeling.
- **Clinical nuance noted up front:** Only `72` death events (`6.0%`) occur across `1,207` patients, so overall median survival will likely not be reached (`NR`), and multivariable Cox modeling must guard against overfitting (EPV constraint) and sparse cells (`pathscat == "> 5 cm"` has `n = 12`).

---

## Stage 2 — **R**ead
1. Import `data/Breast_cancer_survival_AAA.sav` via `haven::read_sav()`.
2. Standardize column names using `janitor::clean_names()` and map explicit human-readable variable labels (used automatically by `gtsummary`).
3. Convert `haven_labelled` variables carefully:
   - First inspect raw numeric codes vs value labels and confirm no hidden sentinel values (`9`, `99`, `-1`, `4`, `2`, etc.) remain.
   - Convert to clean ordered/unordered factors with clear labels:
     - `status`: keep numeric `event = as.integer(status)` (`0`/`1`) **plus** labelled factor `status_f` (`Censored`, `Died`) for tables/plots.
     - `histgrad`: `Grade 1`, `Grade 2`, `Grade 3` (reference: `Grade 1`).
     - `er`: `Negative`, `Positive` (reference: `Negative`).
     - `pr`: `Negative`, `Positive` (reference: `Negative`).
     - `pathscat`: `<= 2 cm`, `2–5 cm`, `> 5 cm` (reference: `<= 2 cm`; drop unused `0 cm` level after logging).
     - `ln_yesno`: `No`, `Yes` (reference: `No`).
   - Create derived sensitivity copies (`histgrad_unk`, `er_unk`, `pr_unk`) where `NA` is recoded to an explicit `"Unknown"` level (for missing-data sensitivity models only).
   - Create clinically interpretable categorized versions for KM stratification only (`age_grp`: e.g., `< 50`, `50–64`, `>= 65` years; `lnpos_grp`: `0`, `1–3`, `>= 4` positive nodes).
4. Audit dataset structure (`glimpse()`, row/col counts, duplicate `id` check, missing `id` gap summary `1–1266` vs `1,207` rows).

---

## Stage 3 — **E**xplore (`tidyverse` + `gtsummary`)
1. **Data quality & consistency checks:**
   - Verify `time > 0`, plausible `age`, `pathsize`, `lnpos` ranges, and no exact duplicate rows or duplicate `id`s.
   - Cross-check paired variables for entry errors:
     - Does `ln_yesno == "Yes"` match `lnpos > 0` for 100% of rows?
     - Does `pathscat` match exact numeric cut-offs of `pathsize` (`<= 2`, `(2, 5]`, `> 5` cm)? Flag any boundary mismatches (`pathsize == 2.0`, `5.0`, or discrepancies).
2. **Numerical summaries & outlier detection:**
   - Mean, SD, median, IQR, min, max, skewness, and Tukey IQR fences (`Q1 - 1.5×IQR`, `Q3 + 1.5×IQR`) for `age`, `pathsize`, `lnpos`, `time`.
   - Count and inspect flagged extreme values (e.g., high `lnpos` up to `35`, extreme `age`, very short/long `time`) to distinguish plausible clinical extremes from data-entry errors.
3. **Categorical summaries:**
   - Frequencies, valid percentages, and missing counts for `status_f`, `histgrad`, `er`, `pr`, `pathscat`, `ln_yesno`.
4. **Missing data audit:**
   - Table of missing `n` (%) per variable, co-missingness pattern combinations (`dplyr::count()` across NA indicators), and complete-case sample size & event count for each candidate covariate set.
   - Compare event rate (`status`) and follow-up (`time`) between complete vs missing cases (`gtsummary::tbl_summary()`) to assess whether missingness appears systematic (MAR/MNAR signal).
5. **Descriptive baseline table (`gtsummary`):**
   - `tbl_summary()` overall and stratified by `status_f` (`Censored` vs `Died`), reporting median (IQR) for skewed continuous variables, mean (SD) if approximately normal, `n (%)` for categorical variables, and missing row counts.
6. **Exploratory plots (exported at 300 DPI PNG):**
   - `fig01_numeric_histograms.png` — Faceted histograms with density/median overlay for `age`, `pathsize`, `lnpos`, `time`.
   - `fig02_numeric_boxplots.png` — Boxplots (overall and stratified by `status_f`) highlighting outliers.
   - `fig03_categorical_bars.png` — Bar charts (counts + % labels, including `NA` bar) for `status_f`, `histgrad`, `er`, `pr`, `pathscat`, `ln_yesno`.
   - `fig04_missingness_summary.png` — Missingness % bar chart + top co-missingness pattern chart (built with `ggplot2` + `patchwork`, no `naniar` needed).

---

## Stage 4 — **A**ssume
Evaluate and document the five core survival analysis assumptions:
1. **Non-informative censoring:**
   - Compare baseline characteristics of censored vs died patients.
   - Inspect censoring distribution over time (histogram/rug of censored vs event times, reverse-KM follow-up curves across key strata).
   - Discuss clinical plausibility and note that unmeasured loss-to-follow-up reasons cannot be ruled out from the file alone.
2. **Independence of observations:**
   - Verify `1,207` unique `id` values and no duplicated patient records. Note absence of site/hospital clustering variable.
3. **Comparability across recruitment periods (no secular trend):**
   - **Flag explicitly as unverifiable:** the dataset contains no recruitment/diagnosis calendar date or period variable. Recommend verifying enrollment window against source registry metadata.
4. **Clearly defined starting point (time zero):**
   - Confirm `time > 0` for all observations (`2.633–133.800` months, zero negative/zero times). Note exact definition of time zero (diagnosis vs surgery) is not encoded in the `.sav` metadata and must be confirmed in the study protocol.
5. **Accurate event recording:**
   - Confirm `status` is strictly binary (`0`/`1`, `0` NA), no impossible follow-up durations. Note cause-specific vs all-cause mortality distinction is not specified in the file (treated as overall survival).

---

## Stage 5 — **A**nalyse (Kaplan–Meier & Log-Rank)
Using `survival::survfit()`, `survival::survdiff()`, and `broom::tidy()` / `broom::glance()`:
1. **Overall survival & follow-up:**
   - Overall KM curve with 95% pointwise CI (log–log transform, `conf.type = "log-log"`) and aligned number-at-risk table.
   - **Reverse Kaplan–Meier** median follow-up time (95% CI) (`Surv(time, status == 0)`).
2. **Stratified Kaplan–Meier estimates:**
   - Fit KM curves by each categorical/categorized predictor:
     - `histgrad`, `er`, `pr`, `pathscat`, `ln_yesno`
     - `age_grp` and `lnpos_grp` (for visualization alongside continuous modeling)
3. **Survival summaries table (`tbl_km_summary`):**
   - Number of patients (`n`), events (`d`), **median survival (95% CI)** (`NR` where not reached), **1-year (12 mo), 3-year (36 mo), and 5-year (60 mo) survival probabilities (95% CI)**, **RMST at `tau = 60` months (95% CI / SE)** computed from `survival::survfit()` via `summary(..., rmean = 60)`, and **log-rank test** (`chi-square`, `df`, `p-value`).
   - Also run exact log-rank check / note caution where expected event counts are very small (e.g., `pathscat == "> 5 cm"`, `n = 12`).
4. **KM figures with aligned number-at-risk tables (built strictly with `ggplot2` + `patchwork`):**
   - `fig05_km_overall.png` — Overall KM survival curve + 95% CI + censoring ticks + risk table.
   - `fig06_km_tumor_nodal.png` — Stratified KM + risk tables for `pathscat`, `ln_yesno`, and `lnpos_grp`.
   - `fig07_km_grade_receptors.png` — Stratified KM + risk tables for `histgrad`, `er`, and `pr`.
   - `fig08_km_age_groups.png` — Stratified KM + risk table for `age_grp`.

---

## Stage 6 — **A**ssess (Cox PH Modeling, Diagnostics & `broom`)
1. **Univariable Cox PH regression (all candidate predictors, including both paired forms):**
   - Fit `coxph(Surv(time, event) ~ x)` individually for: `age`, `pathsize`, `pathscat`, `lnpos`, `ln_yesno`, `histgrad`, `er`, `pr`.
   - Also inspect `log1p(lnpos)` to check skewness handling of axillary node count.
   - Extract unadjusted HR, 95% CI, Wald z, p-value, `n`, `events`, and C-index via `broom::tidy(..., exponentiate = TRUE, conf.int = TRUE)` and `broom::glance()`.
2. **Primary multivariable Cox PH model (*a priori* clinical variables, complete-case):**
   - Pre-specified clinical predictors avoiding collinearity:
     - **Primary specification (`Model A`):** `age + pathsize + lnpos + histgrad + er + pr` (continuous tumor size & positive nodes to maximize power and avoid small-cell instability in `pathscat == "> 5 cm"` — *final continuous functional form refined after Step 3 below*).
     - **Paired specification (`Model B` — sensitivity):** `age + pathscat + ln_yesno + histgrad + er + pr`.
   - **EPV & parsimony audit:** Compute exact complete-case `n`, `events`, model `df`, and `EPV = events / df`. If `EPV < 10`, flag clearly and evaluate a parsimonious clinical sensitivity model (e.g., Firth/penalized note or reduced `df` by combining `er`/`pr` or keeping binary `ln_yesno`), documenting why.
3. **Functional form checks for continuous predictors (`age`, `pathsize`, `lnpos`):**
   - Plot **Martingale residuals** from null/adjusted models against each continuous predictor with a loess smooth curve (`fig09_martingale_functional_form.png`).
   - Test nonlinearity using `splines::ns(x, df = 3)` compared to linear term via likelihood ratio test (`anova(..., test = "LRT")`); compare `lnpos` vs `log1p(lnpos)` by AIC and Martingale residual pattern.
4. **Interaction checks (clinically plausible, EPV-permitting):**
   - Pre-specified candidates only: `er:pr` (hormone receptor synergy) and `age:ln_yesno` (or `pathsize:ln_yesno` if events allow).
   - Retain an interaction **only** if LRT `p < 0.05` **and** cell event counts support stable estimation; otherwise report LRT result and keep main-effects model.
5. **Proportional Hazards (PH) assumption checks:**
   - **Statistical tests:** `survival::cox.zph()` (global and per-term scaled Schoenfeld residuals), checking default `transform = "km"` and verifying stability with `"log"` and `"rank"`.
   - **Visual checks:**
     - `fig10_schoenfeld_residuals.png` — Scaled Schoenfeld residual plots with smooth line + 95% CI vs transformed time for each predictor.
     - `fig11_log_minus_log.png` — Log–minus–log survival plots (`log(-log(S(t)))` vs `log(t)`) for categorical predictors.
   - **Contingency / remediation plan if PH is violated (`p < 0.05` or clear visual non-parallelism):**
     1. *For categorical nuisance/confounder:* Fit stratified Cox model (`strata(var)`) and re-check `cox.zph()`.
     2. *For key predictor of interest:* Split follow-up time using `survival::survSplit()` into clinically meaningful intervals (e.g., `0–36` mo vs `> 36` mo) and fit time-varying coefficient interaction (`var:tgroup`) — or use `tt()` time-transform — and compare AIC/PH fit.
     3. *Companion effect summary:* Report RMST difference (at `tau = 60` mo) as a PH-free effect measure.
     4. Always present **both** the unadjusted-PH diagnostic result and the post-remediation model transparently.
6. **Other model diagnostics (no `car` needed):**
   - **Influential observations:** `residuals(fit, type = "dfbeta")` / `"dfbetas"` plotted by observation index (`fig12_influence_deviance.png`), inspecting any extreme `id` values.
   - **Overall outliers:** Deviance residuals vs linear predictor.
   - **Multicollinearity:** Generalized correlation / VIF computed manually via auxiliary regressions or `cov2cor(vcov(fit))` matrix (flagging `|r| > 0.7` or `VIF > 5`).
   - **Model performance & fit:** Harrell's concordance index (`survival::concordance()` / `broom::glance()`), Likelihood Ratio test, Wald test, and Score (log-rank) test.
7. **Missing data & specification sensitivity analyses:**
   - `Model A` — Complete-case, continuous (`pathsize`, `lnpos`).
   - `Model B` — Complete-case, categorical (`pathscat`, `ln_yesno`).
   - `Model C` — Explicit `"Unknown"` category for `histgrad_unk`, `er_unk`, `pr_unk` (with `pathsize`, `lnpos`, noting `86` missing `pathsize` rows).
   - `Model D` — Explicit `"Unknown"` category for `histgrad_unk`, `er_unk`, `pr_unk` (with `pathscat`, `ln_yesno`).
   - Summarize side-by-side HR (95% CI), `n`, `events`, and C-index to verify robustness of clinical conclusions.
   - Generate a clean adjusted hazard ratio forest plot (`fig13_cox_forest_plot.png`) from `broom::tidy()`.

---

## Stage 7 — **P**resent
Compile all required tables, plots, and clear academic interpretations:
1. **Table 1:** Baseline characteristics overall and stratified by `status_f` (`gtsummary::tbl_summary()`).
2. **Table 2:** Missing data audit & complete-vs-missing comparison.
3. **Table 3:** Kaplan–Meier summary — `n`, events, median survival (95% CI / `NR`), 1-, 3-, and 5-year survival probabilities (95% CI), RMST (`tau = 60` mo), and log-rank test (`chi-sq`, `df`, `p`).
4. **Table 4:** Univariable Cox PH regression (all predictors, including both `pathsize`/`pathscat` and `lnpos`/`ln_yesno`).
5. **Table 5:** Final multivariable Cox PH model — adjusted HR (95% CI), p-values, `n`, events, EPV, C-index, global LRT/Wald/Score tests (`gtsummary::tbl_regression()` + `broom`).
6. **Table 6:** PH assumption test results (`cox.zph()` global + per-covariate `chi-sq`, `df`, `p`, plus remediation summary if triggered).
7. **Table 7:** Sensitivity analysis comparison (`Model A` vs `B` vs `C` vs `D`, plus functional-form/interaction tests).
8. **Figures:** All 13 publication-quality 300 DPI PNG figures (`fig01`–`fig13`) with clear titles, subtitles (`n`, events, tests), axis units, legends, and aligned risk tables.

---

## Stage 8 — **P**ublish
Deliver the complete, reproducible project bundle inside `c:\Users\Acer\OneDrive\Desktop\SURVIVAL PRACTISE`:
1. `AGENT.md` — Project rules and `RREAAAPP` workflow guardrails (created).
2. `implementation.md` — This approved implementation plan (created).
3. `data/Breast_cancer_survival_AAA.sav` — Unmodified copy of the raw dataset.
4. `R/breast_cancer_survival_RREAAAPP.R` — Self-contained, well-commented, end-to-end reproducible R script executing Stages 1–8.
5. `reports/breast_cancer_survival_report.Rmd` → `reports/breast_cancer_survival_report.html` — Self-contained HTML report rendered via installed `knitr` + `markdown`/`litedown` (no Pandoc required; embeds figures cleanly, readable in any browser).
6. `outputs/figures/*.png` — All exported 300 DPI PNG figures.
7. `outputs/tables/*.docx` — Editable Word tables (`Table1_Descriptive.docx` through `Table7_Sensitivity.docx`, plus a combined `All_Tables_Summary.docx`) generated directly via `gt::as_word()` OOXML + built-in .NET zip (no uninstalled packages required), alongside companion `.csv` / `.rtf` backups.
8. `outputs/session_info.txt` — Captured R version and attached package versions.

---

## Verification Checklist (Upon Execution)
- [ ] All scripts run cleanly from scratch via `Rscript.exe` with exit code `0` and zero missing-package errors.
- [ ] Exact row count (`1,207`) and event count (`72`) match the raw `.sav` file.
- [ ] Every table in `.docx` opens cleanly as valid OOXML with accurate numbers matching the HTML report and `.csv` exports.
- [ ] Every `.png` figure exists, is non-empty, and is visually checked (no overlapping labels, clipped risk tables, or unreadable text).
- [ ] `AGENT.md` and `implementation.md` match the final executed pipeline; any deviations (e.g., PH violation remediation, nonlinearity adjustment, EPV adjustment) are documented clearly.
