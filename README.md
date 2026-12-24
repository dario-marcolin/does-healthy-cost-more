# Does eating healthy cost more?

We test whether healthier food products cost more in France, and show that the answer depends on how price is measured: per kilogram, per 100 kcal or per gram of protein.

Real shop prices from **Open Prices** are joined to product sheets from **Open Food Facts** through the product barcode, then related to nutritional quality (Nutri-Score) and degree of processing (NOVA), comparing products only within the same category and shop.

Final project for the course *Use of Data Science: Challenges and Limits*, Aix-Marseille Université (2026/2027).

**Authors:** Dario Marcolin, Hamza Boukhatem

---

## Requirements

| Tool | Version | Notes |
| --- | --- | --- |
| R | **4.5.x** (the project was set up with 4.5.1) | Check with `R.version.string` |
| RStudio | Any recent version | Used to open the `.Rproj` file |
| Git | Any recent version | Built into RStudio's Git pane |
| Disk space | About 10 GB free | The Open Food Facts export is large |

All R packages are managed by [`renv`](https://rstudio.github.io/renv/): you do not need to install them by hand.

## Getting started

### 1. Clone the repository

In RStudio: **File → New Project → Version Control → Git**, then paste:

```
https://github.com/dario-marcolin/does-healthy-cost-more.git
```

If you have an SSH key set up on GitHub you can use `git@github.com:dario-marcolin/does-healthy-cost-more.git` instead.

RStudio opens the project automatically. Always work from the project (`does-healthy-cost-more.Rproj`), never with `setwd()`.

### 2. Install the packages

When the project opens, `renv` activates itself through the `.Rprofile` file (and installs itself if it is missing). Then run in the console:

```r
renv::restore()
```

Answer `Y` when asked. This installs the exact package versions listed in `renv.lock`. The first run takes a few minutes.

To check that everything is in order:

```r
renv::status()
```

It should report *No issues found*.

### 3. Download the data

The data are **not** stored in the repository because they are too large for GitHub. Rebuild them by running the download script:

```r
source(here::here("R", "01_download.R"))
```

Raw files are saved in `data/raw/`, cleaned files in `data/processed/`. Both folders are ignored by Git.

### 4. Run the analysis

Run the scripts in `R/` **in numerical order**. Each script reads the output of the previous one, so the whole project can be rebuilt from scratch:

| Script | Phase | What it does |
| --- | --- | --- |
| `00_functions.R` | | Helper functions used by the other scripts |
| `01_download.R` | 0 | Downloads Open Prices and Open Food Facts |
| `02_clean_prices.R` | 1A | Cleans the prices |
| `02b_recover_products.R` | 1B | Recovers products missing from the first Open Food Facts export |
| `03_clean_products.R` | 1B | Cleans the product sheets |
| `04_merge.R` | 1C, 1D | Joins prices and products, builds the outcomes, handles missing data |
| `05_eda.R` | 2 | Univariate and bivariate analysis |
| `06_models.R` | 3 | Main regressions, interactions, robustness checks |
| `07_ml_shap.R` | 3 | Gradient boosting with SHAP (optional) |
| `08_clustering.R` | 3 | Clustering |

Figures and tables are saved in `outputs/`. The report (`report/report.Rmd`) reads them from there.

## Repository structure

```
does-healthy-cost-more/
├── does-healthy-cost-more.Rproj   # RStudio project
├── renv.lock                      # exact package versions
├── .Rprofile, renv/               # renv setup (do not edit by hand)
├── data/
│   ├── raw/                       # original downloads, never edited (not on GitHub)
│   └── processed/                 # cleaned data in Parquet (not on GitHub)
├── R/                             # numbered analysis scripts
├── outputs/
│   ├── figures/                   # saved charts
│   └── tables/                    # saved model tables
├── docs/
│   ├── decisions_log.md           # every cleaning decision and its possible bias
│   └── references/                # course brief, papers
├── report/                        # R Markdown report
├── presentation/                  # slides, one-pager, recording
└── app/                           # Shiny app (optional)
```

## Team workflow

**Every time you start working**

```bash
git pull
```

If `renv.lock` changed in the pull, run `renv::restore()` before anything else.

**When you finish**

```bash
git add .
git commit -m "Short description of what you changed"
git push
```

**When you need a new package**

```r
install.packages("package_name")
renv::snapshot()
```

Then commit and push the updated `renv.lock`, and tell the others to run `renv::restore()`.

**Rules**

- Never edit files in `data/raw/` by hand: every change goes through a script.
- Use `here::here()` for file paths, never absolute paths like `/Users/...`.
- Every cleaning choice goes in `docs/decisions_log.md`, with the number of rows affected and the possible bias.
- Agree on who works on which script to avoid merge conflicts.

## Troubleshooting

| Problem | Solution |
| --- | --- |
| `renv::restore()` fails on one package | Check that your R version is 4.5.x; then try `renv::install("package_name")` and run `renv::restore()` again |
| Packages "disappear" after opening the project | Normal: the project uses its own library. Run `renv::restore()` |
| `git push` is rejected | Someone pushed before you: run `git pull`, fix any conflict, then push again |
| R crashes when reading Open Food Facts | Never load the full export: use `arrow::open_dataset()` or `duckdb` and select only the needed columns |

## Data sources

- [Open Prices](https://data.gouv.fr/en/datasets/open-prices): crowdsourced shop prices (Open Database License)
- [Open Food Facts](https://world.openfoodfacts.org/data): crowdsourced product information (Open Database License)

The download date of the raw files is recorded by `01_download.R`, since both databases are updated daily.
