# Synthetic Condor ActLumus-style light/activity logger exports (one file per
# device) with the problems real exports tend to have: duplicated rows, a
# clock gap, negative sensor values, a non-wear stretch and recording outside
# the study window. Nothing comes from a real recording.

suppressPackageStartupMessages({
  library(dplyr)
  library(purrr)
  library(readr)
})

simulate_condor_device <- function(device, start = as.POSIXct("2025-03-10 09:00:00", tz = "UTC"),
                                   days = 5, seed = 1) {
  set.seed(seed)
  t <- start + seq(0, days * 86400 - 60, by = 60)
  h <- as.numeric(format(t, "%H")) + as.numeric(format(t, "%M")) / 60
  awake <- h >= 7.5 & h < 23.5

  log_lux <- ifelse(awake, 2.2 + 1.3 * (h > 11 & h < 15) * rbinom(length(t), 1, 0.25), -1) +
    rnorm(length(t), 0, 0.25)
  lux <- pmax(0, 10^log_lux)
  pim <- ifelse(awake, rgamma(length(t), 4, 0.02), rgamma(length(t), 1, 0.05))
  temp <- ifelse(awake, 31.5, 33.5) + rnorm(length(t), 0, 0.4)

  # Non-wear: device left on a table for 2-6 h on a random day
  nw_start <- start + sample(1:3, 1) * 86400 + sample(0:8, 1) * 3600
  nw <- which(t >= nw_start & t < nw_start + sample(2:6, 1) * 3600)
  pim[nw] <- rpois(length(nw), 0.3)
  temp[nw] <- 22 + rnorm(length(nw), 0, 0.2)

  out <- tibble(Datetime = t, PIM = round(pim), TEMPERATURE = round(temp, 2),
                LIGHT = round(lux, 2), MEDI = round(lux * runif(length(t), 0.75, 0.95), 2))

  # Sensor glitches: small negative values
  g <- sample(nrow(out), 15)
  out$MEDI[g] <- -runif(15, 0.01, 0.5)
  # Clock gap (device paused 20-60 min)
  gap_at <- sample(1500:6000, 1)
  out <- out[-(gap_at:(gap_at + sample(20:60, 1))), ]
  # Duplicated rows from overlapping downloads
  out <- bind_rows(out, out[sample(nrow(out), sample(10:40, 1)), ]) |> arrange(Datetime)

  # Export format: separate DATE/TIME columns, dd/mm/yyyy like the device software
  out |>
    transmute(DATE = format(Datetime, "%d/%m/%Y"), TIME = format(Datetime, "%H:%M:%S"),
              PIM, TEMPERATURE, LIGHT, MEDI)
}

if (sys.nframe() == 0) {
  dir.create("data/condor", recursive = TRUE, showWarnings = FALSE)
  walk(1:3, \(i) write_csv(simulate_condor_device(i, seed = i),
                           sprintf("data/condor/device_%02d.csv", i)))
  message("Simulated Condor files written to data/condor/")
}
