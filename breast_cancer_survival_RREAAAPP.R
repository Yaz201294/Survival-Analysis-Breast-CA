# ==============================================================================
# Breast Cancer Survival Analysis — RREAAAPP Framework
# File:    R/breast_cancer_survival_RREAAAPP.R
# Dataset: data/Breast_cancer_survival_AAA.sav
# Stages:  Reason | Read | Explore | Assume | Analyse | Assess | Present | Publish
# Note:    Uses ONLY already-installed R packages (no install.packages calls).
# ==============================================================================

set.seed(20261219)
options(
  scipen = 999,
  digits = 4,
  warn = 1
)

# --- Strict Package Loading (no installations) --------------------------------
required_pkgs <- c(
  "haven", "tidyverse", "janitor", "gtsummary", "gt",
  "survival", "broom", "patchwork", "gridExtra", "scales",
  "splines", "MASS", "ragg", "knitr", "xml2"
)
missing_pkgs <- setdiff(required_pkgs, rownames(installed.packages()))
if (length(missing_pkgs) > 0) {
  stop("Missing required pre-installed package(s): ", paste(missing_pkgs, collapse = ", "))
}
suppressPackageStartupMessages({
  library(haven)
  library(tidyverse)
  library(janitor)
  library(gtsummary)
  library(gt)
  library(survival)
  library(broom)
  library(patchwork)
  library(scales)
  library(splines)
  library(ragg)
})

# --- Paths --------------------------------------------------------------------
proj_root <- getwd()
data_path <- file.path(proj_root, "data", "Breast_cancer_survival_AAA.sav")
fig_dir   <- file.path(proj_root, "outputs", "figures")
tbl_dir   <- file.path(proj_root, "outputs", "tables")
obj_dir   <- file.path(proj_root, "outputs", "objects")
for (d in c(fig_dir, tbl_dir, obj_dir)) dir.create(d, recursive = TRUE, showWarnings = FALSE)
stopifnot(file.exists(data_path))

# --- Global Styling (colorblind-safe Okabe-Ito palette) -----------------------
oi_cols <- c(
  "#0072B2", "#D55E00", "#009E73", "#CC79A7",
  "#E69F00", "#56B4E9", "#000000", "#7F7F7F"
)

theme_pub <- function(base_size = 11) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.title       = element_text(face = "bold", size = base_size + 1.5, margin = margin(b = 3)),
      plot.subtitle    = element_text(color = "grey30", size = base_size - 0.5, margin = margin(b = 8)),
      plot.caption     = element_text(color = "grey40", size = base_size - 2.5, hjust = 0),
      panel.grid.minor = element_blank(),
      strip.text       = element_text(face = "bold", size = base_size - 0.5),
      legend.position  = "bottom",
      legend.title     = element_text(face = "bold", size = base_size - 1),
      axis.title       = element_text(face = "bold", size = base_size - 0.5)
    )
}

save_png <- function(plot_obj, filename, width = 9, height = 6, dpi = 300) {
  out <- file.path(fig_dir, filename)
  ggsave(
    filename = out,
    plot = plot_obj,
    device = ragg::agg_png,
    width = width,
    height = height,
    dpi = dpi,
    bg = "white"
  )
  invisible(out)
}

# --- Helper: Pure-OOXML Word (.docx) Writer from gt::as_word() ----------------
# Avoids pandoc / officer / flextable entirely (uses built-in .NET ZipFile via PowerShell).
write_gt_docx <- function(gt_list, titles, out_docx, landscape = FALSE, notes = NULL) {
  if (!is.list(gt_list) || inherits(gt_list, "gt_tbl")) {
    gt_list <- list(gt_list)
  }
  if (length(titles) != length(gt_list)) {
    stop("titles and gt_list must have equal length.")
  }

  xml_esc <- function(x) {
    x <- enc2utf8(as.character(x))
    x <- gsub("&", "&amp;", x, fixed = TRUE)
    x <- gsub("<", "&lt;", x, fixed = TRUE)
    x <- gsub(">", "&gt;", x, fixed = TRUE)
    x <- gsub('"', "&quot;", x, fixed = TRUE)
    x
  }

  body_parts <- character(0)
  for (i in seq_along(gt_list)) {
    title_xml <- paste0(
      '<w:p><w:pPr><w:spacing w:before="120" w:after="100"/><w:keepNext/></w:pPr>',
      '<w:r><w:rPr><w:b/><w:sz w:val="24"/><w:szCs w:val="24"/>',
      '<w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/></w:rPr>',
      '<w:t xml:space="preserve">', xml_esc(titles[[i]]), '</w:t></w:r></w:p>'
    )
    tbl_xml <- enc2utf8(as.character(gt::as_word(gt_list[[i]])))
    # Keep only the XML elements (gt::as_word returns <w:tbl>...</w:tbl> possibly with <w:p> caption/footnotes)
    note_xml <- ""
    if (!is.null(notes) && length(notes) >= i && !is.na(notes[[i]]) && nzchar(notes[[i]])) {
      note_xml <- paste0(
        '<w:p><w:pPr><w:spacing w:before="60" w:after="140"/></w:pPr>',
        '<w:r><w:rPr><w:i/><w:sz w:val="18"/><w:szCs w:val="18"/><w:color w:val="555555"/>',
        '<w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/></w:rPr>',
        '<w:t xml:space="preserve">', xml_esc(notes[[i]]), '</w:t></w:r></w:p>'
      )
    }
    body_parts <- c(body_parts, title_xml, tbl_xml, note_xml)
    if (i < length(gt_list)) {
      body_parts <- c(body_parts, '<w:p><w:r><w:br w:type="page"/></w:r></w:p>')
    }
  }

  pg_sz <- if (isTRUE(landscape)) {
    '<w:pgSz w:w="15840" w:h="12240" w:orient="landscape"/>'
  } else {
    '<w:pgSz w:w="12240" w:h="15840"/>'
  }

  document_xml <- paste0(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
    '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" ',
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">',
    '<w:body>',
    paste(body_parts, collapse = "\n"),
    '<w:sectPr>', pg_sz,
    '<w:pgMar w:top="720" w:right="720" w:bottom="720" w:left="720" w:header="360" w:footer="360" w:gutter="0"/>',
    '</w:sectPr></w:body></w:document>'
  )

  content_types_xml <- paste0(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">',
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>',
    '<Default Extension="xml" ContentType="application/xml"/>',
    '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>',
    '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>',
    '</Types>'
  )

  rels_xml <- paste0(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>',
    '</Relationships>'
  )

  doc_rels_xml <- paste0(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>',
    '</Relationships>'
  )

  styles_xml <- paste0(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
    '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">',
    '<w:docDefaults><w:rPrDefault><w:rPr>',
    '<w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:cs="Calibri"/>',
    '<w:sz w:val="20"/><w:szCs w:val="20"/>',
    '</w:rPr></w:rPrDefault></w:docDefaults>',
    '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>',
    '<w:style w:type="table" w:default="1" w:styleId="TableNormal"><w:name w:val="Normal Table"/></w:style>',
    '</w:styles>'
  )

  tmp_dir <- tempfile("docx_build_")
  dir.create(file.path(tmp_dir, "_rels"), recursive = TRUE)
  dir.create(file.path(tmp_dir, "word", "_rels"), recursive = TRUE)

  writeLines(content_types_xml, file.path(tmp_dir, "[Content_Types].xml"), useBytes = TRUE)
  writeLines(rels_xml, file.path(tmp_dir, "_rels", ".rels"), useBytes = TRUE)
  writeLines(doc_rels_xml, file.path(tmp_dir, "word", "_rels", "document.xml.rels"), useBytes = TRUE)
  writeLines(styles_xml, file.path(tmp_dir, "word", "styles.xml"), useBytes = TRUE)
  writeLines(document_xml, file.path(tmp_dir, "word", "document.xml"), useBytes = TRUE)

  if (file.exists(out_docx)) unlink(out_docx)
  # Use ZipArchive with explicit OPC forward-slash entry names (CreateFromDirectory writes backslashes on PS 5.1)
  files_map <- list(
    "[Content_Types].xml"          = file.path(tmp_dir, "[Content_Types].xml"),
    "_rels/.rels"                  = file.path(tmp_dir, "_rels", ".rels"),
    "word/_rels/document.xml.rels" = file.path(tmp_dir, "word", "_rels", "document.xml.rels"),
    "word/styles.xml"              = file.path(tmp_dir, "word", "styles.xml"),
    "word/document.xml"            = file.path(tmp_dir, "word", "document.xml")
  )
  out_norm <- normalizePath(out_docx, winslash = "\\", mustWork = FALSE)
  entry_cmds <- vapply(names(files_map), function(en) {
    fp <- normalizePath(files_map[[en]], winslash = "\\", mustWork = TRUE)
    sprintf("[System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($za, '%s', '%s') | Out-Null", fp, en)
  }, character(1))
  ps_cmd <- paste(
    "Add-Type -AssemblyName System.IO.Compression;",
    "Add-Type -AssemblyName System.IO.Compression.FileSystem;",
    sprintf("$za = [System.IO.Compression.ZipFile]::Open('%s', [System.IO.Compression.ZipArchiveMode]::Create);", out_norm),
    paste(entry_cmds, collapse = "; "),
    "; $za.Dispose()"
  )
  status <- system2("powershell", args = c("-NoProfile", "-Command", ps_cmd), stdout = TRUE, stderr = TRUE)
  unlink(tmp_dir, recursive = TRUE)
  if (!file.exists(out_docx)) {
    stop("Failed to build docx: ", out_docx, "\n", paste(status, collapse = "\n"))
  }
  invisible(out_docx)
}

fmt_p <- function(p) {
  ifelse(is.na(p), "NA", ifelse(p < 0.001, "<0.001", sprintf("%.3f", p)))
}

fmt_ci <- function(est, lo, hi, digits = 2, suffix = "") {
  ifelse(
    is.na(est), "NR",
    paste0(
      sprintf(paste0("%.", digits, "f"), est), suffix, " (",
      ifelse(is.na(lo), "NR", sprintf(paste0("%.", digits, "f"), lo)),
      "–",
      ifelse(is.na(hi), "NR", sprintf(paste0("%.", digits, "f"), hi)),
      ")"
    )
  )
}

