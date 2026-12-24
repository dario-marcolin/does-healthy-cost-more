library(here)
library(DBI)
library(duckdb)

source(here("R", "00_functions.R"))

FORCE_DOWNLOAD <- FALSE   # TRUE to download the CSV again even if it exists

URL_CSV <- "https://static.openfoodfacts.org/data/en.openfoodfacts.org.products.csv.gz"

PATH_CSV          <- here("data", "raw", "off_products.csv.gz")
PATH_PRICES       <- here("data", "raw", "prices.parquet")
PATH_PRICES_CLEAN <- here("data", "processed", "prices_clean.parquet")
PATH_EXTRACT      <- here("data", "processed", "off_france.parquet")
PATH_COMPLETE     <- here("data", "processed", "off_complete.parquet")
PATH_LOG          <- here("docs", "download_log.csv")

options(timeout = 60 * 60 * 3)

if (!file.exists(PATH_CSV) || FORCE_DOWNLOAD) {
  tmp <- paste0(PATH_CSV, ".part")   # avoids leaving a broken file if the download stops
  download.file(URL_CSV, tmp, mode = "wb", method = "libcurl")
  file.rename(tmp, PATH_CSV)

  log_row <- data.frame(
    file          = basename(PATH_CSV),
    url           = URL_CSV,
    downloaded_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
    size_mb       = round(file.size(PATH_CSV) / 1e6, 1)
  )
  write.table(log_row, PATH_LOG, sep = ",", row.names = FALSE,
              col.names = !file.exists(PATH_LOG), append = file.exists(PATH_LOG))
} else {
  message("Already downloaded, skipped: ", basename(PATH_CSV))
}

con <- dbConnect(duckdb(shared_home = FALSE))
invisible(dbExecute(con, "SET memory_limit = '4GB'"))
invisible(dbExecute(con, "SET preserve_insertion_order = false"))   # uses less memory

