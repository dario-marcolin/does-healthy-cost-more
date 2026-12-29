# How to resume the work

For Hamza. Last update: 29 December 2026.

**Where we are:** the data are clean and explored. The next step is the models (Phase 3). You do **not** need to run the old scripts again.

## 1. Get the latest code

Your branch `clean-products` is already in `main`, and it was deleted on GitHub.

First check that you have no unsaved work:

``` bash
git status
```

If it lists modified files, put them aside with `git stash`. Then:

``` bash
git switch main
git pull
git switch -c models
```

You now have everything, on a new branch called `models`.

*Optional:* your last commit is signed "unknown". This fixes the next ones:

``` bash
git config user.name "Hamza Boukhatem"
```

## 2. Install the packages

Open `does-healthy-cost-more.Rproj` in RStudio and run in the console:

``` r
renv::restore()
```

## 3. Get the data

The data are not on GitHub. You find them in Google Drive. Copy them into `data/processed/`:

| File                     | What it is                              |
|--------------------------|-----------------------------------------|
| **`analysis.parquet`**   | **The final dataset. Start from here.** |
| `merged_cells.parquet`   | Before removing the missing values      |
| `merged_prices.parquet`  | One row per price, discounts included   |
| `prices_clean.parquet`   | Cleaned prices                          |
| `products_clean.parquet` | Cleaned products                        |

**Do not run `01_download.R`.** It downloads more than 7 GB, and the online data change every day, so your numbers would be different from ours.

## 4. Check that it works

``` r
library(here)
library(arrow)
library(dplyr)

analysis <- read_parquet(here("data", "processed", "analysis.parquet"))

nrow(analysis)              # 114691
n_distinct(analysis$code)   # 37318
```

If you see these two numbers, you are ready.

## 5. What changed since your script

Your script `03_clean_products` is still the base of Phase 1B. We changed four things:

| Change | Why |
|----|----|
| More products recovered, in a new script (`02b`) | Half of the prices had no product. Now 94% have one |
| Our own list of 50 categories | The old ones mixed different foods |
| Longer list of retailer brands | "Carrefour" with a capital letter was not recognised |
| "Light" claim corrected | It was always FALSE |

Then we did:

| Phase | What                       | Read                         |
|-------|----------------------------|------------------------------|
| 1C    | Joined prices and products | `docs/2026-12-29-Phase1C.md` |
| 1D    | Treated the missing values | `docs/2026-12-29-Phase1D.md` |
| 2     | Charts and first results   | `docs/2026-12-29-Phase2.md`  |

To see the charts, open `R/explore/06_eda.html` in your browser.

**The main result so far:** products with Nutri-Score A are cheaper than E per kg, but more expensive per 100 kcal.

## 6. What to do next

Create `R/notebooks/07_models.Rmd`. The formulas are in `ROADMAP.md`, section 9.

1.  Remove eggs and supplements: too few products.
2.  Run the main regression (M1) three times: price per kg, per 100 kcal, per g of protein.
3.  Test Nutri-Score and NOVA alone, then together.
4.  Split the price difference between A and E (see below).
5.  Check that the results do not change with other choices (M3).
6.  Clustering (M5), in a separate notebook.

### The idea to develop

"Healthy food costs more per calorie" is already known. Our original question is: **how much of the difference comes from calories, processing and brand?**

Start from a simple model with only the Nutri-Score, then add one thing at a time and watch how the difference between A and E changes:

| Step | Add to the model                                             |
|------|--------------------------------------------------------------|
| 1    | Category, shop and month                                     |
| 2    | Private label                                                |
| 3    | NOVA                                                         |
| 4    | Calories: `log(energy_kcal_100g)`, in the price per kg model |

A first quick test, **to be verified**:

| Comparison, all else equal              |              Per kg | Per 100 kcal |
|-----------------------------------------|--------------------:|-------------:|
| Nutri-Score E instead of A              |                +48% |         -41% |
| Private label instead of national brand |                -33% |         -31% |
| NOVA 4 instead of NOVA 1                | no clear difference |         +25% |

-   With the same calories, E still costs about 27% more than A per kg.
-   A private label saves money with both prices. A less healthy product saves money only per calorie.
-   NOVA 4 is more expensive per calorie, the opposite of our hypothesis H3. Check this carefully.

After the models: report, slides and recording. **Everything is due on 31 January 2027.**

## Good to know

-   One row of `analysis.parquet` is one product, in one shop, in one month. The same product appears many times: this is normal.
-   `price_g_protein` is often empty: we compute it only for 11 protein-rich categories.
-   Write the cleaning choices and results of each phase in a short dev log in `docs/`.