# ==============================================================================
# STAGE 1: REASON
# ==============================================================================
cat("\n=== STAGE 1: REASON ===\n")
cat("Endpoint: Surv(time, status == 1) | time = months, status: 0=Censored, 1=Died\n")
cat("Research question: Association of clinicopathologic factors with overall survival.\n")
cat("Predictors: age, pathsize/pathscat, lnpos/ln_yesno, histgrad, er, pr (id excluded).\n")

# ==============================================================================
# STAGE 2: READ
# ==============================================================================
cat("\n=== STAGE 2: READ ===\n")
raw_sav <- haven::read_sav(data_path)
cat(sprintf("Raw file bytes: %d | Dimensions: %d rows x %d cols\n",
            file.info(data_path)$size, nrow(raw_sav), ncol(raw_sav)))
cat("Raw column names:", paste(names(raw_sav), collapse = ", "), "\n")

# Extract raw variable metadata before converting
raw_meta <- tibble(
  raw_name = names(raw_sav),
  label    = map_chr(raw_sav, ~ { l <- attr(.x, "label"); if (is.null(l)) "" else as.character(l) }),
  class    = map_chr(raw_sav, ~ paste(class(.x), collapse = ", ")),
  n_na     = map_int(raw_sav, ~ sum(is.na(.x))),
  pct_na   = round(100 * n_na / nrow(raw_sav), 1)
)
print(as.data.frame(raw_meta))

# Clean column names via janitor and inspect hidden sentinel values
df_clean <- raw_sav |>
  janitor::clean_names()

cat("\nCleaned column names:", paste(names(df_clean), collapse = ", "), "\n")

# Verify no unexpected coded Unknown values exist inside haven_labelled cols
for (v in c("histgrad", "er", "pr", "status", "pathscat", "ln_yesno")) {
  vals <- sort(unique(na.omit(as.numeric(df_clean[[v]]))))
  cat(sprintf("  %s unique non-NA numeric codes: %s\n", v, paste(vals, collapse = ", ")))
}

# Build analysis dataset preserving numeric outcome and clean labelled factors
df <- df_clean |>
  mutate(
    id       = as.integer(id),
    age      = as.numeric(age),
    pathsize = as.numeric(pathsize),
    lnpos    = as.integer(lnpos),
    time     = as.numeric(time),
    event    = as.integer(as.numeric(status)),
    status_f = factor(event, levels = c(0L, 1L), labels = c("Censored", "Died")),
    histgrad = factor(as.numeric(histgrad), levels = c(1, 2, 3),
                      labels = c("Grade 1", "Grade 2", "Grade 3")),
    er       = factor(as.numeric(er), levels = c(0, 1),
                      labels = c("Negative", "Positive")),
    pr       = factor(as.numeric(pr), levels = c(0, 1),
                      labels = c("Negative", "Positive")),
    # Drop unused level 0 ("0 cm") after logging count == 0
    pathscat = factor(as.numeric(pathscat), levels = c(1, 2, 3),
                      labels = c("<= 2 cm", "2-5 cm", "> 5 cm")),
    ln_yesno = factor(as.numeric(ln_yesno), levels = c(0, 1),
                      labels = c("No", "Yes")),
    # Derived sensitivity copies retaining NA as explicit "Unknown"
    histgrad_unk = forcats::fct_na_value_to_level(histgrad, level = "Unknown"),
    er_unk       = forcats::fct_na_value_to_level(er, level = "Unknown"),
    pr_unk       = forcats::fct_na_value_to_level(pr, level = "Unknown"),
    # Categorized helpers strictly for KM visualization / stratification
    age_grp = factor(
      case_when(
        age < 50 ~ "< 50 yrs",
        age < 65 ~ "50-64 yrs",
        TRUE     ~ ">= 65 yrs"
      ),
      levels = c("< 50 yrs", "50-64 yrs", ">= 65 yrs")
    ),
    lnpos_grp = factor(
      case_when(
        lnpos == 0 ~ "0 nodes",
        lnpos <= 3 ~ "1-3 nodes",
        TRUE       ~ ">= 4 nodes"
      ),
      levels = c("0 nodes", "1-3 nodes", ">= 4 nodes")
    ),
    lnpos_log1p = log1p(lnpos),
    age_10      = age / 10
  )

# Assign clean variable labels (for gtsummary / reporting)
var_labels <- list(
  age      ~ "Age (years)",
  age_grp  ~ "Age group",
  pathsize ~ "Pathologic tumor size (cm)",
  pathscat ~ "Pathologic tumor size category",
  lnpos    ~ "Positive axillary lymph nodes (n)",
  lnpos_grp ~ "Positive lymph node group",
  ln_yesno ~ "Lymph node involvement",
  histgrad ~ "Histologic grade",
  er       ~ "Estrogen receptor (ER) status",
  pr       ~ "Progesterone receptor (PR) status",
  time     ~ "Follow-up time (months)",
  status_f ~ "Vital status"
)

# Check duplicate IDs & skipped IDs
n_dup_id   <- sum(duplicated(df$id))
n_dup_rows <- sum(duplicated(dplyr::select(df, -id)))
id_span    <- seq(min(df$id), max(df$id))
missing_ids <- setdiff(id_span, df$id)
cat(sprintf("Duplicate IDs: %d | Duplicate covariate rows (excl. id): %d\n", n_dup_id, n_dup_rows))
cat(sprintf("ID range: %d to %d (%d rows; %d skipped IDs)\n",
            min(df$id), max(df$id), nrow(df), length(missing_ids)))

# Check unused pathscat == 0 count from raw data
n_pathscat_0 <- sum(as.numeric(df_clean$pathscat) == 0, na.rm = TRUE)
cat(sprintf("Raw rows with pathscat == 0 ('0 cm'): %d (unused level dropped)\n", n_pathscat_0))

# ==============================================================================
# STAGE 3: EXPLORE
# ==============================================================================
cat("\n=== STAGE 3: EXPLORE ===\n")

# 3a. Data entry consistency checks
ln_mismatch <- df |>
  filter((ln_yesno == "Yes" & lnpos == 0) | (ln_yesno == "No" & lnpos > 0))
path_mismatch <- df |>
  filter(!is.na(pathsize) & !is.na(pathscat)) |>
  mutate(expected = case_when(
    pathsize <= 2 ~ "<= 2 cm",
    pathsize <= 5 ~ "2-5 cm",
    TRUE          ~ "> 5 cm"
  )) |>
  filter(as.character(pathscat) != expected)

cat(sprintf("Check time <= 0: %d rows\n", sum(df$time <= 0, na.rm = TRUE)))
cat(sprintf("Check age < 18 or > 100: %d rows\n", sum(df$age < 18 | df$age > 100, na.rm = TRUE)))
cat(sprintf("Check pathsize <= 0 or > 20: %d rows\n", sum(df$pathsize <= 0 | df$pathsize > 20, na.rm = TRUE)))
cat(sprintf("Check lnpos < 0: %d rows\n", sum(df$lnpos < 0, na.rm = TRUE)))
cat(sprintf("Consistency mismatch ln_yesno vs lnpos: %d rows\n", nrow(ln_mismatch)))
cat(sprintf("Consistency mismatch pathscat vs pathsize: %d rows\n", nrow(path_mismatch)))
if (nrow(path_mismatch) > 0) {
  print(path_mismatch |> dplyr::select(id, pathsize, pathscat, expected) |> head(15))
}

# 3b. Numeric summaries, skewness & Tukey IQR outliers
skewness_fn <- function(x) {
  x <- x[!is.na(x)]
  n <- length(x)
  s <- sd(x)
  if (n < 3 || s == 0) return(NA_real_)
  sum(((x - mean(x)) / s)^3) * n / ((n - 1) * (n - 2))
}

num_vars <- c("age", "pathsize", "lnpos", "time")
num_summary <- map_dfr(num_vars, function(v) {
  x <- df[[v]]
  xn <- x[!is.na(x)]
  q1 <- quantile(xn, 0.25)
  q3 <- quantile(xn, 0.75)
  iqr <- q3 - q1
  lo_f <- q1 - 1.5 * iqr
  hi_f <- q3 + 1.5 * iqr
  n_out_lo <- sum(xn < lo_f)
  n_out_hi <- sum(xn > hi_f)
  tibble(
    variable = v,
    n = length(xn),
    n_miss = sum(is.na(x)),
    mean = round(mean(xn), 2),
    sd = round(sd(xn), 2),
    median = round(median(xn), 2),
    q1 = round(as.numeric(q1), 2),
    q3 = round(as.numeric(q3), 2),
    min = round(min(xn), 2),
    max = round(max(xn), 2),
    skewness = round(skewness_fn(xn), 2),
    tukey_lo = round(as.numeric(lo_f), 2),
    tukey_hi = round(as.numeric(hi_f), 2),
    n_outliers_lo = n_out_lo,
    n_outliers_hi = n_out_hi
  )
})
cat("\nNumeric Distribution & Outlier Summary:\n")
print(as.data.frame(num_summary))

# Inspect extreme lnpos values (>= 10)
cat("\nExtreme lnpos (>= 10) count:", sum(df$lnpos >= 10),
    "| Max:", max(df$lnpos),
    "| Top values:", paste(sort(df$lnpos[df$lnpos >= 10], decreasing = TRUE), collapse = ", "), "\n")

# 3c. Missingness audit & co-missingness patterns
miss_vars <- c("pathsize", "pathscat", "histgrad", "er", "pr")
miss_summary <- tibble(
  Variable = c("Age (years)", "Pathologic tumor size (cm)", "Pathologic tumor size cat.",
               "Positive lymph nodes (n)", "Lymph node involvement",
               "Histologic grade", "ER status", "PR status", "Follow-up time (months)", "Vital status"),
  Column = c("age", "pathsize", "pathscat", "lnpos", "ln_yesno",
             "histgrad", "er", "pr", "time", "status"),
  N_Present = map_int(Column, ~ sum(!is.na(df_clean[[.x]]))),
  N_Missing = map_int(Column, ~ sum(is.na(df_clean[[.x]]))),
  Pct_Missing = round(100 * N_Missing / nrow(df), 1)
)

