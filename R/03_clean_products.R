library(here)
library(arrow)
library(dplyr)
library(stringr)
library(stringi)

source(here("R", "00_functions.R"))

prices_codes <- read_parquet(here("data", "raw", "prices.parquet"), col_select = "product_code")
prices_codes <- unique(normalise_barcode(prices_codes$product_code))
prices_codes <- prices_codes[!is.na(prices_codes)]

products_file <- open_dataset(here("data", "processed", "off_complete.parquet"))

products_raw <- products_file %>%
  filter(code %in% prices_codes) %>%
  collect()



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

log_step(products_file, products_raw,
         step_id = "0",
         rule    = "Keep only the product sheets with a price in Open Prices",
         bias    = "None: products without a price cannot be analysed.")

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



# The whole text must match, so unusual formats stay missing instead of being guessed.
# [0-9] and not \\d: \\d also accepts digits of other alphabets, which R cannot convert
pattern <- "^(?:([0-9]+)\\s*[x×*]\\s*)?([0-9]+(?:[.,][0-9]+)?)\\s*(kg|g|ml|cl|l)(?:\\s*e)?$"

qty_clean <- str_squish(str_to_lower(products_unique$quantity))
parts     <- str_match(qty_clean, pattern)

# Unit only: first unit written after a number, anywhere in the text
unit_text <- str_match(
  qty_clean,
  "[0-9]\\s*(kg|grammes?|grams?|gr|g|ml|cl|litres?|liters?|l)(?![a-zà-ÿ])"
)[, 2]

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
      str_detect(unit_text, "^(kg|g)") ~ "g",
      str_detect(unit_text, "^(ml|cl|l)") ~ "ml"
    )
  ) %>%
  select(-qty_text, -qty_off)

log_step(products_unique, products_qty,
         step_id = "2",
         rule    = paste0("Quantity in g or ml from product_quantity, else parsed from the text. Still missing: ",
                          sum(is.na(products_qty$qty)), "; quantity without a unit: ",
                          sum(!is.na(products_qty$qty) & is.na(products_qty$qty_unit))),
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
    claim_light        = has_label(c("en:low-fat", "en:reduced-fat", "en:no-fat", "en:low-or-no-fat",
                                       "en:low-sugar", "en:reduced-sugar", "en:no-sugar"))
  )

log_step(products_nutr, products_coded,
         step_id = "4",
         rule    = paste0("Recode Nutri-Score, NOVA and claims. Missing Nutri-Score: ",
                          sum(is.na(products_coded$nutriscore)), "; missing NOVA: ", sum(is.na(products_coded$nova))),
         bias    = "Moderate. A claim absent from the sheet is coded FALSE, so claims are under-counted.")

category_rules <- list(
  non_food            = c("non-food-products", "open-beauty-facts", "incorrect-product-type",
                          "home-garden", "household-supplies"),
  supplements         = "dietary-supplements",
  baby_food           = c("baby-foods", "baby-milks"),
  alcohol             = "alcoholic-beverages",
  # Drinks
  plant_milk          = c("plant-based-milk-alternatives", "nut-based-drinks", "cereal-based-drinks"),
  juices              = "juices-and-nectars",
  syrups              = "syrups",
  water               = "waters",
  soft_drinks         = c("sodas", "soft-drinks", "carbonated-drinks", "energy-drinks", "iced-teas",
                          "sweetened-beverages", "artificially-sweetened-beverages"),
  coffee_tea          = c("coffees", "teas", "herbal-teas", "hot-beverages"),
  # Prepared food
  pizzas_quiches      = "pizzas-pies-and-quiches",
  sandwiches          = "sandwiches",
  soups               = "soups",
  meat_alternatives   = "meat-alternatives",
  ready_meals         = "meals",
  # Dairy and eggs
  ice_cream           = c("ice-creams-and-sorbets", "frozen-desserts"),
  cheese              = "cheeses",
  yogurt              = c("yogurts", "fermented-dairy-desserts", "fromages-blancs-petit-suisses-and-skyr",
                          "non-dairy-yogurts"),
  dairy_desserts      = c("dairy-desserts", "creamy-puddings", "non-dairy-desserts"),
  cream_butter        = c("creams", "plant-based-creams", "butters", "dairy-spreads", "milkfat"),
  milk                = "milks",
  eggs                = "eggs",
  # Sweet food
  breakfast_cereals   = "breakfast-cereals",
  cereal_bars         = "cereal-bars",
  chocolate_spreads   = c("chocolate-spreads", "hazelnut-spreads"),
  nut_butters         = c("nut-butters", "legume-butters", "oilseed-purees"),
  jams                = c("jams", "fruit-preserves"),
  honey               = "honeys",
  pastries_cakes      = c("viennoiseries", "sweet-pastries-and-pies", "cakes", "pastries"),
  biscuits            = "biscuits",
  chocolate           = c("chocolates", "chocolate-candies"),
  candy               = "confectioneries",
  compotes            = "compotes",
  sugar               = c("sugars", "sweeteners"),
  # Savoury food
  salty_snacks        = c("crisps", "salty-snacks", "crackers-appetizers"),
  bread               = c("breads", "toasts"),
  nuts_dried_fruit    = c("nuts", "dried-fruits"),
  fish_seafood        = "seafood",
  cured_meats         = c("prepared-meats", "foies-gras"),
  meat                = c("meats", "meat-preparations"),
  herbs_spices        = c("herbs-and-spices", "spices", "salts", "broths"),
  sauces_condiments   = c("sauces", "condiments", "vinegars", "dips", "salted-spreads"),
  oils_fats           = "fats",
  pasta               = c("pastas", "noodles"),
  rice                = "rices",
  flour_grains        = c("flours", "cereal-flours", "cereal-semolinas", "cereal-grains", "raw-doughs"),
  legumes             = "legumes",
  potatoes            = "potatoes-and-their-products",
  vegetables          = c("vegetables-based-foods", "olives", "mushrooms"),
  fruit               = "fruits"
)

