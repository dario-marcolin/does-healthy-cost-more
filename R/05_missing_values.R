library(here)
library(arrow)
library(dplyr)
library(ggplot2)

source(here("R", "00_functions.R"))

cells <- read_parquet(here("data", "processed", "merged_cells.parquet"))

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

non_food_codes <- open_dataset(here("data", "processed", "prices_clean.parquet")) %>%
  select(product_code, product_source) %>%
  collect() %>%
  filter(product_source %in% c("obf", "opf", "opff")) %>%
  mutate(code = normalise_barcode(product_code)) %>%
  distinct(code)

food <- cells %>%
  filter(!code %in% non_food_codes$code)

log_step(cells, food,
         step_id = "1",
         rule    = "Drop products listed in the sister databases for cosmetics, pet food and other goods",
         bias    = "None expected: outside the scope of the study.")











applicable <- food %>%
  filter(!nutriscore_grade %in% "not-applicable")

log_step(food, applicable,
         step_id = "2",
         rule    = "Drop products where the Nutri-Score does not apply (alcohol, baby food, spices...)",
         bias    = "None for our question, but the results do not cover these products.")

products <- applicable %>%
  distinct(code, .keep_all = TRUE) %>%
  select(code, product_name, category, categories_tags, nutriscore, energy_kcal_100g, sugars_100g,
         saturated_fat_100g, fat_100g, salt_100g, fiber_100g, proteins_100g)

# open_dataset() and not read_parquet(col_select = ): with nested columns such as
# nutriments, col_select can return the wrong columns
nutriments <- open_dataset(here("data", "processed", "products_clean.parquet")) %>%
  select(code, nutriments) %>%
  filter(code %in% products$code) %>%
  collect()

# Each product has a small table with one row per nutrient: read the row we need
get_fruit <- function(x) {
  if (!"fruits-vegetables-legumes" %in% x$name) return(NA_real_)
  as.numeric(x[["100g"]][match("fruits-vegetables-legumes", x$name)])
}
nutriments$fruit_100g <- vapply(nutriments$nutriments, get_fruit, numeric(1))

# TRUE when the product has at least one of the tags
has_tag <- function(tags) {
  vapply(products$categories_tags, function(x) any(tags %in% x), logical(1))
}

products <- products %>%
  mutate(
    water  = has_tag("en:spring-waters") & !has_tag(c("en:flavored-waters", "en:flavoured-waters")),
    drink  = (has_tag(c("en:beverages", "en:beverage-preparations")) &
                !has_tag(c("en:soups", "en:meal-replacement"))) |
      has_tag(c("en:milks", "en:plant-based-milk-alternatives", "en:dairy-drinks")),
    fat_nut = has_tag(c("en:fats", "en:creams", "en:nuts", "en:peanuts", "en:nut-butters",
                        "en:peanut-butters", "en:sunflower-seeds", "en:sesame-seeds", "en:linseeds",
                        "en:pumpkin-seeds", "en:chia-seeds")) & !has_tag("en:chestnuts"),
    cheese = has_tag("en:cheeses") & !has_tag("fr:fromages-blancs"),
    red_meat = has_tag(c("en:beef", "en:pork", "en:lamb-meat", "en:hams", "en:sausages", "en:bacon",
                         "en:prepared-meats")) &
      !has_tag(c("en:poultries", "en:chickens", "en:turkeys", "en:poultry-hams", "en:poultry-sausages")),
    # Products to be mixed with water or milk before eating or drinking
    to_prepare = has_tag(c("en:dried-products-to-be-rehydrated", "en:cocoa-and-chocolate-powders",
                           "en:dessert-mixes", "en:flavoured-syrups", "en:instant-beverages",
                           "en:beverage-preparations"))
  ) %>%
  left_join(select(nutriments, code, fruit_100g), by = "code")

points <- function(value, limits) {
  rowSums(outer(round(value, 3), limits, ">"))
}