miss_patterns <- df |>
  mutate(
    m_size = ifelse(is.na(pathsize), "Size", "."),
    m_grd  = ifelse(is.na(histgrad), "Grade", "."),
    m_er   = ifelse(is.na(er), "ER", "."),
    m_pr   = ifelse(is.na(pr), "PR", ".")
  ) |>
  unite("Missing_Pattern", m_size, m_grd, m_er, m_pr, sep = " + ") |>
  mutate(
    Missing_Pattern = str_replace_all(Missing_Pattern, "( \\+ \\.)|(\\. \\+ )", ""),
    Missing_Pattern = ifelse(Missing_Pattern == ".", "Complete (none missing)", Missing_Pattern)
  ) |>
  group_by(Missing_Pattern) |>
  summarise(
    n = n(),
    pct = round(100 * n() / nrow(df), 1),
    events = sum(event),
    event_rate_pct = round(100 * mean(event), 1),
    median_time = round(median(time), 1),
    .groups = "drop"
  ) |>
  arrange(desc(n))

cat("\nMissingness Patterns:\n")
print(as.data.frame(miss_patterns))

# Complete-case flag for primary model covariates (age, pathsize, lnpos, histgrad, er, pr)
df <- df |>
  mutate(
    complete_primary = if_else(
      !is.na(age) & !is.na(pathsize) & !is.na(lnpos) & !is.na(histgrad) & !is.na(er) & !is.na(pr),
      "Complete cases", "Incomplete (any NA)"
    ),
    complete_primary = factor(complete_primary, levels = c("Complete cases", "Incomplete (any NA)"))
  )

cat(sprintf("\nComplete-case primary cohort: n = %d (%.1f%%), events = %d (%.1f%%)\n",
            sum(df$complete_primary == "Complete cases"),
            100 * mean(df$complete_primary == "Complete cases"),
            sum(df$event[df$complete_primary == "Complete cases"]),
            100 * mean(df$event[df$complete_primary == "Complete cases"])))
cat(sprintf("Incomplete cohort:            n = %d (%.1f%%), events = %d (%.1f%%)\n",
            sum(df$complete_primary == "Incomplete (any NA)"),
            100 * mean(df$complete_primary == "Incomplete (any NA)"),
            sum(df$event[df$complete_primary == "Incomplete (any NA)"]),
            100 * mean(df$event[df$complete_primary == "Incomplete (any NA)"])))

# Complete vs Incomplete comparison table (Table 2)
tbl2_miss_cmp <- df |>
  dplyr::select(complete_primary, status_f, time, age, pathsize, lnpos, ln_yesno, histgrad, er, pr) |>
  tbl_summary(
    by = complete_primary,
    label = var_labels[c(1, 3, 5, 7, 8, 9, 10, 11, 12)],
    statistic = list(
      all_continuous() ~ "{median} ({p25}, {p75})",
      all_categorical() ~ "{n} ({p}%)"
    ),
    digits = all_continuous() ~ 1,
    missing_text = "Missing"
  ) |>
  add_p(test = list(
    all_continuous() ~ "wilcox.test",
    all_categorical() ~ "chisq.test"
  )) |>
  add_overall() |>
  bold_labels() |>
  modify_caption("**Table 2. Comparison of Complete-Case vs. Incomplete Records**")

# Table 1: Descriptive Baseline Characteristics overall and by vital status
tbl1_desc <- df |>
  dplyr::select(status_f, age, age_grp, pathsize, pathscat, lnpos, lnpos_grp, ln_yesno,
                histgrad, er, pr, time) |>
  tbl_summary(
    by = status_f,
    label = var_labels[1:11],
    statistic = list(
      all_continuous() ~ "{median} ({p25}, {p75})",
      all_categorical() ~ "{n} ({p}%)"
    ),
    digits = list(
      age ~ 1, pathsize ~ 1, lnpos ~ 0, time ~ 1
    ),
    missing_text = "Missing"
  ) |>
  add_overall(last = FALSE) |>
  add_p(test = list(
    all_continuous() ~ "wilcox.test",
    all_categorical() ~ "fisher.test"
  ), test.args = all_tests("fisher.test") ~ list(simulate.p.value = TRUE, B = 10000)) |>
  bold_labels() |>
  modify_header(label ~ "**Characteristic**") |>
  modify_caption("**Table 1. Baseline Clinicopathologic Characteristics Overall and by Vital Status**")

# Also store mean (SD) note for age
cat(sprintf("\nAge mean (SD): %.1f (%.1f) | Median (IQR): %.1f (%.1f–%.1f)\n",
            mean(df$age), sd(df$age), median(df$age), quantile(df$age, 0.25), quantile(df$age, 0.75)))

# 3d. Exploratory Plots
# fig01: Histograms of numeric variables with median line
num_long <- df |>
  dplyr::select(id, status_f, age, pathsize, lnpos, time) |>
  pivot_longer(cols = c(age, pathsize, lnpos, time), names_to = "variable", values_to = "value") |>
  filter(!is.na(value)) |>
  mutate(variable = factor(variable,
    levels = c("age", "pathsize", "lnpos", "time"),
    labels = c("Age (years)", "Pathologic tumor size (cm)", "Positive lymph nodes (n)", "Follow-up time (months)")
  ))

med_df <- num_long |>
  group_by(variable) |>
  summarise(med = median(value), .groups = "drop")

p_hist <- ggplot(num_long, aes(x = value)) +
  geom_histogram(bins = 28, fill = oi_cols[1], color = "white", alpha = 0.85) +
  geom_vline(data = med_df, aes(xintercept = med), color = oi_cols[2], linetype = "dashed", linewidth = 0.8) +
  facet_wrap(~ variable, scales = "free", ncol = 2) +
  labs(
    title = "Distribution of Continuous Variables",
    subtitle = "Breast cancer survival cohort (n = 1,207; dashed orange line = median)",
    x = NULL, y = "Count"
  ) +
  theme_pub()
save_png(p_hist, "fig01_numeric_histograms.png", width = 9.5, height = 6.5)

# fig02: Boxplots stratified by vital status showing outliers
p_box <- ggplot(num_long, aes(x = status_f, y = value, fill = status_f)) +
  geom_boxplot(alpha = 0.75, outlier.alpha = 0.55, outlier.size = 1.6, width = 0.55) +
  scale_fill_manual(values = c("Censored" = oi_cols[1], "Died" = oi_cols[2]), guide = "none") +
  facet_wrap(~ variable, scales = "free_y", ncol = 2) +
  labs(
    title = "Boxplots of Continuous Variables by Vital Status",
    subtitle = "Points beyond Tukey fences (1.5 × IQR) represent statistical outliers",
    x = "Vital status", y = NULL
  ) +
  theme_pub()
save_png(p_box, "fig02_numeric_boxplots.png", width = 9.5, height = 6.5)

# fig03: Categorical bar charts including Missing category
cat_long <- df |>
  transmute(
    `Vital status`          = as.character(status_f),
    `Histologic grade`      = as.character(histgrad_unk),
    `ER status`             = as.character(er_unk),
    `PR status`             = as.character(pr_unk),
    `Tumor size category`   = as.character(forcats::fct_na_value_to_level(pathscat, "Unknown")),
    `Lymph node involved`   = as.character(ln_yesno)
  ) |>
  pivot_longer(everything(), names_to = "variable", values_to = "category") |>
  count(variable, category) |>
  group_by(variable) |>
  mutate(pct = 100 * n / sum(n)) |>
  ungroup() |>
  mutate(
    is_miss = category == "Unknown",
    category = factor(category, levels = c(
      "Censored", "Died", "Grade 1", "Grade 2", "Grade 3",
      "Negative", "Positive", "<= 2 cm", "2-5 cm", "> 5 cm",
      "No", "Yes", "Unknown"
    ))
  )

p_cat <- ggplot(cat_long, aes(x = category, y = n, fill = is_miss)) +
  geom_col(width = 0.68, alpha = 0.9) +
  geom_text(aes(label = sprintf("%d\n(%.1f%%)", n, pct)), vjust = -0.15, size = 2.8, lineheight = 0.9) +
  scale_fill_manual(values = c("FALSE" = oi_cols[1], "TRUE" = oi_cols[8]),
                    labels = c("Observed", "Missing (NA)"), name = NULL) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.22))) +
  facet_wrap(~ variable, scales = "free_x", ncol = 3) +
  labs(
    title = "Categorical Variable Frequencies (Including Missing Values)",
    subtitle = "Breast cancer survival cohort (n = 1,207; grey bars denote NA entries)",
    x = NULL, y = "Number of patients"
  ) +
  theme_pub(base_size = 10) +
  theme(axis.text.x = element_text(angle = 20, hjust = 1))
save_png(p_cat, "fig03_categorical_bars.png", width = 10.5, height = 6.8)

# fig04: Missingness summary + pattern plot
p_miss_var <- miss_summary |>
  filter(N_Missing > 0) |>
  mutate(Variable = fct_reorder(Variable, Pct_Missing)) |>
  ggplot(aes(x = Pct_Missing, y = Variable)) +
  geom_col(fill = oi_cols[2], width = 0.62, alpha = 0.88) +
  geom_text(aes(label = sprintf("%d (%.1f%%)", N_Missing, Pct_Missing)), hjust = -0.08, size = 3.2) +
  scale_x_continuous(limits = c(0, 38), expand = expansion(mult = c(0, 0.05))) +
  labs(title = "A. Missingness by Variable", x = "% Missing (of n = 1,207)", y = NULL) +
  theme_pub(base_size = 10)

p_miss_pat <- miss_patterns |>
  slice_head(n = 8) |>
  mutate(Missing_Pattern = fct_reorder(Missing_Pattern, n)) |>
  ggplot(aes(x = n, y = Missing_Pattern, fill = Missing_Pattern == "Complete (none missing)")) +
  geom_col(width = 0.65, alpha = 0.9) +
  geom_text(aes(label = sprintf("%d (%.1f%% | %d deaths)", n, pct, events)), hjust = -0.05, size = 2.9) +
  scale_fill_manual(values = c("TRUE" = oi_cols[3], "FALSE" = oi_cols[1]), guide = "none") +
  scale_x_continuous(expand = expansion(mult = c(0, 0.42))) +
  labs(title = "B. Top Co-Missingness Patterns", x = "Number of patients", y = NULL) +
  theme_pub(base_size = 10)

p_miss <- p_miss_var / p_miss_pat +
  plot_annotation(
    title = "Missing Data Audit — Breast Cancer Survival Cohort",
    subtitle = "Variables with zero missing values (age, lnpos, ln_yesno, time, status) are omitted from Panel A",
    theme = theme(plot.title = element_text(face = "bold", size = 13),
                  plot.subtitle = element_text(color = "grey30", size = 10))
  )
save_png(p_miss, "fig04_missingness_summary.png", width = 10, height = 7)

