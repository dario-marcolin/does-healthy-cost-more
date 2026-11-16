# =============================================================================
# 01_download.R
# Phase 0: download Open Prices and Open Food Facts, keep a smaller French
# extract of Open Food Facts, and run a first feasibility check.
#
# Input : nothing (downloads from the internet)
# Output: data/raw/prices.parquet            Open Prices, full database
#         data/raw/food.parquet              Open Food Facts, full export (~7 GB)
#         data/processed/off_france.parquet  Open Food Facts, only products sold
#                                            in France or present in Open Prices
#         docs/download_log.csv              date, URL and size of each download
#
# Run time: the Open Food Facts download is about 7 GB, so expect 10 to 60
# minutes depending on the connection. Files already downloaded are not
# downloaded again unless FORCE_DOWNLOAD is set to TRUE.
# =============================================================================

library(here)
library(arrow)
library(DBI)
library(duckdb)

# ---- Settings ---------------------------------------------------------------

FORCE_DOWNLOAD <- FALSE   # TRUE to download again even if the files exist

URL_PRICES <- c(
  "https://prices.openfoodfacts.org/data/prices.parquet",                                   # main source (daily)
  "https://huggingface.co/datasets/openfoodfacts/open-prices/resolve/main/prices.parquet"  # fallback
)
URL_OFF <- "https://huggingface.co/datasets/openfoodfacts/product-database/resolve/main/food.parquet"

PATH_PRICES     <- here("data", "raw", "prices.parquet")
PATH_OFF        <- here("data", "raw", "food.parquet")
PATH_OFF_FRANCE <- here("data", "processed", "off_france.parquet")
PATH_LOG        <- here("docs", "download_log.csv")

dir.create(here("data", "raw"), recursive = TRUE, showWarnings = FALSE)
dir.create(here("data", "processed"), recursive = TRUE, showWarnings = FALSE)

# Large files: R stops downloads after 60 seconds by default
options(timeout = 60 * 60 * 3)

# ---- Helper: download a file and record it in the log -----------------------

download_with_log <- function(urls, destfile, force = FALSE) {
  if (file.exists(destfile) && !force) {
    message("Already downloaded, skipped: ", basename(destfile),
            " (", round(file.size(destfile) / 1e6, 1), " MB, ",
            format(file.mtime(destfile), "%Y-%m-%d"), ")")
    return(invisible(destfile))
  }

  tmp <- paste0(destfile, ".part")   # avoids leaving a broken file if the download stops
  for (url in urls) {
    message("Downloading ", basename(destfile), " from ", url)
    ok <- tryCatch({
      download.file(url, tmp, mode = "wb", method = "libcurl", quiet = FALSE)
      TRUE
    }, error = function(e) {
      message("  Failed: ", conditionMessage(e))
      FALSE
    })

    if (ok && file.exists(tmp) && file.size(tmp) > 0) {
      file.rename(tmp, destfile)
      log_row <- data.frame(
        file          = basename(destfile),
        url           = url,
        downloaded_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
        size_mb       = round(file.size(destfile) / 1e6, 1)
      )
      write.table(log_row, PATH_LOG, sep = ",", row.names = FALSE,
                  col.names = !file.exists(PATH_LOG), append = file.exists(PATH_LOG))
      message("  Done: ", log_row$size_mb, " MB")
      return(invisible(destfile))
    }
  }
  if (file.exists(tmp)) unlink(tmp)
  stop("Could not download ", basename(destfile), " from any of the URLs.")
}

# ---- 1. Open Prices ---------------------------------------------------------

download_with_log(URL_PRICES, PATH_PRICES, force = FORCE_DOWNLOAD)

prices <- read_parquet(PATH_PRICES)
message("Open Prices: ", format(nrow(prices), big.mark = ","), " prices, ",
        ncol(prices), " columns")
print(names(prices))
rm(prices)

# ---- 2. Open Food Facts (full export) ---------------------------------------

download_with_log(URL_OFF, PATH_OFF, force = FORCE_DOWNLOAD)

# ---- 3. Smaller extract of Open Food Facts ----------------------------------
# The full export has millions of products worldwide and does not fit in
# memory. DuckDB reads it from disk and writes only what we need:
#   - products sold in France (countries_tags contains "en:france"), plus
#   - any product whose barcode appears in Open Prices, even if it is not
#     tagged as sold in France (otherwise we would lose matches because of a
#     missing country tag).

con <- dbConnect(duckdb())
dbExecute(con, "SET memory_limit = '4GB'")

