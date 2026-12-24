# Feasibility note (Phase 0)

**Project:** Does eating healthy cost more? It depends on how you measure it **Authors:** Dario Marcolin, Hamza **Date of the check:** 19 November 2026 **Script:** `R/01_download.R`, section 4

## Decision: GO

The data comfortably support the project. Every go/no-go threshold that can be computed at this stage is exceeded by a wide margin; the one left (categories) is very likely to be met and will be checked during cleaning.

## Data

| Source | File | Downloaded | Size | Content |
|----|----|----|----|----|
| Open Prices | `data/raw/prices.parquet` | 19 Nov 2026, 08:37 | 82 MB | 345,410 prices, 78 columns, all countries |
| Open Food Facts | `data/raw/food.parquet` | 19 Nov 2026, 08:44 | 7.7 GB | Full worldwide food export |
| Open Food Facts, filtered | `data/processed/food_filtered.parquet` | built from the file above | 114 MB | Products sold in France, plus any product whose barcode appears in Open Prices; only the columns we need, with nutrients per 100 g extracted |

Both files were downloaded from the official Open Food Facts repositories on Hugging Face. The former Open Prices link (`prices.openfoodfacts.org/data/prices.parquet`) returned *404 Not Found*. Download details are in `docs/download_log.csv`.

## How the check was done

1.  Keep prices recorded in France (`location_osm_address_country_code = "FR"`) and in euros.
2.  Keep prices with a non-empty barcode.
3.  Look up each barcode in the filtered Open Food Facts file (left join on the barcode).
4.  Among matched prices, count those with each piece of information needed for the analysis.

"Readable quantity" here means a positive number in `product_quantity`, the weight or volume that Open Food Facts already computes in grams or millilitres. Full parsing of formats such as "6 x 125 g" is left to Phase 1, so this count is a lower bound.

## Results

| Step | Prices | Share of previous step |
|----|---:|---:|
| All prices in Open Prices (all countries) | 345,410 |  |
| Recorded in France, in euros | 221,113 | 64.0% |
| With a barcode | 212,747 | 96.2% |
| Barcode found in Open Food Facts | 95,859 | **45.1%** (match rate) |
| With all usable information | **54,026** | 56.4% |

Detail of the matched prices (95,859):

| Information available         |     Prices | Share of matched |
|-------------------------------|-----------:|-----------------:|
| Nutri-Score (A to E)          |     68,732 |            71.7% |
| NOVA group                    |     68,604 |            71.6% |
| Readable quantity             |     79,673 |            83.1% |
| Energy (kcal per 100 g)       |     80,370 |            83.8% |
| Protein (g per 100 g)         |     79,874 |            83.3% |
| **All of the above together** | **54,026** |        **56.4%** |

Other counts: **45,707** distinct products matched, recorded in **2,474** distinct shops in France.

## Go/no-go criteria

| Criterion | Minimum | Result | Status |
|----|---:|---:|----|
| French prices matched to a product sheet | 5,000 | 95,859 | Met (about 19 times the threshold) |
| Of which with Nutri-Score and a usable quantity | 3,000 | 54,026 (with all information) | Met (about 18 times the threshold) |
| Product categories with at least 100 products | 8 | not computed yet | Pending, very likely met given 45,707 products |
| Distinct shops | 50 | 2,474 | Met |

## Points to investigate in Phase 1

1.  **Low match rate (45.1%).** More than half of the French prices with a barcode do not find their product. Possible causes, each with a different treatment:
    -   non-food products (cosmetics, cleaning products, pet food), which are absent from the food export: a legitimate exclusion to document;
    -   barcode format problems (lost leading zeros, 8 vs 13 digits): an error to correct before the join;
    -   bulk imports from a single shop (`proof_type`) carrying codes unknown to Open Food Facts: a possible source of concentration bias.
    **Update, 24 December 2026:** the main cause was another one: the Parquet export was incomplete. With the official CSV export the match rate rises to 93.6%. See `2026-12-24-product-recovery.md`.
2.  **Category criterion.** To be computed once the category tree is simplified (Phase 1, step B5).
3.  **Concentration of shops.** Check how much of the sample comes from the few largest contributing shops.
4.  **Consistency between sources.** Open Prices already carries some product information copied from Open Food Facts (`product_nutriscore_grade`, `product_nova_group`, `product_categories_tags`...). Comparing it with our filtered file is a free consistency check.

## Useful findings for the cleaning phase

Open Prices is richer than its public description (78 columns instead of about 25). Columns not anticipated in the roadmap that will help the cleaning:

| Column | Use |
|----|----|
| `location_osm_address_country_code` | Direct filter on France, no approximation needed |
| `type` | Separates prices of barcoded products from prices of raw categories (loose produce) |
| `duplicate_of` | Duplicates already flagged by Open Prices |
| `proof_type` | Origin of the price (price tag, receipt, shop import): possible source of bias |
| `location_type` | Physical shops vs online |
| `discount_type`, `price_without_discount` | Better handling of promotions |
| `receipt_quantity` | Number of units on a receipt line |