rule_tag  <- paste0("en:", unlist(category_rules, use.names = FALSE))
rule_rank <- rep(seq_along(category_rules), lengths(category_rules))

# One row per product and tag; the lowest rank is the first rule that matches
tag_rank   <- rule_rank[match(unlist(products_coded$categories_tags), rule_tag)]
tag_row    <- rep(seq_len(nrow(products_coded)), lengths(products_coded$categories_tags))
matches    <- order(tag_row, tag_rank, na.last = NA)
first_rule <- matches[!duplicated(tag_row[matches])]

category <- rep(NA_character_, nrow(products_coded))
category[lengths(products_coded$categories_tags) > 0] <- "other"
category[tag_row[first_rule]] <- names(category_rules)[tag_rank[first_rule]]

products_cat <- products_coded %>%
  mutate(category = category)

log_step(products_coded, products_cat,
         step_id = "5",
         rule    = paste0("Category = first match in our own ordered list of ", length(category_rules),
                          " categories, from the Open Food Facts tags. No tags: ",
                          sum(is.na(products_cat$category)), "; tags but no match (other): ",
                          sum(products_cat$category == "other", na.rm = TRUE)),
         bias    = "Moderate. The list and its order are our choice, and the tags are filled in by volunteers. Non-food products are flagged here and dropped in 04_merge.R.")





retailer_brands <- c(
  # Carrefour
  "carrefour", "carrefour-bio", "carrefour-france", "groupe-carrefour", "carrefour-classic",
  "carrefour-extra", "carrefour-sensation", "carrefour-discount", "carrefour-original",
  "carrefour-selection", "carrefour-le-marche", "cmi-carrefour-marchandises-internationales",
  "reflets-de-france", "simpl", "produits-blancs",
  # E.Leclerc ("co" is what remains of "€co+")
  "leclerc", "e-leclerc", "scamark-filiale-e-leclerc", "marque-repere", "eco", "eco-plus", "co",
  "bio-village", "nos-regions-ont-du-talent", "notre-jardin", "les-croises", "delisse",
  "p-tit-deli", "turini", "cote-table", "rustica", "tokapi", "epi-d-or", "tradilege",
  "saint-azay", "peche-ocean", "douceur-du-verger", "tables-du-monde", "jafaden", "ferial",
  "menu-fraicheur", "trium", "plantation", "tablette-d-or", "equador", "pom-lisse",
  "cote-snack", "ronde-des-mers", "nat-vie", "comptoir-du-grain", "tablier-blanc", "eskiss",
  # Système U
  "u", "u-bio", "u-saveurs", "u-de-nos-regions", "prix-mini",
  # Intermarché and Netto
  "intermarche", "les-mousquetaires", "selection-des-mousquetaires", "selection-intermarche",
  "netto", "saint-eloi", "chabrior", "paturages", "monique-ranou", "bouton-d-or", "paquito",
  "ivoria", "adelie", "top-budget", "itineraire-des-saveurs", "itineraire-de-nos-regions",
  "fiorini", "odyssee", "cigalou", "regain", "les-creations", "planteur-des-tropiques", "volae",
  # Auchan
  "auchan", "auchan-bio", "auchan-gourmet", "auchan-production", "groupe-auchan", "pouce",
  # Casino group, Monoprix, Franprix, Leader Price
  "casino", "casino-bio", "monoprix", "monoprix-bio", "monoprix-gourmet", "franprix", "leader-price",
  # Lidl and Aldi
  "lidl", "milbona", "freeway", "alesto", "freshona", "sondey", "toque-du-chef", "favorina",
  "saveurs-de-nos-regions", "maribel", "crownfield", "kania", "envia", "saladinettes",
  "italiamo", "maitre-jean-pierre", "fin-carre", "chene-d-argent", "snack-day", "vemondo",
  "aldi", "milsani",
  # Independent grocers, frozen food and organic chains
  "belle-france", "picard", "biocoop", "naturalia", "la-vie-claire"
)

# "xx:Côté Table" -> "cote-table"
clean_brand <- function(x) {
  x <- str_remove(x, "^[a-z]{2}:")
  x <- str_to_lower(stri_trans_general(str_remove_all(x, "€"), "Latin-ASCII"))
  str_remove_all(str_replace_all(x, "[^a-z0-9]+", "-"), "^-|-$")
}

brand_row   <- rep(seq_len(nrow(products_cat)), lengths(products_cat$brands_tags))
brand_clean <- clean_brand(unlist(products_cat$brands_tags))

private_label <- rep(NA, nrow(products_cat))
private_label[lengths(products_cat$brands_tags) > 0] <- FALSE
private_label[brand_row[brand_clean %in% retailer_brands]] <- TRUE

products_pl <- products_cat %>%
  mutate(private_label = private_label)

log_step(products_cat, products_pl,
         step_id = "6",
         rule    = paste0("Flag private labels from a list of ", length(retailer_brands),
                          " retailer brands, after writing brand names in one format. Private label: ",
                          sum(products_pl$private_label, na.rm = TRUE), "; no brand: ", sum(is.na(products_pl$private_label))),
         bias    = "Low to moderate. Small retailer brands absent from the list are counted as national brands.")



products_clean <- products_pl

write_parquet(products_clean, here("data", "processed", "products_clean.parquet"))
write.csv(decisions, here("docs", "decisions_log_products.csv"), row.names = FALSE)

message("Saved ", nrow(products_clean), " products and ", nrow(decisions),
        " cleaning steps (", Sys.Date(), ")")
