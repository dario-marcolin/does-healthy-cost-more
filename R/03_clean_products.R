library(here)
library(arrow)
library(dplyr)
library(stringr)

products_raw <- read_parquet(here("data", "processed", "off_france.parquet"))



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

products_unique <- products_raw %>%
  filter(!is.na(code), code != "") %>%
  mutate(completeness = (!is.na(product_quantity)) + (!is.na(nutriscore_grade)) +
           (!is.na(nova_group)) + (!is.na(energy_kcal_100g)) + (!is.na(proteins_100g))) %>%
  arrange(desc(completeness)) %>%
  distinct(code, .keep_all = TRUE) %>%
  select(-completeness)

log_step(products_raw, products_unique,
         step_id = "1",
         rule    = "Drop sheets without a barcode; keep the most complete sheet per barcode",
         bias    = "None expected: very few barcodes are repeated.")



# The whole text must match, so unusual formats stay missing instead of being guessed
pattern <- "^(?:(\\d+)\\s*[x×*]\\s*)?(\\d+(?:[.,]\\d+)?)\\s*(kg|g|ml|cl|l)(?:\\s*e)?$"

parts <- str_match(str_squish(str_to_lower(products_unique$quantity)), pattern)

to_base <- c(g = 1, kg = 1000, ml = 1, cl = 10, l = 1000)

products_qty <- products_unique %>%
  mutate(
    qty_text = coalesce(as.numeric(parts[, 2]), 1) *
      as.numeric(str_replace(parts[, 3], ",", ".")) *
      unname(to_base[parts[, 4]]),
    qty_off  = suppressWarnings(as.numeric(product_quantity)),
    qty      = if_else(!is.na(qty_off) & qty_off > 0, qty_off, qty_text),
    qty      = if_else(qty > 0 & qty <= 30000, qty, NA_real_),
    qty_unit = case_when(
      is.na(qty) ~ NA_character_,
      product_quantity_unit %in% c("g", "ml") ~ product_quantity_unit,
      parts[, 4] %in% c("g", "kg") ~ "g",
      parts[, 4] %in% c("ml", "cl", "l") ~ "ml"
    )
  ) %>%
  select(-qty_text, -qty_off)

log_step(products_unique, products_qty,
         step_id = "2",
         rule    = paste0("Quantity in g or ml from product_quantity, else parsed from the text. Still missing: ",
                          sum(is.na(products_qty$qty))),
         bias    = "Unreadable quantities may be more frequent for small brands and multipacks.")

grams <- c("proteins_100g", "fat_100g", "saturated_fat_100g", "carbohydrates_100g",
           "sugars_100g", "fiber_100g", "salt_100g")

products_nutr <- products_qty %>%
  mutate(
    across(all_of(grams), ~ if_else(.x >= 0 & .x <= 100, .x, NA_real_)),
    energy_kcal_100g = if_else(energy_kcal_100g >= 0 & energy_kcal_100g <= 900,
                               energy_kcal_100g, NA_real_),
    bad_fat   = coalesce(saturated_fat_100g > fat_100g + 0.1, FALSE),
    bad_sugar = coalesce(sugars_100g > carbohydrates_100g + 0.1, FALSE),
    bad_sum   = coalesce(proteins_100g + fat_100g + carbohydrates_100g > 105, FALSE),
    energy_est = 4 * proteins_100g + 4 * carbohydrates_100g + 9 * fat_100g +
      2 * coalesce(fiber_100g, 0),
    alcohol = vapply(categories_tags, function(x) "en:alcoholic-beverages" %in% x, logical(1)),
    bad_energy = !alcohol &
      coalesce(abs(energy_kcal_100g - energy_est) > pmax(50, 0.3 * energy_est), FALSE),
    saturated_fat_100g = if_else(bad_fat | bad_sum, NA_real_, saturated_fat_100g),
    fat_100g           = if_else(bad_fat | bad_sum, NA_real_, fat_100g),
    sugars_100g        = if_else(bad_sugar | bad_sum, NA_real_, sugars_100g),
    carbohydrates_100g = if_else(bad_sugar | bad_sum, NA_real_, carbohydrates_100g),
    proteins_100g      = if_else(bad_sum, NA_real_, proteins_100g),
    energy_kcal_100g   = if_else(bad_energy, NA_real_, energy_kcal_100g)
  )

