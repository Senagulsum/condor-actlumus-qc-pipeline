# Import and quality control for Condor ActLumus-style exports.

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(readr)
  library(purrr)
  library(lubridate)
})

read_condor <- function(path, tz = "UTC") {
  read_csv(path, show_col_types = FALSE) |>
    mutate(device = tools::file_path_sans_ext(basename(path)),
           Datetime = dmy_hms(paste(DATE, TIME), tz = tz)) |>
    select(device, Datetime, PIM, TEMPERATURE, LIGHT, MEDI)
}

# Trim to the study window, drop duplicates, put every device on a regular
# 1-minute grid (so gaps become explicit NAs) and flag problems.
clean_condor <- function(raw, window_start, window_end,
                         nonwear_window_min = 60, nonwear_pim = 50, nonwear_temp = 27) {
  raw |>
    filter(Datetime >= window_start, Datetime < window_end) |>
    distinct(device, Datetime, .keep_all = TRUE) |>
    group_by(device) |>
    complete(Datetime = seq(window_start, window_end - 60, by = "1 min")) |>
    arrange(Datetime, .by_group = TRUE) |>
    mutate(
      flag_gap = is.na(PIM),
      flag_negative = !is.na(MEDI) & MEDI < 0,
      MEDI = if_else(flag_negative, 0, MEDI),
      # Non-wear: low movement over a rolling hour AND skin temperature too low
      pim_roll = zoo_rollsum(PIM, nonwear_window_min),
      flag_nonwear = !is.na(pim_roll) & pim_roll < nonwear_pim &
        !is.na(TEMPERATURE) & TEMPERATURE < nonwear_temp,
      MEDI_clean = if_else(flag_gap | flag_nonwear, NA_real_, MEDI)
    ) |>
    ungroup() |>
    select(-pim_roll)
}

# Centred rolling sum without extra dependencies
zoo_rollsum <- function(x, k) {
  x0 <- ifelse(is.na(x), 0, x)
  as.numeric(stats::filter(x0, rep(1, k), sides = 2))
}

qc_summary <- function(raw, clean) {
  dup <- raw |> count(device, Datetime) |> filter(n > 1) |> count(device, name = "duplicate_timestamps")
  clean |>
    group_by(device) |>
    summarise(minutes_expected = n(),
              gap_min = sum(flag_gap),
              nonwear_min = sum(flag_nonwear),
              negative_values_fixed = sum(flag_negative),
              valid_pct = round(100 * mean(!is.na(MEDI_clean)), 1)) |>
    left_join(dup, by = "device") |>
    mutate(duplicate_timestamps = coalesce(duplicate_timestamps, 0L))
}

daily_light_summary <- function(clean, min_valid_hours = 16) {
  clean |>
    mutate(date = as.Date(Datetime)) |>
    group_by(device, date) |>
    summarise(valid_h = round(sum(!is.na(MEDI_clean)) / 60, 1),
              geo_mean_medi = round(10^mean(log10(MEDI_clean + 1), na.rm = TRUE) - 1, 1),
              min_below_1lx = sum(MEDI_clean < 1, na.rm = TRUE),
              min_above_250lx = sum(MEDI_clean >= 250, na.rm = TRUE),
              .groups = "drop") |>
    mutate(day_included = valid_h >= min_valid_hours)
}
