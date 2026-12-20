# Analytic Report: Breast Cancer Survival Analysis

## 1. Objectives

Breast cancer is a leading cause of premature mortality; identifying routinely measured prognostic factors supports risk stratification, surveillance, and resource allocation. The public health question is: which demographic and tumor characteristics independently predict overall survival after breast cancer diagnosis?

The general objective was to characterize survival patterns and quantify clinicopathologic predictors of mortality using survival analysis. Specific objectives were to: (1) assess data quality, outliers, and missingness; (2) estimate overall and subgroup survival probabilities, including median survival and 1-, 3-, and 5-year landmarks, and compare curves across groups; (3) identify independent mortality predictors using multivariable Cox proportional hazards (PH) regression across continuous and categorical specifications; and (4) verify PH assumptions and model diagnostics.

The outcome event was death from any cause (`status = 1`, `Died`), analyzed over follow-up in months (`time`). Surviving patients (`status = 0`, `Censored`) were right-censored at last contact. Time zero was entry into follow-up (`time = 0` months; exact anchor—diagnosis versus surgery—was absent from metadata).

## 2. Analysis

The cohort (`Breast_cancer_survival_AAA.sav`; 1,207 patients, 11 variables) was imported into R 4.6.1 via `haven`. Names were standardized using `janitor`, and SPSS labels were checked before factor conversion; coded `Unknown` values were stored as `NA`, and the empty `0 cm` tumor-size category was dropped. Quality checks screened duplicates, skipped IDs (`id` excluded), impossible ranges, and consistency between paired fields (`pathsize`/`pathscat`; `lnpos`/`ln_yesno`). Distributions and outliers were inspected using histograms, boxplots, skewness, and Tukey fences; missingness was compared between complete and incomplete records.

Survival was estimated via Kaplan–Meier curves with log–log 95% confidence intervals (CIs). Given low mortality, 1-, 3-, and 5-year survival, 60-month restricted mean survival time (RMST), and reverse-Kaplan–Meier median follow-up accompanied median survival. Group differences used two-sided log-rank tests (`alpha = 0.05`).

Cox PH modeling began with univariable regressions testing continuous and categorical size and nodal variables, followed by *a priori* multivariable models avoiding collinear pairs. Primary complete-case regression (`Model A`) included age, `pathsize`, `lnpos`, `histgrad`, `er`, and `pr`. Sensitivity models tested categorical predictors (`Model B`), an `"Unknown"` level for missing grade, ER, and PR (`Models C–D`), and a parsimonious model addressing low events per variable (EPV). Functional forms used martingale residuals, natural splines, and likelihood ratio tests (LRTs), including `log(1 + lnpos)`. Pre-specified interactions (`er × pr`, `age × ln_yesno`, `pathsize × ln_yesno`) were tested by LRT. PH assumptions used scaled Schoenfeld residuals (`cox.zph`: KM, log, and rank transforms) and log–minus–log plots, reserving stratification or time-splitting for violations (`p < 0.05`). Other diagnostics checked DFBETA influence, deviance residuals, variance inflation factors (VIFs), C-index, and global LRT, Wald, and Score tests.

## 3. Results

All 1,207 records had unique IDs (59 skipped across 1–1,266), positive follow-up (2.6–133.8 months), zero duplicates, and full consistency between paired variables. Seventy-two patients died (6.0%) and 1,135 (94.0%) were censored; reverse-KM median follow-up was 45.9 months (95% CI: 42.9–47.9). Missingness affected PR (29.5%), ER (28.0%), grade (23.8%), and tumor size (7.1%), leaving 660 complete cases (54.7%; 40 deaths, 6.1%) versus 547 incomplete cases (45.3%; 32 deaths, 5.9%). Patients who died were younger, had larger tumors, more positive nodes, and more ER- or PR-negative disease (Table 1).