# ==============================================================================
# STAGE 4: ASSUME
# ==============================================================================
cat("\n=== STAGE 4: ASSUME ===\n")

# Reverse Kaplan-Meier for follow-up distribution (censoring = event)
rev_km <- survfit(Surv(time, 1 - event) ~ 1, data = df, conf.type = "log-log")
rev_med <- summary(rev_km)$table
cat(sprintf("Reverse KM median follow-up: %.1f months (95%% CI: %.1f–%.1f)\n",
            rev_med["median"], rev_med["0.95LCL"], rev_med["0.95UCL"]))

# Check whether follow-up/censoring distribution differs by key predictors
cat("Reverse KM log-rank tests (checking differential censoring by covariates):\n")
for (v in c("histgrad", "er", "pr", "pathscat", "ln_yesno", "age_grp")) {
  sub <- df |> filter(!is.na(.data[[v]]))
  sd_rev <- survdiff(as.formula(paste0("Surv(time, 1 - event) ~ ", v)), data = sub)
  p_rev <- 1 - pchisq(sd_rev$chisq, df = length(sd_rev$n) - 1)
  cat(sprintf("  %-10s: chi2 = %.2f, df = %d, p = %s\n",
              v, sd_rev$chisq, length(sd_rev$n) - 1, fmt_p(p_rev)))
}

# ==============================================================================
# STAGE 5: ANALYSE (Kaplan-Meier & Log-Rank)
# ==============================================================================
cat("\n=== STAGE 5: ANALYSE (KAPLAN-MEIER & LOG-RANK) ===\n")

# Reusable KM + aligned Number-at-Risk plot builder (ggplot2 + patchwork only)
make_km_plot <- function(data, group_var = NULL, title = NULL, subtitle = NULL,
                         legend_title = NULL, time_breaks = seq(0, 120, by = 24),
                         palette = oi_cols, show_ci = TRUE, risk_text_size = 3.0) {
  if (is.null(group_var)) {
    fit <- survfit(Surv(time, event) ~ 1, data = data, conf.type = "log-log")
    df_km <- broom::tidy(fit) |>
      mutate(strata = "Overall")
    # Prepend time 0 row
    t0 <- tibble(time = 0, estimate = 1, conf.low = 1, conf.high = 1, n.censor = 0, strata = "Overall")
    df_km <- bind_rows(t0, df_km |> dplyr::select(time, estimate, conf.low, conf.high, n.censor, strata))
    strata_levels <- "Overall"
    lr_label <- sprintf("n = %d | Events = %d (%.1f%%)", nrow(data), sum(data$event), 100 * mean(data$event))
    cols <- palette[1]
  } else {
    sub <- data |> filter(!is.na(.data[[group_var]]))
    form <- as.formula(paste0("Surv(time, event) ~ ", group_var))
    fit <- survfit(form, data = sub, conf.type = "log-log")
    sd_fit <- survdiff(form, data = sub)
    p_lr <- 1 - pchisq(sd_fit$chisq, df = length(sd_fit$n) - 1)
    lr_label <- sprintf("Log-rank p %s (chi2 = %.2f, n = %d, events = %d)",
                        ifelse(p_lr < 0.001, "< 0.001", paste0("= ", fmt_p(p_lr))),
                        sd_fit$chisq, nrow(sub), sum(sub$event))
    strata_levels <- levels(factor(sub[[group_var]]))
    prefix <- paste0("^", group_var, "=")
    df_km <- broom::tidy(fit) |>
      mutate(strata = str_remove(strata, prefix)) |>
      dplyr::select(time, estimate, conf.low, conf.high, n.censor, strata)
    t0 <- tibble(time = 0, estimate = 1, conf.low = 1, conf.high = 1, n.censor = 0, strata = strata_levels)
    df_km <- bind_rows(t0, df_km) |>
      mutate(strata = factor(strata, levels = strata_levels))
    cols <- palette[seq_along(strata_levels)]
    names(cols) <- strata_levels
  }

  cens_pts <- df_km |> filter(n.censor > 0)
  max_t <- max(time_breaks)

  p_surv <- ggplot(df_km, aes(x = time, y = estimate, color = strata, fill = strata)) +
    {if (show_ci) geom_ribbon(aes(ymin = conf.low, ymax = conf.high), alpha = 0.14, color = NA,
                              stat = "identity") else NULL} +
    geom_step(linewidth = 0.9) +
    geom_point(data = cens_pts, shape = 3, size = 1.6, alpha = 0.7, show.legend = FALSE) +
    scale_color_manual(values = cols, name = legend_title) +
    scale_fill_manual(values = cols, name = legend_title) +
    scale_x_continuous(breaks = time_breaks, limits = c(0, max(max_t, max(data$time, na.rm = TRUE) * 1.02))) +
    scale_y_continuous(limits = c(0, 1.02), labels = scales::percent_format(accuracy = 1)) +
    labs(
      title = title,
      subtitle = if (is.null(subtitle)) lr_label else paste0(subtitle, " | ", lr_label),
      x = NULL, y = "Survival probability"
    ) +
    theme_pub(base_size = 10) +
    theme(
      legend.position = if (is.null(group_var)) "none" else "top",
      axis.text.x = element_blank(),
      axis.ticks.x = element_blank(),
      plot.margin = margin(6, 10, 0, 10)
    )

  # Build exact number-at-risk table at time_breaks
  sm_risk <- summary(fit, times = time_breaks, extend = TRUE)
  if (is.null(group_var)) {
    risk_df <- tibble(time = sm_risk$time, n_risk = sm_risk$n.risk, strata = "Overall")
  } else {
    prefix <- paste0("^", group_var, "=")
    risk_df <- tibble(
      time = sm_risk$time,
      n_risk = sm_risk$n.risk,
      strata = factor(str_remove(as.character(sm_risk$strata), prefix), levels = strata_levels)
    )
  }

  p_risk <- ggplot(risk_df, aes(x = time, y = fct_rev(strata), label = n_risk, color = strata)) +
    geom_text(size = risk_text_size, fontface = "bold", show.legend = FALSE) +
    scale_color_manual(values = cols) +
    scale_x_continuous(breaks = time_breaks, limits = c(0, max(max_t, max(data$time, na.rm = TRUE) * 1.02))) +
    labs(x = "Time (months)", y = "At risk") +
    theme_minimal(base_size = 9) +
    theme(
      panel.grid = element_blank(),
      axis.title.x = element_text(face = "bold", margin = margin(t = 4)),
      axis.title.y = element_text(face = "bold", size = 8.5),
      axis.text.y = element_text(face = "bold", size = 8),
      plot.margin = margin(0, 10, 6, 10)
    )

  ratio <- if (length(strata_levels) == 1) c(4.2, 0.9) else if (length(strata_levels) == 2) c(4.0, 1.1) else c(3.8, 1.35)
  p_surv / p_risk + plot_layout(heights = ratio)
}

# Helper: extract KM summary table row(s) with 1-, 3-, 5-year survival, median, RMST(60), log-rank
extract_km_stats <- function(data, group_var = NULL, label = "Overall", tau = 60) {
  if (is.null(group_var)) {
    fit <- survfit(Surv(time, event) ~ 1, data = data, conf.type = "log-log")
    tab <- summary(fit, rmean = tau)$table
    sm  <- summary(fit, times = c(12, 36, 60), extend = TRUE)
    rmst_est <- as.numeric(tab["rmean"])
    rmst_se  <- as.numeric(tab["se(rmean)"])
    tibble(
      Variable = label,
      Stratum  = "Overall cohort",
      n        = as.integer(tab["records"]),
      Events   = as.integer(tab["events"]),
      `Median (95% CI)` = fmt_ci(tab["median"], tab["0.95LCL"], tab["0.95UCL"], digits = 1),
      `1-yr survival`   = fmt_ci(100 * sm$surv[sm$time == 12], 100 * sm$lower[sm$time == 12], 100 * sm$upper[sm$time == 12], 1, "%"),
      `3-yr survival`   = fmt_ci(100 * sm$surv[sm$time == 36], 100 * sm$lower[sm$time == 36], 100 * sm$upper[sm$time == 36], 1, "%"),
      `5-yr survival`   = fmt_ci(100 * sm$surv[sm$time == 60], 100 * sm$lower[sm$time == 60], 100 * sm$upper[sm$time == 60], 1, "%"),
      `RMST 60m (95% CI)` = fmt_ci(rmst_est, pmax(0, rmst_est - 1.96 * rmst_se), pmin(tau, rmst_est + 1.96 * rmst_se), 1),
      `Log-rank chi2 (df)` = "—",
      `Log-rank p`         = "—"
    )
  } else {
    sub <- data |> filter(!is.na(.data[[group_var]]))
    form <- as.formula(paste0("Surv(time, event) ~ ", group_var))
    fit <- survfit(form, data = sub, conf.type = "log-log")
    sd_fit <- survdiff(form, data = sub)
    df_lr <- length(sd_fit$n) - 1
    p_lr <- 1 - pchisq(sd_fit$chisq, df = df_lr)
    tab <- summary(fit, rmean = tau)$table
    sm  <- summary(fit, times = c(12, 36, 60), extend = TRUE)
    prefix <- paste0("^", group_var, "=")
    rn <- str_remove(rownames(tab), prefix)
    map_dfr(seq_along(rn), function(i) {
      st <- rn[i]
      st_full <- rownames(tab)[i]
      idx <- which(as.character(sm$strata) == st_full)
      rmst_est <- as.numeric(tab[i, "rmean"])
      rmst_se  <- as.numeric(tab[i, "se(rmean)"])
      tibble(
        Variable = label,
        Stratum  = st,
        n        = as.integer(tab[i, "records"]),
        Events   = as.integer(tab[i, "events"]),
        `Median (95% CI)` = fmt_ci(tab[i, "median"], tab[i, "0.95LCL"], tab[i, "0.95UCL"], digits = 1),
        `1-yr survival`   = fmt_ci(100 * sm$surv[idx[sm$time[idx] == 12]], 100 * sm$lower[idx[sm$time[idx] == 12]], 100 * sm$upper[idx[sm$time[idx] == 12]], 1, "%"),
        `3-yr survival`   = fmt_ci(100 * sm$surv[idx[sm$time[idx] == 36]], 100 * sm$lower[idx[sm$time[idx] == 36]], 100 * sm$upper[idx[sm$time[idx] == 36]], 1, "%"),
        `5-yr survival`   = fmt_ci(100 * sm$surv[idx[sm$time[idx] == 60]], 100 * sm$lower[idx[sm$time[idx] == 60]], 100 * sm$upper[idx[sm$time[idx] == 60]], 1, "%"),
        `RMST 60m (95% CI)` = fmt_ci(rmst_est, pmax(0, rmst_est - 1.96 * rmst_se), pmin(tau, rmst_est + 1.96 * rmst_se), 1),
        `Log-rank chi2 (df)` = if (i == 1) sprintf("%.2f (%d)", sd_fit$chisq, df_lr) else "",
        `Log-rank p`         = if (i == 1) fmt_p(p_lr) else ""
      )
    })
  }
}

