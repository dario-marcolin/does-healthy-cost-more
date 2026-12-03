---
tags:
  - uni/doubledegreeAixMarseille/project
Deadline: 2027-01-31
Deliverable: Recorded oral presentation
Group: true
Status:
  - 🟡IN PROGRESS
Next Step: Check dataset e cleaning
Team: Hamza, Dario
---
#uni/doubledegreeAixMarseille/UseDataScienceLimitsChallenges 

> [!question] Da chiarire
> - [ ] Che linguaggio di programmazione posso usare? Esclusivamente R?

#uni/doubledegreeAixMarseille/UseDataScienceLimitsChallenges 

## 1. Project at a glance

We test whether healthier food products cost more in France, and show that the answer depends on how price is measured. The project is due on **31 January 2027 at 23:59** and is built entirely in **R**.

| Item | Choice |
| --- | --- |
| Course | Use of Data Science: Challenges and Limits (Aix-Marseille Université) |
| Working title | Does eating healthy cost more? It depends on how you measure it |
| Research question | Is the price of a food product associated with its nutritional quality (Nutri-Score) and its degree of processing (NOVA), once we compare products within the same category? |
| Data | Open Prices (shop prices collected by volunteers) joined to Open Food Facts (product sheets) through the product barcode |
| Scope | Products sold in France, prices in euros |
| Outcomes we explain | Price per kilogram, price per 100 kcal, price per gram of protein |
| Main explanatory variables | Nutri-Score, NOVA group, product category, private label vs national brand, marketing claims, type of shop |
| Methods | Data cleaning and imputation reasoning, descriptive statistics, linear regression with fixed effects, robustness checks, clustering; optional gradient boosting with SHAP |
| Tools | R (tidyverse, arrow, fixest, ggplot2), report in R Markdown, optional Shiny app |
| Deliverables | Code, data, written report, slide deck (max 10 slides), one-pager, audio recording (8 to 10 minutes) |

**In one sentence for a non-specialist:** we take thousands of real supermarket prices, match each one to the product's nutrition label, and check whether "healthy" products are really more expensive, per kilo, per calorie and per gram of protein.

## 2. What the professor expects

The professor grades our **reasoning**, not the accuracy of our models: how we tackle the question, how we justify data cleaning, how we interpret models, and how varied our analyses are. Everything is sent to dimitri.scronias@univ-amu.fr by 31 January 2027, 23:59. The grade is out of 20: up to 10 points for the written report and up to 10 for the oral presentation.

**Brief requirements and where this plan covers them**

| Requirement from the brief                                                                        | What it means for us                                                                                    | Covered in         |
| ------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------- | ------------------ |
| A messy dataset with at least 10 variables and more than 1,000 observations                       | Two crowdsourced databases with dozens of variables and many thousands of rows, full of errors and gaps | Sections 4, 6, 7   |
| Real data cleaning: missing data, aberrant values, imputation, biases created by cleaning         | A written decisions log; every exclusion or imputation is counted and justified                         | Section 7          |
| A question we find interesting, with initial hypotheses stated up front                           | Five hypotheses derived from the literature, written before modelling                                   | Sections 3, 8      |
| Progression: univariate, then bivariate, then multivariate analysis                               | Phase 2 covers the first two, Phase 3 the multivariate models                                           | Sections 8, 9      |
| Justify the choice of model                                                                       | Each model comes with the reason it is used and how to read it                                          | Section 9          |
| Data visualisation in the results; interpretation in the discussion                               | One key chart per hypothesis; an optional Shiny app                                                     | Sections 8, 10, 11 |
| Report structure (IMRaD suggested): Introduction, Methodology, Results, Discussion                | Report outline mapped to IMRaD                                                                          | Section 11         |
| Write only about what matters in results                                                          | Comment the key findings, not every coefficient                                                         | Section 11         |
| Discuss limits and potential biases                                                               | Dedicated limits paragraph (crowdsourced prices, products not diets, no causality)                      | Sections 9, 11     |
| Oral presentation as if to our boss: results and insights, few technicalities                     | Slide outline built around findings, statistics kept to regression and p-values                         | Section 12         |
| One-pager read before the talk (the professor will not have read the report)                      | Subject, question, method, key results, limits on one single-sided page                                 | Section 12         |
| 8 to 10 minutes, never more than 10; at most 10 slides                                            | Timed rehearsals                                                                                        | Section 12         |
| Recording (audio is enough; video if we show an interactive tool); say aloud when changing slides | Audio by default, video only for a Shiny demo                                                           | Section 12         |
| Report submitted as Word/PDF or R Markdown, together with code and data                           | R Markdown report, R scripts, cleaned data and download instructions                                    | Sections 14, 16    |

