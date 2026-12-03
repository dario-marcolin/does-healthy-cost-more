library(here)
library(arrow)
library(dplyr)
library(tidyr)
library(stringr)
library(lubridate)
library(ggplot2)

prices_raw <- read_parquet(here("data", "raw", "prices.parquet"))



decisions <- tibble(
  step          = character(),
  rule          = character(),
  rows_before   = integer(),
  rows_after    = integer(),
  rows_removed  = integer(),
  possible_bias = character()
)

log_step <- function(before, after, step_id, rule, bias = NA_character_) {
  new_row <- tibble(
    step          = step_id,
    rule          = rule,
    rows_before   = nrow(before),
    rows_after    = nrow(after),
    rows_removed  = nrow(before) - nrow(after),
    possible_bias = bias
  )
  decisions <<- decisions |>
    filter(step != step_id) |>
    bind_rows(new_row)
  invisible(after)
}

# 1a. France and euros
prices_fr <- prices_raw %>%
  filter(location_osm_address_country_code == "FR",
         currency == "EUR")

log_step(prices_raw, prices_fr,
         step_id = "1a",
         rule    = "Keep prices recorded in France (OSM country code FR) and in euros",
         bias    = "Low. Online prices are lost (no OSM location), so only physical shops are covered. About 170 French prices in other currencies (Pacific territories, currency typos) are dropped.")

# 1b. Metropolitan France only
prices_metro <- prices_fr %>%
  filter(is.na(location_osm_address_postcode) |
           !str_starts(location_osm_address_postcode, "9[78]"))

log_step(prices_fr, prices_metro,
         step_id = "1b",
         rule    = "Drop overseas territories (postcodes starting with 97 or 98); Corsica is kept",
         bias    = "Low (about 0.3% of prices). Results describe metropolitan France only; overseas departments have structurally higher food prices and are not represented.")





prices_barcode <- prices_metro %>%
  filter(type == "PRODUCT", !is.na(product_code))

log_step(prices_metro, prices_barcode,
         step_id = "2",
         rule    = "Keep prices of barcoded products (type == PRODUCT); drop prices recorded by category only",
         bias    = "Important. The dropped prices are almost all loose fresh produce (apples, tomatoes, bananas, carrots...). The sample therefore under-represents the healthiest and least processed foods (Nutri-Score A, NOVA 1), which matters for H1 to H3.")



# 3a. Duplicates flagged by Open Prices
prices_noflag <- prices_barcode %>%
  filter(is.na(duplicate_of))

log_step(prices_barcode, prices_noflag,
         step_id = "3a",
         rule    = "Drop prices flagged as duplicates by Open Prices (duplicate_of not missing); the original price is kept",
         bias    = "None expected: the original row of each flagged duplicate is still in the sample.")

# 3b. Same product, shop, date, price and discount status
prices_nodup <- prices_noflag %>%
  arrange(created) %>%
  distinct(product_code, location_id, date, price, price_is_discounted,
           .keep_all = TRUE)

log_step(prices_noflag, prices_nodup,
         step_id = "3b",
         rule    = "Keep one row per product, shop, date, price and discount status (the earliest entered)",
         bias    = "Low. Repeated lines come mostly from loyalty-card imports (the same item bought several times) and from the same price tag recorded twice. Frequently bought products were over-counted; removing the copies reduces their weight.")





prices_disc <- prices_nodup %>%
  mutate(
    price_full = if_else(price_is_discounted, price_without_discount, price)
  )

log_step(prices_nodup, prices_disc,
         step_id = "5",
         rule    = "Keep discounted prices, flagged by price_is_discounted; add price_full (shelf price before discount, missing when not reported). Full prices only are used in the main model, discounted ones in a robustness check",
         bias    = "Low. About 2.5% of prices are discounted. Discounts applied at the checkout (e.g. loyalty cards) may not always be flagged, so some prices marked as full could be lower than the shelf price.")



prices_sane <- prices_disc %>%
  filter(price > 0,
         date <= as_date(created))

log_step(prices_disc, prices_sane,
         step_id = "6",
         rule    = "Drop prices equal to zero or negative, and prices dated after the day they were entered. Very high prices are kept here: they are mostly non-food products (dropped at the merge) and food outliers are checked within category in 04_merge.R",
         bias    = "None expected: a handful of rows that are clearly data-entry errors.")



