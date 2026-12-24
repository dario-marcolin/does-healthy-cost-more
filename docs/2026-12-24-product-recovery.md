# Dev log

## 2026-12-24 · Recovering missing products (before Phase 1B)

**Files:** `R/notebooks/02b_recover_products.Rmd` (source), `R/02b_recover_products.R` (generated with `knitr::purl()`), `R/00_functions.R` (barcode rule), `data/processed/off_complete.parquet`, `docs/product_recovery.csv`, `docs/product_recovery_bias.csv`.

### Problem

Only 45.2% of the cleaned prices found their product in the Open Food Facts extract. The cause is not non-food products, as first assumed in `feasibility_note.md`: 88,322 of the unmatched prices have a sheet on Open Food Facts, but it is missing from the Parquet export published on Hugging Face (downloaded on 19 November 2026).

The loss was not random. Among prices coming from Open Food Facts:

|                                          | Matched | Missing |
|------------------------------------------|--------:|--------:|
| Median number of scans (popularity)      |       4 |      45 |
| Median price                             |  3.05 € |  2.63 € |
| NOVA 4, among products with a NOVA group |   55.0% |   61.5% |
| Nutri-Score known                        |   74.6% |   92.4% |

Without a correction, the sample would have excluded many of the most common products (e.g. Nutella), which are cheaper and more often ultra-processed.

### Solution and result

1.  Barcodes written in one format (13 digits) in every source.
2.  Products still missing looked up in the official CSV export of Open Food Facts (24 December 2026).

| Step | Prices matched | Share of 183,284 | Products | Prices with a complete sheet |
|----|---:|---:|---:|---:|
| 0\. Original barcodes | 82,855 | 45.2% | 43,029 | 46,685 |
| 1\. Barcodes in one format | 82,854 | 45.2% | 43,028 | 46,684 |
| 2\. With the CSV export | 171,583 | 93.6% | 64,210 | 123,363 |

"Complete" = Nutri-Score, NOVA, quantity, energy and protein all present in the raw sheet, before the cleaning of Phase 1B. The final number will be lower.

-   **Barcode format:** no price recovered. The rule is kept as a safeguard; the one price lost has the invalid barcode `00000000`.
-   **Check:** for the products recovered from the CSV, the values agree with the copy stored in Open Prices for 98.0% of Nutri-Scores, 99.8% of NOVA groups and 99.6% of quantities (98.7%, 99.8% and 99.8% for the products matched from the start).

### Limits to report

-   **11,701 prices (6.4%) still have no product.** For 9,469 of them Open Prices gives no source; 1,825 are listed in the sister databases for non-food products (cosmetics, pet food, other goods); only 406 come from Open Food Facts.
-   **Two dates for the product sheets.** Sheets come from the export of 19 November 2026 or, when missing there, from the one of 24 December 2026. The column `off_source` tells them apart, so results can be checked on each group.
-   **Unit of quantity missing for CSV products.** The CSV has no `product_quantity_unit`: Phase 1B must read g or ml from the text in `quantity`.

### Next steps

1.  `03_clean_products.R` must read `off_complete.parquet` instead of `off_france.parquet`.
2.  `04_merge.R` must apply `normalise_barcode()` to `product_code` before the join.
