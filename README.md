# condor-actlumus-qc-pipeline

R / R Markdown workflow for importing, cleaning, quality-controlling and reporting data from **Condor ActLumus**-style wrist light loggers (melanopic EDI, lux, activity, temperature).

**[View the rendered HTML report](https://Senagulsum.github.io/condor-actlumus-qc-pipeline/)** · [source](analysis/report.Rmd)

> **Data notice:** every file in `data/` is **simulated** by [`R/simulate_condor.R`](R/simulate_condor.R). No real recordings, participant identifiers or study files are included.

## What it does (`R/condor_qc.R`)

| Problem in real exports | How the pipeline handles it |
|---|---|
| Separate `DATE` (dd/mm/yyyy) and `TIME` columns | Parsed into one UTC `Datetime` with `lubridate` |
| Recording before/after the study window | Trimmed to the study window |
| Duplicated rows from overlapping downloads | De-duplicated and counted |
| Clock gaps | Regular 1-minute grid, so gaps are explicit `NA`s |
| Negative mEDI from sensor noise | Set to 0 and counted |
| Logger taken off the wrist | Non-wear flag: rolling 60-min activity sum below threshold **and** temperature < 27 °C |
| Partial days | Daily summaries with a minimum valid-hours rule |

The report shows a per-device QC table, the device-day with the most non-wear, daily light summaries (geometric-mean mEDI, minutes below 1 lx and above 250 lx), and the cleaned light traces.

## Reproduce

```r
install.packages(c("dplyr", "tidyr", "purrr", "readr", "lubridate", "ggplot2",
                   "rmarkdown", "knitr"))
```

```bash
Rscript run_all.R
```

This regenerates `data/` and writes `docs/index.html`. Tested with R 4.6.1.

## Related

- [wearable-light-sleep-analytics](https://github.com/Senagulsum/wearable-light-sleep-analytics): what to do with cleaned light data (daily features, mixed models against sleep)
- [mam-sensor-dreem-html](https://github.com/Senagulsum/mam-sensor-dreem-html): MaM Sense EMG processing

## Notes

- The import mirrors the column layout of ActLumus exports. Check it against your own device software version before reusing it.
- Thresholds (non-wear, valid hours) are function arguments. Tune them for your protocol.
- Not affiliated with Condor Instruments.

## License

MIT, see [LICENSE](LICENSE).