prices_shops <- prices_sane %>%
  mutate(
    # Brand when available, otherwise the shop name; lower case for matching
    shop_key = str_to_lower(coalesce(location_osm_brand, location_osm_name)),

    shop_type = case_when(
      str_detect(shop_key, "brico") ~ "other",
      str_detect(shop_key, "biocoop|naturalia|bio c. bon|la vie claire|l.eau vive|satoriz|comptoirs de la bio|so\\.bio|sainbio") ~ "organic",
      str_detect(shop_key, "coop|l.éléfàn|elefan|la louve") ~ "cooperative",
      str_detect(shop_key, "\\blidl\\b|\\baldi\\b|\\bnetto\\b|leader price|supeco") ~ "hard_discount",
      str_detect(shop_key, "city|express|contact|franprix|monop.|\\butile\\b|g20|proxi|vival|\\bspar\\b|petit casino|casino shop|cocci|sherpa|my ?auchan|a2pas|sitis") ~ "convenience",
      str_detect(shop_key, "picard|grand frais|paris store|tang fr|bahadourian|mix markt") ~ "specialist",
      str_detect(shop_key, "leclerc|carrefour|intermarch|auchan|super u|hyper u|casino|\\bmatch\\b|\\bcora\\b|colruyt|monoprix|diagonal|\\bbi1\\b") ~ "supermarket",
      location_osm_tag_value == "supermarket" ~ "supermarket",
      location_osm_tag_value == "convenience" ~ "convenience",
      TRUE ~ "other"
    ),

    chain = case_when(
      str_detect(shop_key, "brico") ~ "Other",
      str_detect(shop_key, "leclerc") ~ "E.Leclerc",
      str_detect(shop_key, "carrefour") ~ "Carrefour",
      str_detect(shop_key, "intermarch") ~ "Intermarché",
      str_detect(shop_key, "auchan") ~ "Auchan",
      str_detect(shop_key, "super u|hyper u|u express|\\butile\\b|station u") ~ "Système U",
      str_detect(shop_key, "monoprix|monop.") ~ "Monoprix",
      str_detect(shop_key, "franprix") ~ "Franprix",
      str_detect(shop_key, "casino|vival|\\bspar\\b|sherpa") ~ "Casino group",
      str_detect(shop_key, "\\blidl\\b") ~ "Lidl",
      str_detect(shop_key, "\\baldi\\b") ~ "Aldi",
      str_detect(shop_key, "biocoop") ~ "Biocoop",
      TRUE ~ "Other"
    )
  ) %>%
  select(-shop_key)

log_step(prices_sane, prices_shops,
         step_id = "7",
         rule    = "Classify shops into types (supermarket, convenience, hard discount, organic, cooperative, specialist, other) and normalise the main chains, from the OSM brand, the OSM name and the OSM shop tag. Approximate: hand-made matching rules",
         bias    = "Important for representativeness. Hard discount shops hold only about 1% of prices although they have a much larger share of the French market, and seven cooperative supermarkets alone hold about 6% of prices. Supermarkets and hypermarkets are merged because neither the brand nor the OSM tag reliably tells them apart. TO DO: validate on a random sample of 30-40 shops, add the OSM tag organic:only, report the error rate.")





prices_dated <- prices_shops %>%
  filter(date >= as_date("2024-01-01")) %>%
  mutate(
    year       = year(date),
    year_month = floor_date(date, unit = "month")
  )

log_step(prices_shops, prices_dated,
         step_id = "8",
         rule    = "Keep prices dated from 1 January 2024 (Open Prices started collecting at the end of 2023); create year and year_month for the month fixed effects",
         bias    = "Moderate. Older prices are historical imports (loyalty cards, old receipts) from a handful of contributors and shops, and they are matched to today's product sheets, whose recipe and Nutri-Score may have changed. Dropping them limits the study to 2024-2026; product sheets are still assumed stable within this period. Robustness checks: all dates; 2025-2026 only.")

dir.create(here("data", "processed"), recursive = TRUE, showWarnings = FALSE)

prices_clean <- prices_dated

write_parquet(prices_clean, here("data", "processed", "prices_clean.parquet"))
write.csv(decisions, here("docs", "decisions_log_prices.csv"), row.names = FALSE)

message("Saved ", nrow(prices_clean), " prices and ", nrow(decisions),
        " cleaning steps (", Sys.Date(), ")")
