# ==============================================================================
# Render reports/breast_cancer_survival_report.Rmd -> .html (NO Pandoc needed)
# Uses strictly already-installed packages: knitr + markdown
# Note: Also works directly with rmarkdown::render() inside RStudio if preferred.
# ==============================================================================

library(knitr)
library(markdown)

proj_root <- getwd()
rmd_path  <- file.path(proj_root, "reports", "breast_cancer_survival_report.Rmd")
html_path <- file.path(proj_root, "reports", "breast_cancer_survival_report.html")
stopifnot(file.exists(rmd_path))

md_tmp <- tempfile(fileext = ".md")
old_wd <- setwd(file.path(proj_root, "reports"))
on.exit(setwd(old_wd), add = TRUE)

knitr::knit(input = rmd_path, output = md_tmp, quiet = TRUE)

# Read YAML title/author/date and strip YAML before markdown::mark
md_lines <- readLines(md_tmp, warn = FALSE, encoding = "UTF-8")
if (length(md_lines) > 0 && trimws(md_lines[1]) == "---") {
  end_yaml <- which(trimws(md_lines[-1]) == "---")[1] + 1
  md_body <- paste(md_lines[(end_yaml + 1):length(md_lines)], collapse = "\n")
} else {
  md_body <- paste(md_lines, collapse = "\n")
}

html_raw <- markdown::mark(
  text = md_body,
  format = "html",
  options = list(toc = TRUE, number_sections = TRUE, standalone = FALSE)
)

full_html <- paste0(
  '<!DOCTYPE html>\n<html lang="en">\n<head>\n',
  '<meta charset="utf-8" />\n',
  '<meta name="viewport" content="width=device-width, initial-scale=1.0" />\n',
  '<title>Breast Cancer Survival Analysis — RREAAAPP Report</title>\n',
  '<style>\n',
  '  body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, sans-serif; color: #1e293b; max-width: 1120px; margin: 0 auto; padding: 28px 36px 60px 36px; line-height: 1.55; background: #fafbfd; }\n',
  '  .report-header { background: linear-gradient(135deg, #0f3b66 0%, #0072B2 100%); color: #fff; padding: 26px 32px; border-radius: 8px; margin-bottom: 24px; }\n',
  '  .report-header h1 { color: #fff; border: none; margin: 0 0 8px 0; padding: 0; font-size: 1.85em; }\n',
  '  .report-header p { margin: 2px 0; color: #e2efff; font-size: 0.96em; }\n',
  '  h1, h2, h3 { color: #0f3b66; margin-top: 1.6em; }\n',
  '  h1 { border-bottom: 2px solid #0072B2; padding-bottom: 6px; font-size: 1.45em; }\n',
  '  h2 { font-size: 1.18em; }\n',
  '  table { border-collapse: collapse; width: 100%; margin: 14px 0; font-size: 0.9em; background: #fff; box-shadow: 0 1px 2px rgba(0,0,0,0.04); }\n',
  '  th, td { border: 1px solid #d5dce4; padding: 6px 9px; text-align: left; vertical-align: top; }\n',
  '  th { background: #eef4f9; font-weight: 600; color: #0f3b66; }\n',
  '  tr:nth-child(even) td { background: #f8fafc; }\n',
  '  blockquote { border-left: 4px solid #D55E00; background: #fff8f2; padding: 10px 16px; margin: 14px 0; border-radius: 0 4px 4px 0; }\n',
  '  code { background: #eef2f6; padding: 1px 5px; border-radius: 3px; font-size: 0.9em; }\n',
  '  pre { background: #1e293b; color: #e2e8f0; padding: 12px 16px; border-radius: 6px; overflow-x: auto; font-size: 0.84em; line-height: 1.45; }\n',
  '  pre code { background: none; color: inherit; padding: 0; }\n',
  '  #TOC { background: #fff; border: 1px solid #d5dce4; border-radius: 6px; padding: 12px 22px; margin: 18px 0 24px 0; font-size: 0.93em; }\n',
  '  #TOC ul { margin: 4px 0; padding-left: 20px; }\n',
  '  #TOC a { color: #0072B2; text-decoration: none; }\n',
  '  #TOC a:hover { text-decoration: underline; }\n',
  '  hr { border: none; border-top: 1px solid #e2e8f0; margin: 26px 0; }\n',
  '  .gt_table { width: 100% !important; }\n',
  '  @media print { body { max-width: 100%; background: #fff; } .report-header { background: #0f3b66 !important; -webkit-print-color-adjust: exact; } }\n',
  '</style>\n</head>\n<body>\n',
  '<div class="report-header">\n',
  '  <h1>Breast Cancer Survival Analysis — RREAAAPP Report</h1>\n',
  '  <p>Dataset: Breast_cancer_survival_AAA.sav (n = 1,207; 72 deaths) &nbsp;|&nbsp; R 4.6.1 &nbsp;|&nbsp; Date: 2026-12-19</p>\n',
  '  <p>Framework: Reason &middot; Read &middot; Explore &middot; Assume &middot; Analyse &middot; Assess &middot; Present &middot; Publish</p>\n',
  '</div>\n',
  html_raw,
  '\n</body>\n</html>\n'
)

writeLines(enc2utf8(full_html), html_path, useBytes = TRUE)
cat(sprintf("RENDERED HTML: %s (%d bytes, %.2f MB)\n",
            html_path, file.info(html_path)$size, file.info(html_path)$size / 1024^2))