scored <- products %>%
  mutate(
    energy_kj = energy_kcal_100g * 4.184,
    fiber     = coalesce(fiber_100g, 0),
    fruit     = coalesce(fruit_100g, 0),
    fat_ratio = if_else(fat_100g > 0, 100 * saturated_fat_100g / fat_100g, 0),

    # Bad points
    p_energy = case_when(
      drink   ~ points(energy_kj, c(30, 90, 150, 210, 240, 270, 300, 330, 360, 390)),
      fat_nut ~ points(saturated_fat_100g * 37, seq(120, 1200, by = 120)),
      TRUE    ~ points(energy_kj, seq(335, 3350, by = 335))
    ),
    p_sugar = case_when(
      drink ~ points(sugars_100g, c(0.5, 2, 3.5, 5, 6, 7, 8, 9, 10, 11)),
      TRUE  ~ points(sugars_100g, c(3.4, 6.8, 10, 14, 17, 20, 24, 27, 31, 34, 37, 41, 44, 48, 51))
    ),
    p_satfat = case_when(
      fat_nut ~ points(fat_ratio, c(10, 16, 22, 28, 34, 40, 46, 52, 58, 64) - 0.001),  # here "equal" counts
      TRUE    ~ points(saturated_fat_100g, 1:10)
    ),
    p_salt = points(salt_100g, round(seq(0.2, 4, by = 0.2), 1)),
    bad    = p_energy + p_sugar + p_satfat + p_salt,

    # Good points
    p_fiber = points(fiber, c(3, 4.1, 5.2, 6.3, 7.4)),
    p_fruit = case_when(
      drink ~ points(fruit, c(40, 40, 60, 60, 80, 80)),
      TRUE  ~ points(fruit, c(40, 60, 80, 80, 80))
    ),
    p_protein = case_when(
      drink ~ points(proteins_100g, c(1.2, 1.5, 1.8, 2.1, 2.4, 2.7, 3)),
      TRUE  ~ points(proteins_100g, c(2.4, 4.8, 7.2, 9.6, 12, 14, 17))
    ),
    p_protein = if_else(red_meat, pmin(p_protein, 2), p_protein),
    # Protein does not count when there are too many bad points
    protein_counts = drink | cheese | bad < if_else(fat_nut, 7, 11),
    p_protein = if_else(protein_counts, p_protein, 0),

    score = bad - p_fiber - p_fruit - p_protein,

    # From the score to the letter
    computed = case_when(
      is.na(score) ~ NA_character_,
      water        ~ "A",
      drink        ~ as.character(cut(score, c(-Inf, 2, 6, 9, Inf), labels = c("B", "C", "D", "E"))),
      fat_nut      ~ as.character(cut(score, c(-Inf, -6, 2, 10, 18, Inf), labels = c("A", "B", "C", "D", "E"))),
      TRUE         ~ as.character(cut(score, c(-Inf, 0, 2, 10, 18, Inf), labels = c("A", "B", "C", "D", "E")))
    )
  )

test <- scored %>%
  filter(!is.na(nutriscore), !is.na(computed), !is.na(category)) %>%
  group_by(category) %>%
  summarise(products = n(), correct_pct = round(100 * mean(computed == nutriscore), 1)) %>%
  arrange(correct_pct)



MIN_CORRECT  <- 90
MIN_PRODUCTS <- 100

good_categories <- test %>%
  filter(correct_pct >= MIN_CORRECT, products >= MIN_PRODUCTS, category != "other") %>%
  pull(category)

new_grades <- scored %>%
  filter(is.na(nutriscore), !is.na(computed),
         category %in% good_categories,
         !to_prepare,
         !(drink & energy_kcal_100g > 100),
         drink | energy_kcal_100g > 0) %>%
  select(code, computed)

imputed <- applicable %>%
  left_join(new_grades, by = "code") %>%
  mutate(
    nutriscore_source = case_when(
      !is.na(nutriscore) ~ "Open Food Facts",
      !is.na(computed)   ~ "computed"
    ),
    nutriscore = factor(coalesce(as.character(nutriscore), computed),
                        levels = c("A", "B", "C", "D", "E"), ordered = TRUE)
  ) %>%
  select(-computed)

log_step(applicable, imputed,
         step_id = "3",
         rule    = paste0("Compute missing Nutri-Scores with the 2023 formula, in the ", length(good_categories),
                          " categories where it finds at least ", MIN_CORRECT, "% of the known grades. Products: ",
                          nrow(new_grades), "; rows: ", sum(imputed$nutriscore_source %in% "computed"),
                          "; rows still missing: ", sum(is.na(imputed$nutriscore))),
         bias    = "Low: few rows, and all flagged in nutriscore_source.")



with_qty <- imputed %>% filter(!is.na(price_kg))
log_step(imputed, with_qty,
         step_id = "4",
         rule    = "Drop rows without a quantity (no price per kg)",
         bias    = "Moderate: see the comparison in section 6.")

with_nutriscore <- with_qty %>% filter(!is.na(nutriscore))
log_step(with_qty, with_nutriscore,
         step_id = "5",
         rule    = "Drop rows without a Nutri-Score",
         bias    = "Moderate: see the comparison in section 6.")

with_nova <- with_nutriscore %>% filter(!is.na(nova))
log_step(with_nutriscore, with_nova,
         step_id = "6",
         rule    = "Drop rows without a NOVA group",
         bias    = "Moderate: see the comparison in section 6.")

analysis <- with_nova %>% filter(!is.na(category), !is.na(private_label))
log_step(with_nova, analysis,
         step_id = "7",
         rule    = "Drop rows without a category or a brand",
         bias    = "Low: few rows.")

comparison <- imputed %>%
  mutate(group = if_else(is.na(price_kg) | is.na(nutriscore) | is.na(nova) |
                           is.na(category) | is.na(private_label), "dropped", "kept")) %>%
  group_by(group) %>%
  summarise(
    rows                 = n(),
    products             = n_distinct(code),
    median_price         = median(price),
    median_price_kg      = round(median(price_kg, na.rm = TRUE), 2),
    private_label_pct    = round(100 * mean(private_label, na.rm = TRUE), 1),
    organic_pct          = round(100 * mean(claim_organic, na.rm = TRUE), 1),
    nutriscore_AB_pct    = round(100 * mean(nutriscore <= "B", na.rm = TRUE), 1),
    nova4_pct            = round(100 * mean(nova == 4, na.rm = TRUE), 1)
  )
comparison



write_parquet(analysis, here("data", "processed", "analysis.parquet"))
write.csv(decisions, here("docs", "decisions_log_missing.csv"), row.names = FALSE)

message("Saved ", nrow(analysis), " rows and ", n_distinct(analysis$code), " products (", Sys.Date(), ")")