off_cols <- dbGetQuery(con, sprintf(
  "DESCRIBE SELECT * FROM read_parquet('%s')", PATH_OFF
))
available <- off_cols$column_name

# Plain columns we want to keep (only those that exist in this export)
wanted <- c("code", "brands", "brands_tags", "categories_tags", "labels_tags",
            "countries_tags", "stores", "quantity", "product_quantity",
            "product_quantity_unit", "nutriscore_grade", "nutriscore_score",
            "nova_group", "nutriments", "data_quality_errors_tags")
missing_cols <- setdiff(wanted, available)
if (length(missing_cols) > 0) {
  warning("Columns not found in the Open Food Facts export: ",
          paste(missing_cols, collapse = ", "))
}
select_cols <- intersect(wanted, available)

# product_name is a list of {lang, text}: keep the main-language name
name_expr <- if ("product_name" %in% available) {
  "list_filter(product_name, x -> x.lang = 'main')[1].text AS product_name"
} else {
  "NULL AS product_name"
}

# nutriments is a list of {name, 100g, ...}: extract the values per 100 g we
# need now; the full list is kept for later checks (fibre, fruits, etc.)
nutrients <- c(energy_kcal_100g   = "energy-kcal",
               proteins_100g      = "proteins",
               fat_100g           = "fat",
               saturated_fat_100g = "saturated-fat",
               carbohydrates_100g = "carbohydrates",
               sugars_100g        = "sugars",
               fiber_100g         = "fiber",
               salt_100g          = "salt")
nutrient_exprs <- if ("nutriments" %in% available) {
  sprintf("list_filter(nutriments, x -> x.name = '%s')[1]['100g'] AS %s",
          nutrients, names(nutrients))
} else character(0)

query <- sprintf("
  COPY (
    SELECT
      %s
    FROM read_parquet('%s')
    WHERE list_contains(countries_tags, 'en:france')
       OR code IN (
         SELECT DISTINCT CAST(product_code AS VARCHAR)
         FROM read_parquet('%s')
         WHERE product_code IS NOT NULL
       )
  ) TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD)",
  paste(c(select_cols, name_expr, nutrient_exprs,
          "list_contains(countries_tags, 'en:france') AS sold_in_france"),
        collapse = ",\n      "),
  PATH_OFF, PATH_PRICES, PATH_OFF_FRANCE
)

message("Writing the French extract of Open Food Facts (this takes a few minutes)...")
dbExecute(con, query)

# ---- 4. First feasibility check ---------------------------------------------
# Quick counts to see whether the project is viable (go/no-go thresholds in
# section 6 of the roadmap). Open Prices has no country column, so here we
# count all euro prices; the France-only filter and the check on usable
# quantities are done during cleaning (02 to 04).

check <- dbGetQuery(con, sprintf("
  WITH p AS (
    SELECT CAST(product_code AS VARCHAR) AS code, currency, location_osm_id
    FROM read_parquet('%s')
  ),
  o AS (SELECT code, nutriscore_grade, nova_group FROM read_parquet('%s'))
  SELECT
    COUNT(*)                                                    AS prices_total,
    COUNT(*) FILTER (WHERE p.currency = 'EUR')                  AS prices_eur,
    COUNT(*) FILTER (WHERE p.currency = 'EUR' AND p.code IS NOT NULL) AS prices_eur_with_barcode,
    COUNT(o.code) FILTER (WHERE p.currency = 'EUR')             AS prices_eur_matched,
    COUNT(o.code) FILTER (WHERE p.currency = 'EUR'
      AND o.nutriscore_grade IN ('a', 'b', 'c', 'd', 'e'))      AS matched_with_nutriscore,
    COUNT(o.code) FILTER (WHERE p.currency = 'EUR'
      AND o.nova_group IS NOT NULL)                             AS matched_with_nova,
    COUNT(DISTINCT p.location_osm_id) FILTER (WHERE p.currency = 'EUR') AS shops_eur
  FROM p LEFT JOIN o USING (code)",
  PATH_PRICES, PATH_OFF_FRANCE
))

dbDisconnect(con, shutdown = TRUE)

message("\nFirst feasibility check (euro prices, all euro countries for now):")
print(t(check))

message("\nOpen Food Facts extract: ",
        round(file.size(PATH_OFF_FRANCE) / 1e6, 1), " MB saved in data/processed/")
message("The full export (data/raw/food.parquet) can be deleted to free space; ",
        "run this script again to rebuild it.")