**Other notes from the brief**

- Groups of up to 5 people are allowed.
- AI tools may be used for writing and code, but intelligently: we must show that we thought the work through and understand every line of code we submit.
- The professor offers help if we are stuck, and questions not covered by the brief can be sent to him by email.

## 3. Background and our contribution

People widely believe that healthy food is expensive, but the evidence is mixed because results change with the price metric. Our contribution is to test this on open, real shop prices in France, with two health indicators and three price metrics on the same products.

**What the literature already says**

| Study | Data and method | Main finding | Why it matters to us |
| --- | --- | --- | --- |
| [Rao et al. 2013, BMJ Open](https://dash.harvard.edu/handle/1/42697431) | Meta-analysis of 27 studies in 10 high-income countries | Healthier diets cost about $1.48 more per day; the largest gap is in meat and protein | Reference point for the size of a "health premium" |
| [USDA Economic Research Service](https://ageconsearch.umn.edu/record/142357/files/eib96_1_.pdf) | 4,439 foods priced per calorie, per edible gram and per portion | Healthy foods are cheaper on every metric except price per calorie | Shows the answer flips with the metric |
| [Drewnowski, University of Washington](https://magazine.washington.edu/usda-report-on-food-prices-full-of-baloney-professor-says) | Diet cost analyses per calorie | Argues per-calorie cost is the relevant metric; nutrient-rich diets cost more | The opposite side of the metric debate |
| [Gupta et al. 2019](https://doaj.org/article/23e93a87f37747b994face9d40d700bb) (USA), [Sciensano 2020](https://www.sciensano.be/en/node/65794) (Belgium) | Prices of foods by NOVA processing group | Ultra-processed foods are cheaper per 100 kcal than minimally processed foods | Basis for our hypothesis on NOVA |
| [Santé publique France 2026](https://www.santepubliquefrance.fr/en/press/nutri-score-and-product-prices-better-nutritional-quality-does-not-necessarily-mean-higher) | 27,955 products in 22 categories, commercial price data (Euromonitor) | Better Nutri-Score is not necessarily more expensive; the link differs by category; private labels are cheaper | The closest study to ours, in France |

**The gap we fill**

- Existing French evidence relies on commercial price data; we use **open, crowdsourced shop prices** that anyone can check.
- Studies usually look at Nutri-Score **or** NOVA; we put **both in the same model**.
- The literature disagrees on the metric; we compute **three metrics on the same products** and show where conclusions change.
- We also measure the price premium of **marketing claims** (organic, high protein, no added sugar) and of **shop type** (discount vs supermarket).

**What we will not claim:** our data describe single products, not whole diets, so we cannot say how much a healthy diet costs per day. We study associations, not causal effects.

## 4. Data and key concepts

Our dataset is built by joining two open databases run by the same non-profit, Open Food Facts: one holds prices, the other holds product information, and the barcode links them.

**The two sources**

| Source                                                      | What one row is                                        | What it contains                                                                                                                    | What it lacks                            |
| ----------------------------------------------------------- | ------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------- |
| [Open Prices](https://data.gouv.fr/en/datasets/open-prices) | One price seen by a volunteer in a shop on a given day | Price, currency, date, shop (via OpenStreetMap), product barcode, sometimes a discount flag                                         | Any information about the product itself |
| Open Food Facts                                             | One food product                                       | Name, brand, category, quantity, nutrients per 100 g, ingredients, Nutri-Score, NOVA group, labels and claims, countries where sold | Prices                                   |

Both are filled in by volunteers, so both contain typing errors, duplicates and missing fields. This is exactly the kind of messy data the brief asks for. Open Food Facts itself runs [more than 200 automatic data-quality checks](<https://wiki.openfoodfacts.org/List_of_data_quality_errors_(generated)>) because errors are common.

**How the join works**

1. Each price in Open Prices carries the barcode (EAN code) of the product.
2. We look up that barcode in Open Food Facts and attach the product information.
3. Prices with no barcode (often loose fruit and vegetables) or with a barcode missing from Open Food Facts are dropped, and we count them.

**Glossary**

| Term | Meaning |
| --- | --- |
| Nutri-Score | French front-of-pack label from A (best nutritional quality) to E (worst), computed from sugar, salt, saturated fat, energy, fibre, protein, fruit and vegetables |
| NOVA group | Degree of processing, from 1 (unprocessed or minimally processed, e.g. plain milk) to 4 (ultra-processed, e.g. soft drinks, industrial biscuits) |
| Private label | Product sold under the retailer's own brand (e.g. Carrefour, Auchan), as opposed to a national brand |
| Marketing claim | A message on the pack such as organic, high protein, no added sugar, light |
| Price per kg | Price divided by product weight in kilograms (litres for drinks) |
| Price per 100 kcal | Price for the amount of product that gives 100 kilocalories |
| Price per gram of protein | Price divided by total grams of protein in the pack |
| Fixed effects | Dummy variables that make the model compare products only within the same group (for example, yoghurt with yoghurt) |

**Why three price metrics?** Per kilo is what shoppers see on shelf labels. Per calorie measures how cheaply a product feeds you, which matters most for low-income households. Per gram of protein measures the cost of the nutrient that is usually the most expensive. Healthy products can look cheap on one metric and expensive on another, and showing this is the core of our story.

## 5. Timeline

&#91;embedded content: project timeline · 7 phases, 2 deadlines\]

Each phase lasts about two weeks; the late-December holidays act as a buffer before the writing starts.

## 6. Phase 0: setup and data feasibility (30 Oct to 9 Nov)

By 9 November we decide whether the data can support the project. This is the most important checkpoint: everything else depends on how many prices can be matched to a complete product sheet.

**Why this phase exists:** Open Prices is a young, volunteer-driven project. We do not yet know how many French prices it holds, nor how many link to products with a Nutri-Score. Discovering a data problem in December would be fatal; discovering it now costs a week.

**Steps**

- [x] **Set up the project.** One RStudio project, `renv` to freeze package versions, a shared Git repository (GitHub). Everyone clones it and runs `renv::restore()`.
- [x] **Download Open Prices.** The full dataset is published as a Parquet file, updated daily. Read it with `arrow::read_parquet()` and save the download date, because the data keep changing.
- [x] **Download Open Food Facts.** The export is very large (millions of products worldwide). Never load it whole: open it with `arrow::open_dataset()` or `duckdb`, keep only products sold in France and only the columns we need, then save a smaller Parquet file.
- [x] **Count what we have.** Prices in France, in euros, with a barcode.
- [x] **Test the join.** Match prices to products by barcode and measure the match rate.
- [x] **Count usable rows.** Among matched prices: how many have a Nutri-Score, a NOVA group, a readable quantity and energy and protein values.
- [ ] **Confirm the topic with the professor.** A short email with the question and the data sources.

**Go/no-go criteria (decided on 9 November)**

| Criterion | Minimum to go ahead | Why this threshold |
| --- | --- | --- |
| French prices matched to a product sheet | 5,000 | Comfortably above the 1,000 observations required, with room for cleaning losses |
| Of which with Nutri-Score and a usable quantity | 3,000 | Needed to estimate the main model with category fixed effects |
| Product categories with at least 100 products | 8 | Within-category comparisons need enough products per category |
| Distinct shops | 50 | Avoids results driven by a handful of shops |

**Output of this phase:** a one-page feasibility note with the counts above, shared with the whole group. If thresholds are not met, we switch to the fallback plans in section 15.

## 7. Phase 1: data cleaning and merge (10 to 23 Nov)

The goal is one analysis-ready table with one row per observed price, plus a **decisions log** that records every cleaning choice, how many rows it affected, and what bias it might introduce. The professor grades this reasoning directly, so the log feeds the Methodology section of the report.

**How we log decisions** (one line per decision in `decisions_log.md`):

| Step | Rule applied | Rows affected | Possible bias |
| --- | --- | --- | --- |
| Example: drop prices without barcode | Removed all rows with empty product code | to be counted | Loose fruit and vegetables disappear, so the sample under-represents the healthiest foods |

**A. Cleaning the prices (Open Prices)**

1. **Keep France and euros only.** Filter on the shop's country and on currency.
2. **Drop prices without a barcode**, and count them by type, since this removes most fresh produce.
3. **Remove duplicates.** Same barcode, same shop, same date and same price usually means the same receipt was entered twice.
4. **Harmonise the price unit.** Open Prices records whether a price refers to one unit (one pack) or to a kilogram (`price_per`). Convert everything to a price per pack using the product quantity, before computing any metric.
5. **Separate discounted and full prices.** Promotions distort price comparisons; we keep full prices for the main model and use discounted ones only in a robustness check.
6. **Flag aberrant values.** Prices of zero, negative prices, or a price per kg far outside its category (for example below the 1st or above the 99th percentile within the category) are inspected by hand before being dropped.
7. **Classify shops.** From the OpenStreetMap shop information, derive the chain and the shop type: hard discount, supermarket, hypermarket, organic shop, convenience store.
8. **Keep the date.** Create a year-month variable: prices span several years of strong food inflation, and the models control for it (section 9).

**B. Cleaning the product sheets (Open Food Facts)**

1. **Parse the quantity** into grams or millilitres. Formats vary: "500 g", "0,5 kg", "6 x 125 g", "1 L", "33 cl". We write parsing rules for the most frequent formats and log the rest as unreadable.
2. **Check nutrient plausibility.** Values per 100 g above 100 g, saturated fat above total fat, sugars above carbohydrates, or energy inconsistent with macronutrients are treated as errors.
3. **Check the Nutri-Score version.** The Nutri-Score algorithm was updated recently, so the database may mix scores computed with old and new rules. We identify which version each score follows and use a single version throughout, stating it in the report.
4. **Recode labels.** Nutri-Score as an ordered factor A to E; NOVA as a factor 1 to 4; claims as dummy variables (organic, high protein, no added sugar, light).
5. **Simplify categories.** Open Food Facts categories form a deep tree; we keep a second-level category (for example "yoghurts", "breakfast cereals") so each has enough products.
6. **Identify private labels** by matching brand names against a list of French retailer brands.

**C. Merge and derived variables**

1. **Join** prices to products by barcode; record the match rate.
2. **Choose the unit of analysis.** The same product can have dozens of prices (different shops and dates). Main choice: one row per product, shop and month, using the median price of that cell, so heavily recorded products do not dominate. Robustness: one row per individual price. The choice is explained in the Methodology.
3. **Compute the three outcomes** with explicit validity rules:
   - Price per kg: all products with a readable quantity.
   - Price per 100 kcal: only products with at least 20 kcal per 100 g, which excludes water, diet drinks and similar products whose price per calorie would be absurdly high.
   - Price per gram of protein: only categories where protein is a relevant nutrient (dairy, meat and fish, eggs, legumes, protein products) and products with at least 3 g of protein per 100 g.
4. **Take logarithms** of the three outcomes (explained in section 9).

The thresholds above (20 kcal, 3 g) are starting values: we check how many products they exclude and test other values in the robustness checks.

**D. Missing data strategy**

We first describe missingness with `naniar` (which variables are missing, and whether missingness depends on category, brand or shop). Then, for each variable, we choose:

- **Exclusion** (complete-case analysis) when the variable defines the outcome (price, quantity). Imputing these would invent the very thing we measure.
- **Domain-based imputation of the Nutri-Score.** When a product has no Nutri-Score but has its nutrient values, we recompute the score with the official, public algorithm (energy, sugars, saturated fat, salt, fibre, protein, share of fruit and vegetables). This is better than a statistical guess because it uses the real rule. Every imputed score is flagged, and the main model is run with and without imputed products.
- **Statistical imputation** only for secondary controls, for example a category median or `mice`, always compared with the complete-case result.
- **An explicit discussion** of whether data are missing at random. For example, small brands may lack a Nutri-Score more often, which would bias the sample towards big brands; imputation from nutrients partly corrects this.

**Output of this phase:** `data/processed/analysis.parquet` and a completed decisions log.

## 8. Phase 2: exploratory analysis and hypotheses (24 Nov to 7 Dec)

The exploration should already show our central message: the same comparison between healthy and less healthy products can give opposite answers depending on the price metric. It follows the progression the professor asks for: one variable at a time, then pairs of variables.

**Hypotheses (written before modelling, based on section 3)**

| #   | Hypothesis                                                                       | Expected result                                       | Source of the expectation              |
| --- | -------------------------------------------------------------------------------- | ----------------------------------------------------- | -------------------------------------- |
| H1  | Per kg, products with a better Nutri-Score are not systematically more expensive | No clear association, varying by category             | Santé publique France 2026             |
| H2  | Per 100 kcal, healthier and less processed products are more expensive           | Positive premium for Nutri-Score A/B and NOVA 1       | Drewnowski; Gupta 2019; Sciensano 2020 |
| H3  | Ultra-processed products (NOVA 4) are the cheapest per calorie within a category | Negative coefficient for NOVA 4 per 100 kcal          | Gupta 2019; Sciensano 2020             |
| H4  | Private labels weaken or remove the link between health and price                | Interaction Nutri-Score × private label close to zero | Santé publique France 2026             |
| H5  | Marketing claims carry a price premium larger than their nutritional advantage   | Positive price coefficient even at equal Nutri-Score  | Our own hypothesis                     |

**Univariate analysis (one variable at a time)**

- [ ] Histograms of the three price metrics. Prices are right-skewed (many cheap products, a few very expensive ones), which justifies a log scale.
- [ ] Bar charts of Nutri-Score, NOVA, categories, private label share, claims and shop types.
- [ ] A summary table (mean, median, standard deviation, minimum, maximum, share missing) for every variable.

**Bivariate analysis (two variables at a time)**

- [ ] Boxplots of log price by Nutri-Score class, within the largest categories.
- [ ] The same for NOVA groups.
- [ ] Private label vs national brand at equal Nutri-Score.
- [ ] Products with and without each claim.
- [ ] Correlations between the three price metrics: if they were perfectly correlated, the metric would not matter.

**The key chart of the project:** for the same products, the median price of Nutri-Score A vs E shown side by side per kg, per 100 kcal and per gram of protein. If the ranking flips between panels, that is the headline result.

**Representativeness check:** compare the composition of our sample (categories, shop types, cities) with what we know of the French food market, and state clearly which products are over- or under-represented.

## 9. Phase 3: models (8 to 21 Dec)

The main model is a linear regression of log price on health indicators, comparing products only within the same category and the same shop. We estimate it three times, once per price metric, and compare the results. Everything else in this phase either checks that result (robustness), looks for patterns the regression may miss (optional machine learning), or groups products into segments (clustering).

**Overview of the models**

| Model | Question it answers | R tool | Main output |
| --- | --- | --- | --- |
| M1. Main regression, three versions | Do healthier products cost more, per kg, per 100 kcal, per gram of protein? | `fixest::feols` | One table with the three models side by side |
| M2. Interactions | Does the health premium differ for private labels, or by category? | `fixest::feols` | Interaction coefficients |
| M3. Robustness checks | Does the result survive other reasonable choices? | `fixest::feols` | Appendix table |
| M4. Gradient boosting + SHAP (optional) | Are there non-linear effects or interactions the regression misses? | `xgboost`, `shapviz` | SHAP summary and dependence plots |
| M5. Clustering | Which groups of products share a similar price-health profile? | `stats::kmeans`, `cluster`, `factoextra` | Segment profiles and a map of products |

**Priority levels.** The professor rewards variety, but a few well-reasoned analyses are worth more than many rushed ones, and the talk lasts only 10 minutes. We therefore work in three tiers:

| Tier | Content | When |
| --- | --- | --- |
| 1. Must have | Cleaning, exploratory analysis, M1 on the three metrics, M5 clustering | Always |
| 2. Should have | M2 interactions, M3 robustness checks | If Tier 1 is done by mid-December |
| 3. Nice to have | M4 gradient boosting with SHAP, Shiny app | Only during the buffer phase, if time allows |

### M1. Main regression

For each observation *i* (product *p*, category *c*, shop *s*, month *t*):

$$
\log(\text{Price}_{i}) = \alpha + \sum_{k \in \{B,C,D,E\}} \beta_k \, \text{NutriScore}_{k,p} + \sum_{g \in \{2,3,4\}} \gamma_g \, \text{NOVA}_{g,p} + \delta \, \text{PrivateLabel}_p + \theta' \, \text{Claims}_p + \mu_c + \lambda_s + \tau_t + \varepsilon_i
$$

**Reading the model piece by piece**

- **log(Price):** we model the logarithm of price, not the price itself. Prices are strongly skewed, and with a log a coefficient reads as a percentage difference, which is easy to explain to a non-technical audience.
- **Nutri-Score dummies (β):** class A is the reference. A coefficient β for class E tells us how much more or less class E costs than class A, all else equal.
- **NOVA dummies (γ):** NOVA 1 (unprocessed) is the reference; γ for NOVA 4 measures the price gap of ultra-processed products.
- **Private label (δ) and claims (θ):** dummies measuring the price gap of retailer brands and of products carrying claims such as organic or high protein.
- **Category fixed effects (μ):** one dummy per category. They force the model to compare yoghurt with yoghurt and cereals with cereals. Without them we would find that "healthy" products are cheap simply because vegetables cost less than cheese.
- **Shop fixed effects (λ):** one dummy per shop, so a product is compared with other products sold in the same shop, removing differences between expensive and cheap shops.
- **Month fixed effects (τ):** one dummy per year-month. Food prices rose sharply over the period covered by the data; without this control, a product recorded in 2026 would look more expensive than one recorded in 2024 just because of inflation.
- **Error term (ε):** everything the model does not explain.

**From coefficient to percentage.** Because the outcome is in logs, the percentage price difference linked to a dummy is:

```latex
\%\Delta \text{Price} = \left(e^{\beta} - 1\right) \times 100
```

Example: if β for Nutri-Score E equals −0.10 in the per-calorie model, class E products cost about 9.5% less per 100 kcal than class A products in the same category and shop.

**Same model, three outcomes.** We run M1 with log price per kg, log price per 100 kcal and log price per gram of protein. The comparison of the Nutri-Score and NOVA coefficients across the three columns is the main result of the project.

**Standard errors.** The same product can appear many times (different shops, different dates), so its observations are not independent. We cluster standard errors by product, which keeps p-values honest. In R: `feols(log_price_kg ~ nutriscore + nova + private_label + claims | category + shop + month, cluster = ~barcode, data = df)`.

**Diagnostics we run on M1**

- Residuals vs fitted values, to spot non-linearity and outliers.
- Heteroskedasticity is expected; clustered standard errors are robust to it.
- Correlation between predictors (Nutri-Score and NOVA are related): we check variance inflation and also estimate models with each indicator alone.
- Influential observations: re-estimate without the 1% most extreme prices.

### M2. Interactions

- **Nutri-Score × private label:** is the health premium different for retailer brands? This tests H4.
- **NOVA × category:** is ultra-processing cheaper in every category, or only in some (for example snacks but not dairy)?
- Results are shown as plots of predicted price by group, which are easier to read than interaction coefficients.

### M3. Robustness checks

Each check changes one choice and asks whether the main conclusion holds:

1. Nutri-Score as its continuous underlying score instead of letter classes.
2. Only full prices vs including discounted prices.
3. Without products whose Nutri-Score was imputed from nutrients.
4. One row per individual price instead of the product-shop-month median.
5. Other thresholds for the per-calorie and per-protein metrics (for example 10 or 40 kcal, 1 or 5 g of protein).
6. Without shops that contributed very few prices.
7. Category fixed effects at a finer level of the category tree.
8. Each health indicator alone (Nutri-Score only, NOVA only).

Results go to an appendix table; the report only discusses checks that change the conclusion.

### M4. Gradient boosting with SHAP values (optional)

**Why:** linear regression assumes effects add up in straight lines. A gradient boosting model (many small decision trees built one after another) can capture curves and interactions without us specifying them. We use it as a cross-check of M1, not to maximise accuracy, which the professor does not grade.

**How:**

1. Split products into training (80%) and test (20%) sets, keeping all prices of a product in the same set.
2. Tune a few parameters (number of trees, depth, learning rate) with 5-fold cross-validation.
3. Explain the model with **SHAP values**, which split each prediction into the contribution of each variable.

**What we report:** a SHAP summary plot (which variables matter most) and SHAP dependence plots for Nutri-Score and NOVA (how their effect changes). If these agree with M1, our conclusion is stronger; if they disagree, we discuss why.

### M5. Clustering

**Why:** regression tells us average differences; clustering shows which types of products exist in the market, such as "healthy and cheap" or "premium marketing" products. The professor explicitly suggests clustering as an exploratory method.

**How:**

1. Build one row per product with: median price per 100 kcal, Nutri-Score (numeric score), NOVA group, protein per 100 g, private label, organic claim.
2. Standardise every variable (mean 0, standard deviation 1) so no variable dominates because of its units.
3. Run hierarchical clustering with Ward's method, following the [tutorial suggested by the professor](https://uc-r.github.io/hc_clustering), and k-means as a comparison.
4. Choose the number of clusters with the dendrogram, the elbow method and the average silhouette width.
5. Describe each cluster with a profile table (average of each variable) and give it a plain-language name.

**What we report:** a profile table, a two-dimensional map of products coloured by cluster, and one sentence per segment explaining what it means for a shopper.

### Limits we state for all models

- Associations, not causal effects: a coefficient does not mean that improving the Nutri-Score of a product would change its price.
- Prices are asking prices seen by volunteers, not what households actually pay on average.
- Products, not diets: we cannot compute the daily cost of eating healthily.

## 10. Phase 4: buffer and optional dashboard (22 Dec to 4 Jan)

The holidays are first a safety margin to catch up on Phases 1 to 3; the dashboard is built only if everything else is on track.

- [ ] Finish any analysis still open, and freeze the final dataset and model results.
- [ ] **Optional Shiny app**, starting from the skeleton built in Lab 3: the user picks a category and sees the price by Nutri-Score class under each of the three metrics, plus the cluster map.
- [ ] Optional: publish the app on shinyapps.io. A working app is a strong portfolio piece, and the brief allows a video recording when presenting an interactive tool.

**Decision rule:** if Phases 1 to 3 are more than one week late on 22 December, the app is dropped and this phase is used only to catch up.

## 11. Phase 5: written report (5 to 18 Jan)

The report is written in R Markdown following the IMRaD structure suggested by the professor, so code, tables and charts are produced directly from the analysis and stay consistent.

| Section | What goes in | Main inputs |
| --- | --- | --- |
| Introduction | The question, why it matters (food prices and inequality), what the literature says, our contribution | Section 3 of this roadmap |
| Methodology | The two sources and how they were collected; number of observations and variables; the join; every cleaning step and its possible bias; missing data treatment; hypotheses H1 to H5; why each model was chosen | Decisions log, sections 4, 7, 8, 9 |
| Results | Descriptive statistics, the key three-metric chart, the regression table, interaction plots, cluster profiles; only the important findings are commented | Phases 2 and 3 |
| Discussion | What the results say about each hypothesis; agreement or disagreement with earlier studies and why (different data, different metric); limits and biases; what we would do with better data | Sections 3 and 9 |
| Appendix | Robustness checks, full variable list, extra charts | Phase 3 |

**Writing rules agreed for the group**

- Comment what matters, not every coefficient: the professor can read tables.
- Every chart has a title, labelled axes with units, and one sentence saying what it shows.
- Results section describes; Discussion section interprets.
- Each team member reviews a section written by someone else before 18 January.

## 12. Phase 6: presentation, one-pager and recording (19 to 28 Jan)

The talk is aimed at "our boss": someone who wants results and insights, understands basic statistics (regression, correlation, p-values) but not technical details, and has only read the one-pager.

**One-pager (one single-sided page)**

1. Subject and question in two sentences.
2. Data: the two sources, the join, final number of prices and products.
3. Method in plain words: cleaning, three price metrics, regression within categories and shops, clustering.
4. Three key results with their numbers.
5. Limits in three bullet points.

**Slide outline (maximum 10 slides, 8 to 10 minutes)**

| # | Slide | Message | Time |
| --- | --- | --- | --- |
| 1 | Title | Does eating healthy cost more? | 0:20 |
| 2 | Why it matters | A common belief, mixed evidence, a question that affects household budgets | 0:50 |
| 3 | Data | Two open databases joined by barcode; how many prices and products survived cleaning | 1:00 |
| 4 | Cleaning in one picture | What we removed and why, and the biases this creates | 1:00 |
| 5 | Key chart | Healthy vs less healthy, per kg, per 100 kcal, per gram of protein | 1:30 |
| 6 | Main model | The percentage price gaps from the regression, as a simple bar chart | 1:30 |
| 7 | Brands and claims | Private labels and marketing claims | 1:00 |
| 8 | Segments | The clusters as a map, with plain-language names | 1:00 |
| 9 | Limits | What we cannot conclude | 0:40 |
| 10 | Takeaways | Three sentences the boss should remember | 0:30 |

**Recording**

- [ ] Audio is enough (a phone microphone is fine); speak loud and clear and say "next slide" aloud at each change.
- [ ] A video is only needed if we demo the Shiny app.
- [ ] Rehearse with a timer at least twice; the final recording must stay under 10 minutes.
- [ ] If the group presents together, agree who speaks on which slides in advance.

## 13. Team organisation and workflow

The work splits into workstreams that can run in parallel once the merged dataset exists; names are to be filled in by the group.

| Workstream | Main tasks | Owner |
| --- | --- | --- |
| Data pipeline | Downloads, Open Prices cleaning, merge, decisions log | to be assigned |
| Product data | Open Food Facts cleaning: quantities, nutrients, categories, brands, claims | to be assigned |
| Exploration and charts | Phase 2 tables and charts, key three-metric chart | to be assigned |
| Models | Regressions, robustness, optional SHAP, clustering | to be assigned |
| Report and presentation | Literature, report assembly, one-pager, slides, recording | to be assigned |

**How we work**

- One GitHub repository; each person works on a branch and opens a pull request that someone else reviews.
- Scripts are numbered and run in order (section 14), so anyone can rebuild the results from scratch.
- A short weekly check-in (15 minutes) to compare progress with the timeline in section 5.
- Everyone must be able to explain every part of the code, in line with the professor's rule on AI use.

## 14. Repository structure and R packages

The repository is organised by phase: each numbered script reads the output of the previous one, so the whole project can be rebuilt by running the scripts in order.

```
project/
  data/raw/            # original downloads, never edited by hand
  data/processed/      # cleaned data in Parquet format
  R/01_download.R      # Phase 0: download Open Prices and Open Food Facts
  R/02_clean_prices.R  # Phase 1A
  R/03_clean_products.R# Phase 1B
  R/04_merge.R         # Phase 1C and 1D: join, outcomes, missing data
  R/05_eda.R           # Phase 2: univariate and bivariate analysis
  R/06_models.R        # Phase 3: M1 to M3
  R/07_ml_shap.R       # Phase 3: M4 (optional)
  R/08_clustering.R    # Phase 3: M5
  report/report.Rmd    # Phase 5
  app/app.R            # Phase 4 (optional)
  decisions_log.md     # every cleaning decision
  renv.lock            # frozen package versions
```

| Purpose | Packages | Why |
| --- | --- | --- |
| Reading large files | `arrow`, `duckdb` | Filter huge files without loading them into memory |
| Data wrangling | `dplyr`, `tidyr`, `stringr`, `janitor`, `lubridate` | Cleaning, text parsing, dates |
| Missing data | `naniar`, `mice` | Describe and, if needed, impute missing values |
| Regression | `fixest`, `broom`, `modelsummary` | Fixed effects, clustered errors, clean tables |
| Machine learning | `xgboost`, `shapviz` | Optional cross-check with SHAP explanations |
| Clustering | `cluster`, `factoextra` | Hierarchical clustering, silhouette, cluster plots |
| Charts | `ggplot2`, `patchwork` | All figures |
| Report and app | `rmarkdown`, `shiny` | Report and optional dashboard |
| Reproducibility | `renv`, `here` | Same package versions and file paths for everyone |

## 15. Risks and fallback plans

The biggest risk is that Open Prices holds too few French prices linked to complete product sheets; it is checked first, by 9 November.

| Risk | Warning sign | Fallback |
| --- | --- | --- |
| Too few matched prices | Below the go/no-go thresholds in section 6 | Extend to other euro countries, or focus on a few well-covered categories |
| Prices concentrated in a few shops or cities | A handful of shops hold most prices | Shop fixed effects, robustness check without small shops, explicit discussion in the limits |
| Fresh produce missing (no barcode) | Almost no fruit and vegetables in the sample | State it as a bias: the healthiest foods are under-represented |
| Unreadable quantities | Many formats cannot be converted | Parsing rules for frequent formats, documented exclusion of the rest |
| Absurd per-calorie or per-protein prices | Extreme values for drinks or low-protein products | Validity thresholds in section 7, tested at other values in the robustness checks |
| Mixed Nutri-Score versions | Same type of product scored differently over time | Use one algorithm version; recompute scores from nutrients where needed |
| Open Food Facts export too large | R crashes on loading | Filtered reading with `arrow` or `duckdb`, only needed columns |
| Nutri-Score and NOVA strongly correlated | Unstable coefficients when both are in the model | Report models with each indicator alone as well |
| Delays in Phases 1 to 3 | A phase more than one week late | Use the late-December buffer and drop Tier 3 analyses (section 9) |

## 16. Submission checklist

Everything goes to dimitri.scronias@univ-amu.fr by 31 January 2027 at 23:59; we aim to send it on 30 January to keep a day of margin.

**Written report**

- [ ] Complete, commented R code (folder `R/`)
- [ ] Data: the cleaned dataset, plus instructions and the download date for the raw files if they are too large to attach
- [ ] Report as PDF or R Markdown, IMRaD structure, limits discussed

**Oral presentation**

- [ ] Slide deck in PowerPoint format, 10 slides maximum
- [ ] One-pager on a single-sided page
- [ ] Recording of 8 to 10 minutes, slide changes announced aloud

**Final checks**

- [ ] The code runs from scratch in a clean session after `renv::restore()`
- [ ] Every chart has a title, labelled axes and units
- [ ] The recording is under 10 minutes
- [ ] Names of all group members appear on the report, slides and one-pager

## Sources

- [Rao et al. 2013, meta-analysis of prices of healthier vs less healthy foods (Harvard DASH)](https://dash.harvard.edu/handle/1/42697431)
- [USDA ERS, Are Healthy Foods Really More Expensive? It Depends on How You Measure the Price](https://ageconsearch.umn.edu/record/142357/files/eib96_1_.pdf)
- [University of Washington Magazine on Drewnowski and price metrics](https://magazine.washington.edu/usda-report-on-food-prices-full-of-baloney-professor-says)
- [Gupta et al. 2019, Characterizing Ultra-Processed Foods by Energy Density, Nutrient Density, and Cost](https://doaj.org/article/23e93a87f37747b994face9d40d700bb)
- [Sciensano, cost of diets by share of ultra-processed foods in Belgium](https://www.sciensano.be/en/node/65794)
- [Santé publique France 2026, Nutri-Score and product prices](https://www.santepubliquefrance.fr/en/press/nutri-score-and-product-prices-better-nutritional-quality-does-not-necessarily-mean-higher)
- [Open Prices dataset on data.gouv.fr](https://data.gouv.fr/en/datasets/open-prices)
- [Open Food Facts data quality checks](<https://wiki.openfoodfacts.org/List_of_data_quality_errors_(generated)>)
- [Hierarchical clustering tutorial suggested in the brief](https://uc-r.github.io/hc_clustering)