km_summary_df <- bind_rows(
  extract_km_stats(df, NULL, "Overall"),
  extract_km_stats(df, "age_grp", "Age group"),
  extract_km_stats(df, "pathscat", "Tumor size category"),
  extract_km_stats(df, "ln_yesno", "Lymph node involvement"),
  extract_km_stats(df, "lnpos_grp", "Positive lymph nodes"),
  extract_km_stats(df, "histgrad", "Histologic grade"),
  extract_km_stats(df, "er", "ER status"),
  extract_km_stats(df, "pr", "PR status")
)
cat("\nKaplan-Meier & Log-Rank Summary:\n")
print(as.data.frame(km_summary_df))

# KM Figures (aligned risk tables)
p_km_all <- make_km_plot(
  df, NULL,
  title = "Overall Kaplan–Meier Survival Curve",
  subtitle = "Breast cancer survival cohort (95% log–log CI; ticks = censored)"
)
save_png(p_km_all, "fig05_km_overall.png", width = 8.5, height = 6)

p_km_path <- make_km_plot(df, "pathscat", title = "A. Tumor Size Category", legend_title = "Size")
p_km_lnyn <- make_km_plot(df, "ln_yesno", title = "B. Lymph Node Involvement", legend_title = "Nodes?")
p_km_lngp <- make_km_plot(df, "lnpos_grp", title = "C. Positive Lymph Node Count", legend_title = "Nodes")
p_km_tn <- wrap_elements(p_km_path) / wrap_elements(p_km_lnyn) / wrap_elements(p_km_lngp) +
  plot_annotation(
    title = "Kaplan–Meier Curves by Tumor Size and Lymph Node Involvement",
    theme = theme(plot.title = element_text(face = "bold", size = 13))
  )
save_png(p_km_tn, "fig06_km_tumor_nodal.png", width = 9.5, height = 13.5)

p_km_grd <- make_km_plot(df, "histgrad", title = "A. Histologic Grade", legend_title = "Grade")
p_km_er  <- make_km_plot(df, "er", title = "B. Estrogen Receptor (ER)", legend_title = "ER")
p_km_pr  <- make_km_plot(df, "pr", title = "C. Progesterone Receptor (PR)", legend_title = "PR")
p_km_gr <- wrap_elements(p_km_grd) / wrap_elements(p_km_er) / wrap_elements(p_km_pr) +
  plot_annotation(
    title = "Kaplan–Meier Curves by Histologic Grade and Hormone Receptor Status",
    theme = theme(plot.title = element_text(face = "bold", size = 13))
  )
save_png(p_km_gr, "fig07_km_grade_receptors.png", width = 9.5, height = 13.5)

p_km_age <- make_km_plot(df, "age_grp", title = "Kaplan–Meier Survival Curves by Age Group", legend_title = "Age")
save_png(p_km_age, "fig08_km_age_groups.png", width = 8.5, height = 6)

# Check log-rank expected event warnings (sparse cells)
lr_expected_check <- map_dfr(c("age_grp", "pathscat", "ln_yesno", "lnpos_grp", "histgrad", "er", "pr"), function(v) {
  sub <- df |> filter(!is.na(.data[[v]]))
  sd_fit <- survdiff(as.formula(paste0("Surv(time, event) ~ ", v)), data = sub)
  tibble(variable = v, min_n = min(sd_fit$n), min_exp_events = round(min(sd_fit$exp), 2), min_obs_events = min(sd_fit$obs))
})
cat("\nLog-rank Sparse-Cell Check (minimum group size, observed & expected events):\n")
print(as.data.frame(lr_expected_check))

# ==============================================================================
# STAGE 6: ASSESS (Cox PH Modeling, Functional Form, PH, Diagnostics & broom)
# ==============================================================================
cat("\n=== STAGE 6: ASSESS (COX PH & DIAGNOSTICS) ===\n")

# 6a. Univariable Cox PH regression (testing BOTH continuous & categorical pairs)
uni_specs <- list(
  list(var = "age",         label = "Age (per year)"),
  list(var = "age_10",      label = "Age (per 10 years)"),
  list(var = "pathsize",    label = "Pathologic tumor size (cm)"),
  list(var = "pathscat",    label = "Pathologic tumor size category"),
  list(var = "lnpos",       label = "Positive lymph nodes (per node)"),
  list(var = "lnpos_log1p", label = "Positive lymph nodes [log(1 + n)]"),
  list(var = "ln_yesno",    label = "Lymph node involvement (Yes vs No)"),
  list(var = "histgrad",    label = "Histologic grade"),
  list(var = "er",          label = "ER status (Positive vs Negative)"),
  list(var = "pr",          label = "PR status (Positive vs Negative)")
)

uni_results <- map_dfr(uni_specs, function(sp) {
  f <- as.formula(paste0("Surv(time, event) ~ ", sp$var))
  fit <- coxph(f, data = df)
  gl  <- broom::glance(fit)
  td  <- broom::tidy(fit, exponentiate = TRUE, conf.int = TRUE)
  td |>
    transmute(
      Predictor = sp$label,
      Term = term,
      n = gl$n,
      Events = gl$nevent,
      HR = estimate,
      CI_low = conf.low,
      CI_high = conf.high,
      `HR (95% CI)` = fmt_ci(estimate, conf.low, conf.high, 2),
      `p-value` = fmt_p(p.value),
      p_raw = p.value,
      `C-index` = round(gl$concordance, 3)
    )
})
cat("\nUnivariable Cox PH Results (via broom):\n")
print(as.data.frame(uni_results |> dplyr::select(Predictor, Term, n, Events, `HR (95% CI)`, `p-value`, `C-index`)))

# 6b. Multivariable Cox PH Models (a priori clinical variables)
df_cc <- df |>
  filter(!is.na(age), !is.na(pathsize), !is.na(lnpos), !is.na(histgrad), !is.na(er), !is.na(pr)) |>
  mutate(complete_row = TRUE)

df_unk <- df |>
  filter(!is.na(age), !is.na(pathsize), !is.na(lnpos))

# Model A: Complete-case, continuous size & nodes
fit_A <- coxph(Surv(time, event) ~ age + pathsize + lnpos + histgrad + er + pr, data = df_cc, x = TRUE, y = TRUE)
# Model A_log: Complete-case, continuous size & log(1 + lnpos)
fit_A_log <- coxph(Surv(time, event) ~ age + pathsize + lnpos_log1p + histgrad + er + pr, data = df_cc, x = TRUE, y = TRUE)
# Model B: Complete-case, categorical size & binary nodes
fit_B <- coxph(Surv(time, event) ~ age + pathscat + ln_yesno + histgrad + er + pr, data = df_cc, x = TRUE, y = TRUE)
# Model C: Explicit "Unknown" category (grade/ER/PR), continuous size & nodes
fit_C <- coxph(Surv(time, event) ~ age + pathsize + lnpos + histgrad_unk + er_unk + pr_unk, data = df_unk, x = TRUE, y = TRUE)
# Model D: Explicit "Unknown" category (grade/ER/PR), categorical size & binary nodes
fit_D <- coxph(Surv(time, event) ~ age + pathscat + ln_yesno + histgrad_unk + er_unk + pr_unk, data = df_unk, x = TRUE, y = TRUE)

# Parsimonious sensitivity model (if EPV < 10)
fit_parsim <- coxph(Surv(time, event) ~ pathsize + ln_yesno + histgrad + er, data = df_cc, x = TRUE, y = TRUE)

# Print Model A vs A_log AIC & EPV summary
model_meta <- function(fit, name) {
  gl <- broom::glance(fit)
  k_df <- length(coef(fit))
  tibble(
    Model = name,
    n = gl$n,
    Events = gl$nevent,
    df = k_df,
    EPV = round(gl$nevent / k_df, 2),
    AIC = round(AIC(fit), 1),
    Concordance = round(gl$concordance, 3),
    SE_conc = round(gl$std.error.concordance, 3),
    LRT_stat = round(gl$statistic.log, 2),
    LRT_p = fmt_p(gl$p.value.log),
    Wald_p = fmt_p(gl$p.value.wald),
    Score_p = fmt_p(gl$p.value.sc)
  )
}

models_overview <- bind_rows(
  model_meta(fit_A, "Model A: CC + continuous (lnpos)"),
  model_meta(fit_A_log, "Model A_log: CC + continuous [log(1+lnpos)]"),
  model_meta(fit_B, "Model B: CC + categorical (pathscat, ln_yesno)"),
  model_meta(fit_C, "Model C: Unknown-cat + continuous (lnpos)"),
  model_meta(fit_D, "Model D: Unknown-cat + categorical"),
  model_meta(fit_parsim, "Parsimonious CC (4 predictors)")
)
cat("\nMultivariable Cox Models Overview & EPV:\n")
print(as.data.frame(models_overview))

# 6c. Functional form checks (Martingale residuals + natural splines LRT)
cat("\nFunctional Form Nonlinearity Tests (Natural splines vs linear, complete-case adjusted):\n")
ns_age <- coxph(Surv(time, event) ~ splines::ns(age, 3) + pathsize + lnpos + histgrad + er + pr, data = df_cc)
ns_siz <- coxph(Surv(time, event) ~ age + splines::ns(pathsize, 3) + lnpos + histgrad + er + pr, data = df_cc)
# >75% of lnpos are 0, so quantile-based knots collapse; use clinical knots at 1 and 3 nodes
ns_lnp <- coxph(Surv(time, event) ~ age + pathsize + splines::ns(lnpos, knots = c(1, 3)) + histgrad + er + pr, data = df_cc)

