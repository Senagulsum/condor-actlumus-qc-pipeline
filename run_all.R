# Regenerate the simulated Condor exports and render the HTML report.
# Run from the repository root: Rscript run_all.R

source("data-raw/simulate_condor.R")
dir.create("data/condor", recursive = TRUE, showWarnings = FALSE)
purrr::walk(1:3, \(i) readr::write_csv(simulate_condor_device(i, seed = i),
                                       sprintf("data/condor/device_%02d.csv", i)))

rmarkdown::render("analysis/report.Rmd", output_file = "index.html",
                  output_dir = "docs", knit_root_dir = getwd(), quiet = TRUE)
message("Report written to docs/index.html")