log_step(products_qty, products_nutr,
         step_id = "3",
         rule    = paste0("Implausible nutrients set to missing. Sheets with saturated fat > fat: ",
                          sum(products_nutr$bad_fat), "; sugars > carbohydrates: ", sum(products_nutr$bad_sugar),
                          "; macronutrients > 105 g: ", sum(products_nutr$bad_sum),
                          "; inconsistent energy: ", sum(products_nutr$bad_energy)),
         bias    = "Low. The energy rule can reject correct values for products rich in polyols.")

products_nutr <- products_nutr %>%
  select(-starts_with("bad_"), -energy_est, -alcohol)



has_label <- function(tags) {
  vapply(products_nutr$labels_tags, function(x) any(tags %in% x), logical(1))
}

products_coded <- products_nutr %>%
  mutate(
    nutriscore = factor(toupper(nutriscore_grade), levels = c("A", "B", "C", "D", "E"), ordered = TRUE),
    nova       = factor(nova_group, levels = 1:4),
    claim_organic      = has_label(c("en:organic", "en:eu-organic", "fr:ab-agriculture-biologique")),
    claim_high_protein = has_label(c("en:high-proteins", "en:high-protein")),
    claim_no_added_sugar = has_label(c("en:no-added-sugar", "en:no-added-sugars")),
    claim_light        = has_label(c("en:light", "fr:allege"))
  )

log_step(products_nutr, products_coded,
         step_id = "4",
         rule    = paste0("Recode Nutri-Score, NOVA and claims. Missing Nutri-Score: ",
                          sum(is.na(products_coded$nutriscore)), "; missing NOVA: ", sum(is.na(products_coded$nova))),
         bias    = "Moderate. A claim absent from the sheet is coded FALSE, so claims are under-counted.")

products_cat <- products_coded %>%
  mutate(category = vapply(categories_tags, function(x) as.character(x)[2], character(1)))

log_step(products_coded, products_cat,
         step_id = "5",
         rule    = paste0("Category = second level of the category tree. Missing: ", sum(is.na(products_cat$category))),
         bias    = "Moderate. The tree is filled in by volunteers, so levels are not fully consistent.")





retailer_brands <- c(
  "carrefour", "carrefour-bio", "marque-repere", "eco", "bio-village", "u", "u-bio",
  "auchan", "auchan-bio", "leader-price", "casino", "monoprix", "monoprix-bio", "franprix",
  "paturages", "chabrior", "monique-ranou", "top-budget", "milbona", "freeway", "picard"
)

products_pl <- products_cat %>%
  mutate(private_label = vapply(brands_tags, function(x) {
    if (length(x) == 0) return(NA)
    any(str_remove(x, "^[a-z]{2}:") %in% retailer_brands)
  }, logical(1)))

log_step(products_cat, products_pl,
         step_id = "6",
         rule    = paste0("Flag private labels from a list of retailer brands. Private label: ",
                          sum(products_pl$private_label, na.rm = TRUE), "; no brand: ", sum(is.na(products_pl$private_label))),
         bias    = "Retailer brands absent from the list are counted as national brands. TO DO: check the most frequent brands.")

products_clean <- products_pl

write_parquet(products_clean, here("data", "processed", "products_clean.parquet"))
write.csv(decisions, here("docs", "decisions_log_products.csv"), row.names = FALSE)

message("Saved ", nrow(products_clean), " products and ", nrow(decisions),
        " cleaning steps (", Sys.Date(), ")")