lrt_age <- anova(fit_A, ns_age, test = "LRT")
lrt_siz <- anova(fit_A, ns_siz, test = "LRT")
lrt_lnp <- anova(fit_A, ns_lnp, test = "LRT")
ff_df <- tibble(
  Predictor = c("age", "pathsize", "lnpos", "lnpos vs log1p(lnpos)"),
  Test = c("ns(age, df=3) vs linear", "ns(pathsize, df=3) vs linear", "ns(lnpos, knots=1,3) vs linear", "AIC comparison"),
  Delta_df = c(lrt_age$Df[2], lrt_siz$Df[2], lrt_lnp$Df[2], 0),
  Stat = c(
    sprintf("chi2=%.2f", lrt_age$Chisq[2]),
    sprintf("chi2=%.2f", lrt_siz$Chisq[2]),
    sprintf("chi2=%.2f", lrt_lnp$Chisq[2]),
    sprintf("dAIC=%.2f", AIC(fit_A_log) - AIC(fit_A))
  ),
  p_value = c(fmt_p(lrt_age$`Pr(>|Chi|)`[2]), fmt_p(lrt_siz$`Pr(>|Chi|)`[2]), fmt_p(lrt_lnp$`Pr(>|Chi|)`[2]), "—")
)
print(as.data.frame(ff_df))

# Martingale residual plots against continuous predictors
fit_null_cc <- coxph(Surv(time, event) ~ 1, data = df_cc)
mart_df <- df_cc |>
  mutate(mart_null = residuals(fit_null_cc, type = "martingale")) |>
  dplyr::select(id, mart_null, age, pathsize, lnpos, lnpos_log1p) |>
  pivot_longer(cols = c(age, pathsize, lnpos, lnpos_log1p), names_to = "predictor", values_to = "x") |>
  mutate(predictor = factor(predictor,
    levels = c("age", "pathsize", "lnpos", "lnpos_log1p"),
    labels = c("Age (years)", "Pathologic tumor size (cm)", "Positive lymph nodes (n)", "log(1 + positive lymph nodes)")
  ))

p_mart <- ggplot(mart_df, aes(x = x, y = mart_null)) +
  geom_point(alpha = 0.35, size = 1.4, color = oi_cols[1]) +
  geom_hline(yintercept = 0, linetype = "dashed", color = "grey45") +
  geom_smooth(method = "loess", se = TRUE, color = oi_cols[2], fill = oi_cols[2], alpha = 0.15, linewidth = 0.9) +
  facet_wrap(~ predictor, scales = "free_x", ncol = 2) +
  labs(
    title = "Martingale Residual Functional Form Assessment (Null Cox Model)",
    subtitle = sprintf("Complete-case cohort (n = %d, events = %d); orange line = loess smooth with 95%% CI", nrow(df_cc), sum(df_cc$event)),
    x = NULL, y = "Martingale residual"
  ) +
  theme_pub()
save_png(p_mart, "fig09_martingale_functional_form.png", width = 9.5, height = 6.5)

# Select final primary functional form: use fit_A_log if log1p(lnpos) clearly improves AIC (> 2) OR nonlinearity in lnpos
use_log_lnpos <- (AIC(fit_A_log) < AIC(fit_A) - 2) || (lrt_lnp$`Pr(>|Chi|)`[2] < 0.05)
fit_primary <- if (use_log_lnpos) fit_A_log else fit_A
primary_name <- if (use_log_lnpos) "Model A_log (using log1p(lnpos))" else "Model A (linear lnpos)"
cat("\nSelected primary Cox specification:", primary_name, "\n")

# 6d. Pre-specified Interaction checks (EPV permitting)
cat("\nPre-specified Interaction Tests (LRT vs primary main-effects model):\n")
int_er_pr <- update(fit_primary, . ~ . + er:pr)
int_ag_ln <- update(fit_primary, . ~ . + age:ln_yesno)
int_sz_ln <- update(fit_primary, . ~ . + pathsize:ln_yesno)

lrt_i1 <- anova(fit_primary, int_er_pr, test = "LRT")
lrt_i2 <- anova(fit_primary, int_ag_ln, test = "LRT")
lrt_i3 <- anova(fit_primary, int_sz_ln, test = "LRT")
int_df <- tibble(
  Interaction = c("er × pr", "age × ln_yesno", "pathsize × ln_yesno"),
  Chisq = round(c(lrt_i1$Chisq[2], lrt_i2$Chisq[2], lrt_i3$Chisq[2]), 3),
  df = c(lrt_i1$Df[2], lrt_i2$Df[2], lrt_i3$Df[2]),
  p_value = fmt_p(c(lrt_i1$`Pr(>|Chi|)`[2], lrt_i2$`Pr(>|Chi|)`[2], lrt_i3$`Pr(>|Chi|)`[2]))
)
print(as.data.frame(int_df))

# Also log event counts in er x pr cells
cat("\nCross-tabulation of events in er × pr (complete-case):\n")
print(df_cc |> group_by(er, pr) |> summarise(n = n(), events = sum(event), .groups = "drop") |> as.data.frame())

# 6e. Proportional Hazards (PH) assumption tests (cox.zph)
cat("\nProportional Hazards Assumption Tests (cox.zph):\n")
zph_km   <- cox.zph(fit_primary, transform = "km")
zph_log  <- cox.zph(fit_primary, transform = "log")
zph_rank <- cox.zph(fit_primary, transform = "rank")
print(zph_km)
cat("\nPH check sensitivity (transform = 'log'):\n"); print(zph_log$table)
cat("\nPH check sensitivity (transform = 'rank'):\n"); print(zph_rank$table)

ph_tbl_df <- as.data.frame(zph_km$table) |>
  rownames_to_column("Term") |>
  as_tibble() |>
  mutate(
    chisq = round(chisq, 3),
    df = as.integer(df),
    p_km = fmt_p(p),
    p_log = fmt_p(as.numeric(zph_log$table[, "p"])),
    p_rank = fmt_p(as.numeric(zph_rank$table[, "p"])),
    PH_met_05 = ifelse(p >= 0.05, "Yes (p >= 0.05)", "Potential violation")
  ) |>
  dplyr::select(Term, chisq, df, p_km, p_log, p_rank, PH_met_05)

# Also check PH for Model B (categorical)
zph_B <- cox.zph(fit_B, transform = "km")
cat("\nPH check for Model B (categorical):\n"); print(zph_B$table)

# Remediation check if ANY covariate or global test violates PH at p < 0.05
viol_terms <- rownames(zph_km$table)[zph_km$table[, "p"] < 0.05]
viol_terms <- setdiff(viol_terms, "GLOBAL")
remediation_notes <- "No PH violation detected at alpha = 0.05 in primary model (cox.zph, transform = 'km')."
fit_remediated <- NULL
if (length(viol_terms) > 0) {
  cat("\nPH violation flagged for:", paste(viol_terms, collapse = ", "), "— fitting remediation model(s)!\n")
  remediation_notes <- paste0("PH violation flagged (p < 0.05) for: ", paste(viol_terms, collapse = ", "),
                              ". See stratified/time-split sensitivity models.")
  # Stratified remediation if categorical
  cat_viols <- intersect(viol_terms, c("histgrad", "er", "pr", "pathscat", "ln_yesno"))
  if (length(cat_viols) > 0) {
    rem_rhs <- setdiff(attr(terms(fit_primary), "term.labels"), cat_viols)
    rem_form <- as.formula(paste0("Surv(time, event) ~ ", paste(c(rem_rhs, paste0("strata(", cat_viols, ")")), collapse = " + ")))
    fit_remediated <- coxph(rem_form, data = df_cc)
    cat("\nStratified Cox Remediation:\n")
    print(summary(fit_remediated)$coefficients)
    print(cox.zph(fit_remediated, transform = "km")$table)
  }
}

# Plot Schoenfeld residuals cleanly with ggplot2 (fig10)
zph_y <- as.data.frame(zph_km$y)
zph_x <- zph_km$x
schoen_long <- zph_y |>
  mutate(.time_tr = zph_x) |>
  pivot_longer(-.time_tr, names_to = "term", values_to = "resid") |>
  left_join(
    tibble(term = rownames(zph_km$table)[rownames(zph_km$table) != "GLOBAL"],
           pval = zph_km$table[rownames(zph_km$table) != "GLOBAL", "p"]),
    by = "term"
  ) |>
  mutate(panel_lbl = sprintf("%s (PH p = %s)", term, fmt_p(pval)))

p_schoen <- ggplot(schoen_long, aes(x = .time_tr, y = resid)) +
  geom_point(alpha = 0.45, size = 1.6, color = oi_cols[1]) +
  geom_hline(yintercept = 0, linetype = "dashed", color = "grey45") +
  geom_smooth(method = "loess", se = TRUE, color = oi_cols[2], fill = oi_cols[2], alpha = 0.15, linewidth = 0.9) +
  facet_wrap(~ panel_lbl, scales = "free_y", ncol = 2) +
  labs(
    title = "Scaled Schoenfeld Residuals — Proportional Hazards Assessment",
    subtitle = sprintf("Primary model: %s | Global cox.zph p = %s (KM time transform)",
                       primary_name, fmt_p(zph_km$table["GLOBAL", "p"])),
    x = "Transformed follow-up time (1 − S(t), KM scale)",
    y = "Scaled Schoenfeld residual"
  ) +
  theme_pub(base_size = 10)
save_png(p_schoen, "fig10_schoenfeld_residuals.png", width = 10, height = 8)

# Log-minus-log survival plots for categorical predictors (fig11)
make_lml_plot <- function(data, var, title) {
  sub <- data |> filter(!is.na(.data[[var]]))
  fit <- survfit(as.formula(paste0("Surv(time, event) ~ ", var)), data = sub)
  prefix <- paste0("^", var, "=")
  d <- broom::tidy(fit) |>
    mutate(strata = factor(str_remove(strata, prefix), levels = levels(factor(sub[[var]])))) |>
    filter(estimate > 0, estimate < 1, time > 0) |>
    mutate(log_t = log(time), lml = log(-log(estimate)))
  ggplot(d, aes(x = log_t, y = lml, color = strata)) +
    geom_step(linewidth = 0.85) +
    scale_color_manual(values = oi_cols, name = NULL) +
    labs(title = title, x = "log(Time in months)", y = "log(-log(S(t)))") +
    theme_pub(base_size = 9.5) +
    theme(legend.position = "bottom")
}