# Extract already built by 01_download.R. CHR(0) is an invalid character found in
# one product name: it stops R when the file is read, so it is removed here.
# A view reads the file when needed, instead of keeping it all in memory.
invisible(dbExecute(con, sprintf("
  CREATE TEMP VIEW extract AS
  SELECT * REPLACE (%s AS code, REPLACE(product_name, CHR(0), '') AS product_name),
         code AS code_original,
         'parquet' AS off_source
  FROM read_parquet('%s')", barcode_sql("code"), PATH_EXTRACT)))

# Every barcode with a price that is not in the extract
invisible(dbExecute(con, sprintf("
  CREATE TEMP TABLE missing_codes AS
  SELECT DISTINCT code
  FROM (SELECT %s AS code FROM read_parquet('%s'))
  WHERE code IS NOT NULL
    AND code NOT IN (SELECT code FROM extract WHERE code IS NOT NULL)",
  barcode_sql("product_code"), PATH_PRICES)))



nutrients <- c(energy_kcal_100g   = "energy-kcal_100g",
               proteins_100g      = "proteins_100g",
               fat_100g           = "fat_100g",
               saturated_fat_100g = "saturated-fat_100g",
               carbohydrates_100g = "carbohydrates_100g",
               sugars_100g        = "sugars_100g",
               fiber_100g         = "fiber_100g",
               salt_100g          = "salt_100g")
nutrient_exprs <- sprintf('TRY_CAST("%s" AS FLOAT) AS %s', nutrients, names(nutrients))

tags <- c("brands_tags", "categories_tags", "labels_tags", "countries_tags",
          "data_quality_errors_tags")
tag_exprs <- sprintf("STRING_SPLIT(NULLIF(%1$s, ''), ',') AS %1$s", tags)

invisible(dbExecute(con, sprintf("
  CREATE TEMP TABLE recovered AS
  WITH csv AS (
    SELECT *, %s AS code_norm
    FROM read_csv('%s', delim = '\t', quote = '', escape = '', header = TRUE,
                  all_varchar = TRUE, null_padding = TRUE, strict_mode = FALSE,
                  ignore_errors = TRUE, buffer_size = 8000000)
  )
  SELECT code_norm AS code,
         code AS code_original,
         brands, stores, quantity, product_quantity, nutriscore_grade,
         TRY_CAST(nutriscore_score AS INTEGER) AS nutriscore_score,
         TRY_CAST(nova_group AS INTEGER) AS nova_group,
         REPLACE(product_name, CHR(0), '') AS product_name,
         %s,
         %s,
         COALESCE(LIST_CONTAINS(STRING_SPLIT(countries_tags, ','), 'en:france'), FALSE) AS sold_in_france,
         'csv' AS off_source
  FROM csv
  WHERE code_norm IN (SELECT code FROM missing_codes)",
  barcode_sql("code"), PATH_CSV,
  paste(tag_exprs, collapse = ",\n         "),
  paste(nutrient_exprs, collapse = ",\n         "))))



invisible(dbExecute(con, sprintf("
  COPY (SELECT * FROM extract UNION ALL BY NAME SELECT * FROM recovered)
  TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD)", PATH_COMPLETE)))

invisible(dbExecute(con, sprintf("
  CREATE TEMP TABLE prices AS
  SELECT product_code, %s AS code, price, shop_type, product_source,
         product_unique_scans_n, product_nova_group, product_nutriscore_grade
  FROM read_parquet('%s')", barcode_sql("product_code"), PATH_PRICES_CLEAN)))

complete_sql <- "BOOL_OR(nutriscore_grade IN ('a', 'b', 'c', 'd', 'e')
  AND nova_group IS NOT NULL AND TRY_CAST(product_quantity AS DOUBLE) > 0
  AND energy_kcal_100g IS NOT NULL AND proteins_100g IS NOT NULL)"

count_matches <- function(stage, price_key, sheet_key, tables) {
  sheets <- paste(sprintf(
    "SELECT %s AS k, nutriscore_grade, nova_group, product_quantity,
            energy_kcal_100g, proteins_100g FROM %s", sheet_key, tables),
    collapse = " UNION ALL ")
  dbGetQuery(con, sprintf("
    WITH s AS (SELECT k, COALESCE(%s, FALSE) AS complete FROM (%s) GROUP BY k)
    SELECT '%s' AS stage,
           COUNT(*) AS prices,
           COUNT(s.k) AS prices_matched,
           ROUND(100.0 * COUNT(s.k) / COUNT(*), 1) AS matched_pct,
           COUNT(DISTINCT s.k) AS products_matched,
           COUNT(*) FILTER (WHERE s.complete) AS prices_complete,
           COUNT(DISTINCT s.k) FILTER (WHERE s.complete) AS products_complete
    FROM prices p LEFT JOIN s ON p.%s = s.k",
    complete_sql, sheets, stage, price_key))
}

recovery <- rbind(
  count_matches("0. Original barcodes", "product_code", "code_original", "extract"),
  count_matches("1. Normalised barcodes", "code", "code", "extract"),
  count_matches("2. Normalised barcodes and CSV export", "code", "code",
                c("extract", "recovered"))
)
recovery

write.csv(recovery, here("docs", "product_recovery.csv"), row.names = FALSE)

bias <- dbGetQuery(con, "
  WITH a AS (
    SELECT *,
      CASE WHEN product_code IN (SELECT code_original FROM extract) THEN '1. Matched from the start'
           WHEN code IN (SELECT code FROM extract)   THEN '2. Recovered by barcode format'
           WHEN code IN (SELECT code FROM recovered) THEN '3. Recovered from the CSV'
           ELSE '4. Still missing' END AS status
    FROM prices
  )
  SELECT status, COALESCE(product_source, 'unknown') AS product_source,
         COUNT(*) AS prices, COUNT(DISTINCT code) AS products,
         MEDIAN(price) AS median_price,
         MEDIAN(product_unique_scans_n) AS median_scans,
         ROUND(100 * AVG((product_nutriscore_grade IN ('a','b','c','d','e'))::INT), 1) AS nutriscore_known_pct,
         ROUND(100.0 * COUNT(*) FILTER (WHERE product_nova_group = 4) /
               NULLIF(COUNT(product_nova_group), 0), 1) AS nova4_pct
  FROM a GROUP BY ALL ORDER BY status, prices DESC")
bias

write.csv(bias, here("docs", "product_recovery_bias.csv"), row.names = FALSE)

dbDisconnect(con, shutdown = TRUE)

message("Matched prices: ", recovery$matched_pct[1], "% -> ", recovery$matched_pct[3], "%")
