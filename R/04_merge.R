library(here)
library(arrow)
library(dplyr)

source(here("R", "00_functions.R"))

prices   <- read_parquet(here("data", "processed", "prices_clean.parquet"))
products <- read_parquet(here("data", "processed", "products_clean.parquet"))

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

prices_small <- prices %>%
  mutate(code = normalise_barcode(product_code)) %>%
  select(price_id = id, code, price, price_full, price_is_discounted, date, year, year_month,
         location_id, shop_type, chain, city = location_osm_address_city, proof_type)

products_small <- products %>%
  select(code, product_name, category, qty, qty_unit,
         nutriscore, nutriscore_grade, nutriscore_score, nova, private_label, starts_with("claim_"),
         energy_kcal_100g, proteins_100g, fat_100g, saturated_fat_100g, carbohydrates_100g,
         sugars_100g, fiber_100g, salt_100g, categories_tags, off_source)

merged <- prices_small %>%
  inner_join(products_small, by = "code", relationship = "many-to-one", na_matches = "never")

log_step(prices_small, merged,
         step_id = "1",
         rule    = paste0("Join prices and products by barcode; drop prices without a product sheet. Match rate: ",
                          round(100 * nrow(merged) / nrow(prices_small), 1), "%"),
         bias    = "Low after the recovery of missing products (02b). Most prices still unmatched are non-food or have no known source.")



food <- merged %>%
  filter(is.na(category) | category != "non_food")

log_step(merged, food,
         step_id = "2",
         rule    = "Drop products of the category non_food (cosmetics, household products)",
         bias    = "None expected: outside the scope of the study. Products without a category are kept here.")

protein_categories <- c("milk", "yogurt", "cheese", "dairy_desserts", "plant_milk", "eggs", "meat",
                        "cured_meats", "fish_seafood", "legumes", "meat_alternatives")

MIN_KCAL    <- 20
MIN_PROTEIN <- 3

outcomes <- food %>%
  mutate(
    price_kg      = 1000 * price / qty,
    price_100kcal = if_else(energy_kcal_100g >= MIN_KCAL,
                            100 * price / (qty / 100 * energy_kcal_100g), NA_real_),
    price_g_protein = if_else(category %in% protein_categories & proteins_100g >= MIN_PROTEIN,
                              price / (qty / 100 * proteins_100g), NA_real_)
  )

log_step(food, outcomes,
         step_id = "3",
         rule    = paste0("Compute the three outcomes; missing when the rule does not apply. Price per kg: ",
                          sum(!is.na(outcomes$price_kg)), "; per 100 kcal: ", sum(!is.na(outcomes$price_100kcal)),
                          "; per g of protein: ", sum(!is.na(outcomes$price_g_protein))),
         bias    = "Each outcome has its own sample. Low-calorie products are absent from the second and most plant products from the third.")



flagged <- outcomes %>%
  group_by(category) %>%
  mutate(outlier = price_kg < quantile(price_kg, 0.01, na.rm = TRUE) |
           price_kg > quantile(price_kg, 0.99, na.rm = TRUE)) %>%
  ungroup()

log_step(outcomes, flagged,
         step_id = "4",
         rule    = paste0("Flag prices per kg below the 1st or above the 99th percentile of their category: ",
                          sum(flagged$outlier, na.rm = TRUE), " prices"),
         bias    = "None at this stage: prices are flagged, not dropped.")



merged_prices <- flagged %>%
  mutate(
    log_price_kg        = log(price_kg),
    log_price_100kcal   = log(price_100kcal),
    log_price_g_protein = log(price_g_protein)
  )

merged_cells <- merged_prices %>%
  filter(!price_is_discounted) %>%
  group_by(code, location_id, year_month) %>%
  mutate(
    n_prices = n(),
    across(c(price, price_kg, price_100kcal, price_g_protein), median),
    outlier  = any(outlier)
  ) %>%
  slice_head(n = 1) %>%
  ungroup() %>%
  mutate(
    log_price_kg        = log(price_kg),
    log_price_100kcal   = log(price_100kcal),
    log_price_g_protein = log(price_g_protein)
  ) %>%
  select(-price_id, -price_full, -price_is_discounted, -date, -proof_type)

log_step(merged_prices, merged_cells,
         step_id = "5",
         rule    = paste0("Keep full prices only (", sum(merged_prices$price_is_discounted),
                          " discounted prices left out), then one row per product, shop and month with the median price"),
         bias    = "Low. Promotions are not covered by the main analysis; both choices are tested in the robustness checks.")

write_parquet(merged_prices, here("data", "processed", "merged_prices.parquet"))
write_parquet(merged_cells, here("data", "processed", "merged_cells.parquet"))
write.csv(decisions, here("docs", "decisions_log_merge.csv"), row.names = FALSE)

message("Saved ", nrow(merged_prices), " prices and ", nrow(merged_cells),
        " product-shop-month rows (", Sys.Date(), ")")