p_lml <- (make_lml_plot(df, "pathscat", "A. Tumor Size Category") |
          make_lml_plot(df, "ln_yesno", "B. Lymph Node Involvement")) /
         (make_lml_plot(df, "histgrad", "C. Histologic Grade") |
          make_lml_plot(df, "er", "D. ER Status")) /
         (make_lml_plot(df, "pr", "E. PR Status") |
          make_lml_plot(df, "age_grp", "F. Age Group")) +
  plot_annotation(
    title = "Log–Minus–Log Survival Plots (Visual PH Check)",
    subtitle = "Approximately parallel curves support the proportional hazards assumption; crossings/divergence suggest non-PH",
    theme = theme(plot.title = element_text(face = "bold", size = 13),
                  plot.subtitle = element_text(color = "grey30", size = 9.5))
  )
save_png(p_lml, "fig11_log_minus_log.png", width = 10, height = 11)

# 6f. Other diagnostics: dfbeta, deviance residuals, multicollinearity
dfb <- as.data.frame(residuals(fit_primary, type = "dfbeta"))
names(dfb) <- names(coef(fit_primary))
dfb_long <- dfb |>
  mutate(obs_id = df_cc$id) |>
  pivot_longer(-obs_id, names_to = "coef", values_to = "dfbeta")

dev_df <- tibble(
  obs_id = df_cc$id,
  lp = predict(fit_primary, type = "lp"),
  dev = residuals(fit_primary, type = "deviance"),
  status = df_cc$status_f
)

# Print top 5 largest absolute deviance residuals
cat("\nTop 5 absolute deviance residuals (complete-case):\n")
print(dev_df |> mutate(abs_dev = abs(dev)) |> arrange(desc(abs_dev)) |> slice_head(n = 5) |> as.data.frame())

p_dfb <- ggplot(dfb_long, aes(x = obs_id, y = dfbeta)) +
  geom_point(alpha = 0.4, size = 1.1, color = oi_cols[1]) +
  geom_hline(yintercept = 0, linetype = "dashed", color = "grey45") +
  facet_wrap(~ coef, scales = "free_y", ncol = 2) +
  labs(title = "A. DFBETA Influence Diagnostics", x = "Patient ID", y = "Change in log(HR)") +
  theme_pub(base_size = 9.5)

p_dev <- ggplot(dev_df, aes(x = lp, y = dev, color = status)) +
  geom_point(alpha = 0.55, size = 1.5) +
  geom_hline(yintercept = c(-2.5, 0, 2.5), linetype = c("dotted", "dashed", "dotted"), color = "grey45") +
  scale_color_manual(values = c("Censored" = oi_cols[1], "Died" = oi_cols[2]), name = "Status") +
  labs(title = "B. Deviance Residuals vs. Linear Predictor", x = "Linear predictor (log relative hazard)", y = "Deviance residual") +
  theme_pub(base_size = 9.5)

p_diag <- p_dfb / p_dev +
  plot_layout(heights = c(2.1, 1.1)) +
  plot_annotation(
    title = "Cox PH Model Influence and Outlier Diagnostics",
    subtitle = sprintf("Primary model: %s (n = %d, events = %d)", primary_name, nrow(df_cc), sum(df_cc$event)),
    theme = theme(plot.title = element_text(face = "bold", size = 13),
                  plot.subtitle = element_text(color = "grey30", size = 10))
  )
save_png(p_diag, "fig12_influence_deviance.png", width = 10, height = 9.5)

# Multicollinearity check: generalized VIF via auxiliary R^2 on design matrix (no car pkg)
X_mm <- model.matrix(fit_primary)
vif_vals <- map_dbl(seq_len(ncol(X_mm)), function(j) {
  y_j <- X_mm[, j]
  X_oth <- X_mm[, -j, drop = FALSE]
  r2 <- summary(lm(y_j ~ X_oth))$r.squared
  1 / (1 - r2)
})
vif_df <- tibble(Term = colnames(X_mm), VIF = round(vif_vals, 2))
cat("\nMulticollinearity Check (VIF from model design matrix):\n")
print(as.data.frame(vif_df))

# Final primary model tidy table (broom)
primary_tidy <- broom::tidy(fit_primary, exponentiate = TRUE, conf.int = TRUE)
primary_glance <- broom::glance(fit_primary)
cat("\nFinal Primary Cox Model (broom::tidy):\n")
print(as.data.frame(primary_tidy |> mutate(across(where(is.numeric), ~ round(.x, 4)))))

# Forest plot (fig13)
term_pretty <- c(
  "age"             = "Age (per year)",
  "pathsize"        = "Tumor size (per cm)",
  "lnpos"           = "Positive lymph nodes (per node)",
  "lnpos_log1p"     = "Positive lymph nodes [log(1 + n)]",
  "histgradGrade 2" = "Histologic grade: 2 vs 1",
  "histgradGrade 3" = "Histologic grade: 3 vs 1",
  "erPositive"      = "ER status: Positive vs Negative",
  "prPositive"      = "PR status: Positive vs Negative"
)

forest_df <- primary_tidy |>
  mutate(
    Label = recode(term, !!!term_pretty),
    Label = fct_rev(factor(Label, levels = Label)),
    hr_text = sprintf("%.2f (%.2f–%.2f), p=%s", estimate, conf.low, conf.high, fmt_p(p.value)),
    sig = p.value < 0.05
  )

x_max <- max(forest_df$conf.high, na.rm = TRUE)
p_forest <- ggplot(forest_df, aes(x = estimate, y = Label, color = sig)) +
  geom_vline(xintercept = 1, linetype = "dashed", color = "grey40", linewidth = 0.8) +
  geom_errorbar(aes(xmin = conf.low, xmax = conf.high), width = 0.22, linewidth = 0.85, orientation = "y") +
  geom_point(size = 3.2) +
  geom_text(aes(x = x_max * 1.15, label = hr_text), hjust = 0, size = 3.1, color = "grey15") +
  scale_x_log10(
    breaks = c(0.25, 0.5, 1, 2, 4, 8, 16),
    limits = c(min(0.2, min(forest_df$conf.low) * 0.85), x_max * 4.5)
  ) +
  scale_color_manual(values = c("FALSE" = oi_cols[1], "TRUE" = oi_cols[2]),
                     labels = c("p >= 0.05", "p < 0.05"), name = NULL) +
  labs(
    title = "Forest Plot — Final Multivariable Cox PH Model",
    subtitle = sprintf("%s | n = %d, Events = %d, C-index = %.3f (SE %.3f)",
                       primary_name, primary_glance$n, primary_glance$nevent,
                       primary_glance$concordance, primary_glance$std.error.concordance),
    x = "Adjusted Hazard Ratio (95% CI, log scale)",
    y = NULL
  ) +
  theme_pub(base_size = 10) +
  theme(legend.position = "bottom")
save_png(p_forest, "fig13_cox_forest_plot.png", width = 10, height = 5.4)

# 6g. Side-by-side Sensitivity Comparison Table (Models A, A_log, B, C, D)
tidy_compact <- function(fit, col_name) {
  broom::tidy(fit, exponentiate = TRUE, conf.int = TRUE) |>
    transmute(
      term = str_replace(term, "_unk", ""),
      val = sprintf("%.2f (%.2f–%.2f); p%s", estimate, conf.low, conf.high,
                    ifelse(p.value < 0.001, "<0.001", paste0("=", fmt_p(p.value))))
    ) |>
    rename(!!col_name := val)
}

sens_tbl <- tidy_compact(fit_A, "Model A: CC + lnpos") |>
  full_join(tidy_compact(fit_A_log, "Model A_log: CC + log1p(lnpos)"), by = "term") |>
  full_join(tidy_compact(fit_B, "Model B: CC + categorical"), by = "term") |>
  full_join(tidy_compact(fit_C, "Model C: Unknown-cat + lnpos"), by = "term") |>
  full_join(tidy_compact(fit_D, "Model D: Unknown-cat + cat"), by = "term") |>
  mutate(across(-term, ~ replace_na(.x, "—")))

# Append fit stats rows
fit_stat_row <- tibble(
  term = c("n (patients)", "Events (deaths)", "Model df", "EPV (events/df)", "C-index"),
  `Model A: CC + lnpos` = c(
    as.character(broom::glance(fit_A)$n),
    as.character(broom::glance(fit_A)$nevent),
    as.character(length(coef(fit_A))),
    sprintf("%.2f", broom::glance(fit_A)$nevent / length(coef(fit_A))),
    sprintf("%.3f", broom::glance(fit_A)$concordance)
  ),
  `Model A_log: CC + log1p(lnpos)` = c(
    as.character(broom::glance(fit_A_log)$n),
    as.character(broom::glance(fit_A_log)$nevent),
    as.character(length(coef(fit_A_log))),
    sprintf("%.2f", broom::glance(fit_A_log)$nevent / length(coef(fit_A_log))),
    sprintf("%.3f", broom::glance(fit_A_log)$concordance)
  ),
  `Model B: CC + categorical` = c(
    as.character(broom::glance(fit_B)$n),
    as.character(broom::glance(fit_B)$nevent),
    as.character(length(coef(fit_B))),
    sprintf("%.2f", broom::glance(fit_B)$nevent / length(coef(fit_B))),
    sprintf("%.3f", broom::glance(fit_B)$concordance)
  ),
  `Model C: Unknown-cat + lnpos` = c(
    as.character(broom::glance(fit_C)$n),
    as.character(broom::glance(fit_C)$nevent),
    as.character(length(coef(fit_C))),
    sprintf("%.2f", broom::glance(fit_C)$nevent / length(coef(fit_C))),
    sprintf("%.3f", broom::glance(fit_C)$concordance)
  ),
  `Model D: Unknown-cat + cat` = c(
    as.character(broom::glance(fit_D)$n),
    as.character(broom::glance(fit_D)$nevent),
    as.character(length(coef(fit_D))),
    sprintf("%.2f", broom::glance(fit_D)$nevent / length(coef(fit_D))),
    sprintf("%.3f", broom::glance(fit_D)$concordance)
  )
)
sens_tbl_full <- bind_rows(sens_tbl, fit_stat_row)

# ==============================================================================
# STAGE 7: PRESENT — Build gt Objects & Export CSV / RTF / Word (.docx) Tables
# ==============================================================================
cat("\n=== STAGE 7: PRESENT (TABLES & WORD EXPORTS) ===\n")

# Table 1 gt
gt_tbl1 <- tbl1_desc |>
  as_gt() |>
  tab_options(table.font.size = px(11))