| Characteristic | Overall (n = 1,207) | Censored (n = 1,135) | Died (n = 72) | p-value |
|---|---:|---:|---:|---:|
| Age (years), median (IQR) | 56.0 (46.0, 67.0) | 57.0 (46.0, 67.0) | 48.5 (41.0, 64.5) | 0.003 |
| Pathologic tumor size (cm), median (IQR); missing | 1.5 (1.0, 2.2); 86 | 1.5 (1.0, 2.0); 80 | 2.3 (1.7, 3.2); 6 | <0.001 |
| Tumor size category: <=2 / 2–5 / >5 cm (%) | 826 (74%) / 283 (25%) / 12 (1.1%) | 795 (75%) / 250 (24%) / 10 (0.9%) | 31 (47%) / 33 (50%) / 2 (3.0%) | <0.001 |
| Positive lymph nodes (n), median (IQR) | 0 (0, 0) | 0 (0, 0) | 0 (0, 4) | <0.001 |
| Lymph node involvement (Yes), n (%) | 278 (23%) | 248 (22%) | 30 (42%) | <0.001 |
| Histologic grade: 1 / 2 / 3 (%); missing | 79 (8.6%) / 514 (56%) / 327 (36%); 287 | 77 (8.9%) / 487 (56%) / 300 (35%); 271 | 2 (3.6%) / 27 (48%) / 27 (48%); 16 | 0.075 |
| ER positive, n (%); missing | 531 (61%); 338 | 508 (62%); 317 | 23 (45%); 21 | 0.018 |
| PR positive, n (%); missing | 462 (54%); 356 | 442 (55%); 335 | 20 (39%); 21 | 0.030 |
| Follow-up time (months), median (IQR) | 43.0 (22.5, 65.7) | 43.6 (22.5, 66.7) | 40.1 (24.5, 54.1) | 0.161 |

*Table 1. Baseline clinicopathologic characteristics overall and stratified by vital status.*

Median survival was not reached (NR) overall or in any subgroup. Overall survival was 99.7% (95% CI: 99.2–99.9%) at 1 year, 96.6% (95.3–97.6%) at 3 years, and 91.8% (89.5–93.7%) at 5 years; 60-month RMST was 58.1 months (Table 2; Figures 1–2). Log-rank tests were significant for tumor size, nodal involvement, nodal count, grade, ER, PR, and age group (all `p <= 0.041`).

| Group | n | Events | Median (95% CI) | 5-yr survival (95% CI) | RMST 60m (95% CI) | Log-rank chi2 (df), p |
|---|---:|---:|---:|---:|---:|---:|
| Overall cohort | 1,207 | 72 | NR | 91.8% (89.5–93.7%) | 58.1 (57.6–58.6) | — |
| Tumor size: <=2 / 2–5 / >5 cm | 826 / 283 / 12 | 31 / 33 / 2 | NR / NR / NR | 95.5% / 81.3% / 59.3% | 58.9 / 55.7 / 51.3 | 33.00 (2), <0.001 |
| Lymph nodes: No / Yes | 929 / 278 | 42 / 30 | NR / NR | 94.2% / 84.0% | 58.7 / 56.1 | 15.99 (1), <0.001 |
| Node count: 0 / 1–3 / >=4 | 929 / 175 / 103 | 42 / 11 / 19 | NR / NR / NR | 94.2% / 89.8% / 74.3% | 58.7 / 57.3 / 54.1 | 34.60 (2), <0.001 |
| Grade: 1 / 2 / 3 | 79 / 514 / 327 | 2 / 27 / 27 | NR / NR / NR | 97.8% / 93.4% / 88.2% | 59.6 / 58.3 / 57.0 | 8.09 (2), 0.018 |
| ER: Negative / Positive | 338 / 531 | 28 / 23 | NR / NR | 88.5% / 92.9% | 57.0 / 58.7 | 5.54 (1), 0.019 |
| PR: Negative / Positive | 389 / 462 | 31 / 20 | NR / NR | 87.3% / 94.2% | 57.1 / 58.7 | 5.14 (1), 0.023 |
| Age: <50 / 50–64 / >=65 yrs | 416 / 423 / 368 | 37 / 17 / 18 | NR / NR / NR | 88.4% / 95.1% / 92.6% | 57.2 / 59.1 / 58.2 | 6.40 (2), 0.041 |

*Table 2. Kaplan–Meier survival estimates, 60-month RMST, and log-rank tests. NR = not reached.*

![Figure 1. Overall Kaplan–Meier survival curve with number-at-risk table.](../outputs/figures/fig05_km_overall.png)

*Figure 1. Overall Kaplan–Meier survival curve with 95% log–log CI and aligned number-at-risk table.*

![Figure 2. Kaplan–Meier curves by tumor size and lymph node involvement.](../outputs/figures/fig06_km_tumor_nodal.png)

*Figure 2. Stratified Kaplan–Meier curves and risk tables by tumor size, nodal involvement, and nodal count.*