# Table 2 gt
gt_tbl2 <- tbl2_miss_cmp |>
  as_gt() |>
  tab_options(table.font.size = px(11))

# Table 3 gt (KM & Log-rank)
gt_tbl3 <- km_summary_df |>
  gt() |>
  tab_header(
    title = md("**Table 3. Kaplan–Meier Survival Estimates, RMST (60 Months), and Log-Rank Tests**"),
    subtitle = "95% confidence intervals computed on the log–log scale; NR = median not reached"
  ) |>
  tab_options(table.font.size = px(10))

# Table 4 gt (Univariable Cox)
gt_tbl4 <- uni_results |>
  dplyr::select(Predictor, Term, n, Events, `HR (95% CI)`, `p-value`, `C-index`) |>
  gt() |>
  tab_header(
    title = md("**Table 4. Univariable Cox Proportional Hazards Regression**"),
    subtitle = "Includes both continuous and categorical specifications of tumor size and positive lymph nodes"
  ) |>
  tab_options(table.font.size = px(10))

# Table 5 gt (Final Multivariable Cox via gtsummary + glance footnote)
all_tbl5_labels <- list(
  age ~ "Age (years)",
  pathsize ~ "Pathologic tumor size (cm)",
  lnpos ~ "Positive axillary lymph nodes (n)",
  lnpos_log1p ~ "Positive axillary lymph nodes [log(1 + n)]",
  histgrad ~ "Histologic grade",
  er ~ "ER status",
  pr ~ "PR status"
)
model_vars <- attr(terms(fit_primary), "term.labels")
tbl5_labels <- Filter(function(f) as.character(f[[2]]) %in% model_vars, all_tbl5_labels)

tbl5_gtsum <- fit_primary |>
  tbl_regression(
    exponentiate = TRUE,
    label = tbl5_labels,
    pvalue_fun = label_style_pvalue(digits = 3)
  ) |>
  bold_labels() |>
  bold_p(t = 0.05) |>
  modify_caption(sprintf("**Table 5. Final Multivariable Cox PH Model (%s)**", primary_name))

gt_tbl5 <- tbl5_gtsum |>
  as_gt() |>
  tab_source_note(sprintf(
    "n = %d; Events = %d; Model df = %d; EPV = %.2f; Harrell's C-index = %.3f (SE %.3f); LRT chi2 = %.2f (p %s); Wald p %s; Score p %s.",
    primary_glance$n, primary_glance$nevent, length(coef(fit_primary)),
    primary_glance$nevent / length(coef(fit_primary)),
    primary_glance$concordance, primary_glance$std.error.concordance,
    primary_glance$statistic.log, fmt_p(primary_glance$p.value.log),
    fmt_p(primary_glance$p.value.wald), fmt_p(primary_glance$p.value.sc)
  )) |>
  tab_options(table.font.size = px(11))

# Table 6 gt (PH Assumption Results)
gt_tbl6 <- ph_tbl_df |>
  gt() |>
  cols_label(
    Term = "Model Term", chisq = "Chi-square", df = "df",
    p_km = "p (KM)", p_log = "p (log)", p_rank = "p (rank)",
    PH_met_05 = "PH Met (alpha=0.05)?"
  ) |>
  tab_header(
    title = md("**Table 6. Proportional Hazards Assumption Tests (Schoenfeld Residuals)**"),
    subtitle = paste0("Primary model: ", primary_name, " | ", remediation_notes)
  ) |>
  tab_options(table.font.size = px(10))

# Table 7 gt (Sensitivity comparison)
gt_tbl7 <- sens_tbl_full |>
  gt() |>
  cols_label(term = "Term / Metric") |>
  tab_header(
    title = md("**Table 7. Sensitivity Analysis — Comparison Across Missing-Data and Predictor Specifications**"),
    subtitle = "Values shown are adjusted HR (95% CI); p-value"
  ) |>
  tab_options(table.font.size = px(9.5))

# Save CSV backups
write_csv(raw_meta,         file.path(tbl_dir, "audit_raw_metadata.csv"))
write_csv(num_summary,      file.path(tbl_dir, "audit_numeric_outliers.csv"))
write_csv(miss_summary,     file.path(tbl_dir, "Table2a_Missingness_By_Variable.csv"))
write_csv(miss_patterns,    file.path(tbl_dir, "Table2b_Missingness_Patterns.csv"))
write_csv(km_summary_df,    file.path(tbl_dir, "Table3_KM_LogRank_Summary.csv"))
write_csv(uni_results,      file.path(tbl_dir, "Table4_Univariable_Cox.csv"))
write_csv(primary_tidy,     file.path(tbl_dir, "Table5_Final_Multivariable_Cox.csv"))
write_csv(ph_tbl_df,        file.path(tbl_dir, "Table6_PH_Assumption_Tests.csv"))
write_csv(sens_tbl_full,    file.path(tbl_dir, "Table7_Sensitivity_Models.csv"))
write_csv(models_overview,  file.path(tbl_dir, "audit_models_overview.csv"))
write_csv(ff_df,            file.path(tbl_dir, "audit_functional_form.csv"))
write_csv(int_df,           file.path(tbl_dir, "audit_interactions.csv"))
write_csv(vif_df,           file.path(tbl_dir, "audit_vif.csv"))

# Save RTF companion tables via gt::gtsave()
gt::gtsave(gt_tbl1, file.path(tbl_dir, "Table1_Descriptive.rtf"))
gt::gtsave(gt_tbl3, file.path(tbl_dir, "Table3_KM_LogRank.rtf"))
gt::gtsave(gt_tbl5, file.path(tbl_dir, "Table5_Final_Cox.rtf"))

# Export individual Word (.docx) tables + combined All_Tables_Summary.docx
write_gt_docx(gt_tbl1, "Table 1. Baseline Clinicopathologic Characteristics Overall and by Vital Status",
              file.path(tbl_dir, "Table1_Descriptive.docx"), landscape = FALSE)
write_gt_docx(gt_tbl2, "Table 2. Comparison of Complete-Case vs. Incomplete Records",
              file.path(tbl_dir, "Table2_Missing_Comparison.docx"), landscape = FALSE)
write_gt_docx(gt_tbl3, "Table 3. Kaplan-Meier Survival Estimates, RMST (60 Months), and Log-Rank Tests",
              file.path(tbl_dir, "Table3_KM_LogRank.docx"), landscape = TRUE,
              notes = "95% CIs on log-log scale; NR = median survival not reached; RMST truncated at tau = 60 months.")
write_gt_docx(gt_tbl4, "Table 4. Univariable Cox Proportional Hazards Regression",
              file.path(tbl_dir, "Table4_Univariable_Cox.docx"), landscape = FALSE)
write_gt_docx(gt_tbl5, sprintf("Table 5. Final Multivariable Cox PH Model (%s)", primary_name),
              file.path(tbl_dir, "Table5_Final_Cox.docx"), landscape = FALSE)
write_gt_docx(gt_tbl6, "Table 6. Proportional Hazards Assumption Tests (cox.zph)",
              file.path(tbl_dir, "Table6_PH_Assumption.docx"), landscape = FALSE,
              notes = remediation_notes)
write_gt_docx(gt_tbl7, "Table 7. Sensitivity Analysis — Missing-Data and Predictor Specifications",
              file.path(tbl_dir, "Table7_Sensitivity_Models.docx"), landscape = TRUE)

write_gt_docx(
  list(gt_tbl1, gt_tbl2, gt_tbl3, gt_tbl4, gt_tbl5, gt_tbl6, gt_tbl7),
  titles = c(
    "Table 1. Baseline Clinicopathologic Characteristics Overall and by Vital Status",
    "Table 2. Comparison of Complete-Case vs. Incomplete Records",
    "Table 3. Kaplan-Meier Survival Estimates, RMST (60 Months), and Log-Rank Tests",
    "Table 4. Univariable Cox Proportional Hazards Regression",
    sprintf("Table 5. Final Multivariable Cox PH Model (%s)", primary_name),
    "Table 6. Proportional Hazards Assumption Tests (cox.zph)",
    "Table 7. Sensitivity Analysis — Missing-Data and Predictor Specifications"
  ),
  out_docx = file.path(tbl_dir, "All_Tables_Summary.docx"),
  landscape = TRUE
)

# Save R objects for the HTML R Markdown report
results_bundle <- list(
  raw_meta = raw_meta,
  num_summary = num_summary,
  miss_summary = miss_summary,
  miss_patterns = miss_patterns,
  n_total = nrow(df),
  n_events = sum(df$event),
  n_cens = sum(df$event == 0),
  n_dup_id = n_dup_id,
  n_dup_rows = n_dup_rows,
  n_missing_ids = length(missing_ids),
  n_pathscat_0 = n_pathscat_0,
  n_ln_mismatch = nrow(ln_mismatch),
  n_path_mismatch = nrow(path_mismatch),
  rev_med = rev_med,
  km_summary_df = km_summary_df,
  lr_expected_check = lr_expected_check,
  uni_results = uni_results,
  models_overview = models_overview,
  ff_df = ff_df,
  int_df = int_df,
  ph_tbl_df = ph_tbl_df,
  zph_B_tbl = as.data.frame(zph_B$table),
  remediation_notes = remediation_notes,
  primary_name = primary_name,
  primary_tidy = primary_tidy,
  primary_glance = primary_glance,
  vif_df = vif_df,
  sens_tbl_full = sens_tbl_full,
  gt_tbl1 = gt_tbl1,
  gt_tbl2 = gt_tbl2,
  gt_tbl3 = gt_tbl3,
  gt_tbl4 = gt_tbl4,
  gt_tbl5 = gt_tbl5,
  gt_tbl6 = gt_tbl6,
  gt_tbl7 = gt_tbl7
)
saveRDS(results_bundle, file.path(obj_dir, "rreaaapp_results.rds"))

# ==============================================================================
# STAGE 8: PUBLISH — Save sessionInfo()
# ==============================================================================
writeLines(capture.output(sessionInfo()), file.path(proj_root, "outputs", "session_info.txt"))
cat("\n=== PIPELINE COMPLETED SUCCESSFULLY ===\n")
cat("Figures saved:", length(list.files(fig_dir, pattern = "\\.png$")), "\n")
cat("DOCX tables saved:", length(list.files(tbl_dir, pattern = "\\.docx$")), "\n")
cat("CSV tables saved:", length(list.files(tbl_dir, pattern = "\\.csv$")), "\n")