Linear continuous terms fit adequately (spline LRT `p >= 0.320`; `log(1 + lnpos)` `ΔAIC = +0.62`), with no significant interactions (`p >= 0.414`). In `Model A` (`n = 660`, 40 deaths, C-index 0.733, LRT `p < 0.001`), tumor size (`aHR 1.48`, `p = 0.005`) and positive nodes (`aHR 1.14`, `p = 0.007`) independently predicted mortality (Table 3). Results held in sensitivity `Model C` (`n = 1,121`, 66 deaths, C-index 0.761; `pathsize` `aHR 1.64`, `p < 0.001`; `lnpos` `aHR 1.09`, `p = 0.002`). PH tests showed no violations (global `p = 0.782`, `0.628`, `0.749`; Table 4; Figure 3); no remediation was needed. VIFs were below 3.8, without distorting leverage.

| Predictor | Adjusted HR (95% CI) | p-value |
|---|---:|---:|
| Age (per year) | 0.98 (0.95–1.01) | 0.157 |
| Pathologic tumor size (per cm) | 1.48 (1.13–1.95) | 0.005 |
| Positive lymph nodes (per node) | 1.14 (1.04–1.26) | 0.007 |
| Histologic grade: 2 vs. 1 | 1.96 (0.26–14.89) | 0.513 |
| Histologic grade: 3 vs. 1 | 2.38 (0.30–18.60) | 0.409 |
| ER status: Positive vs. Negative | 1.08 (0.46–2.52) | 0.857 |
| PR status: Positive vs. Negative | 0.58 (0.25–1.34) | 0.202 |

*Table 3. Final multivariable Cox PH model (`Model A`: n = 660, 40 deaths, df = 7, EPV = 5.71, C-index = 0.733).*

| Term | Chi-square | df | p (KM) | p (log) | p (rank) |
|---|---:|---:|---:|---:|---:|
| age | 0.170 | 1 | 0.680 | 0.433 | 0.599 |
| pathsize | 0.003 | 1 | 0.959 | 0.778 | 0.983 |
| lnpos | 0.000 | 1 | 0.998 | 0.655 | 0.879 |
| histgrad | 0.033 | 2 | 0.983 | 0.724 | 0.948 |
| er | 2.154 | 1 | 0.142 | 0.098 | 0.110 |
| pr | 2.018 | 1 | 0.155 | 0.199 | 0.171 |
| GLOBAL | 3.977 | 7 | 0.782 | 0.628 | 0.749 |

*Table 4. Proportional hazards assumption tests using scaled Schoenfeld residuals (`cox.zph`).*

![Figure 3. Scaled Schoenfeld residuals for proportional hazards assessment.](../outputs/figures/fig10_schoenfeld_residuals.png)

*Figure 3. Scaled Schoenfeld residuals across transformed follow-up time (1 - S(t), KM scale).*

## 4. Interpretation

An unreached median survival simply indicates that more than half the cohort remained alive throughout follow-up, not that death cannot occur later. Over 91% survived five years, demonstrating favorable medium-term outcomes. Kaplan–Meier curves separated sharpest by anatomical burden: patients with tumors <=2 cm or node-negative disease had 94–96% 5-year survival, compared with 74% among patients with four or more positive nodes.

Adjusted hazard ratios measure relative instantaneous mortality rates rather than survival time changes. Holding other covariates constant, each additional centimeter of tumor size corresponded to a 48% higher mortality rate (aHR 1.48), and each extra positive lymph node to a 14% higher rate (aHR 1.14). Age, ER, and PR appeared protective univariably, but their adjusted CIs crossed 1.0, reflecting overlap with tumor size and nodal stage. From a public health viewpoint, these results underscore the value of screening and timely diagnosis before tumors enlarge or metastasize to regional nodes.

Important limitations apply. Heavy censoring (94%) yielded just 72 deaths overall (40 complete-case; EPV 5.71), reducing statistical power, widening intervals for sparse subgroups (two deaths in Grade 1; 12 patients with tumors >5 cm), and leaving informative censoring unverifiable without loss-to-follow-up reasons. Unmeasured confounders—including chemotherapy, endocrine therapy, radiotherapy, surgery, HER2 status, and comorbidities—were unavailable. High missingness in grade, ER, and PR (23.8–29.5%), missing recruitment dates, an ambiguous time-zero definition, and undifferentiated all-cause mortality further restrict causal and prognostic precision.

## 5. Summary

Among 1,207 breast cancer patients followed for a median of 45.9 months (72 deaths), 5-year overall survival was 91.8% and median survival was not reached. Pathologic tumor size (aHR 1.48 per cm) and positive axillary lymph nodes (aHR 1.14 per node) independently predicted mortality, with proportional hazards satisfied globally (`p = 0.782`) and consistent sensitivity-model estimates (`n = 1,121`, C-index 0.761). Prioritizing earlier detection before nodal involvement remains essential, alongside future datasets capturing complete biomarker, treatment, and cause-specific mortality records.
