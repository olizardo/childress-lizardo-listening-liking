#' @title Descriptive statistics for every variable in the regression models
#' @description Respondent-level covariates used by Model 19 (paper Model 4),
#'   the four-category engagement-state outcome, and the two genre-level
#'   moderators (College Preference Ratio, genre popularity). Continuous and
#'   ordinal predictors get mean, SD and range; categorical predictors get the
#'   proportion in each category. Respondent-level statistics count each
#'   respondent once (the first of their twenty person-genre rows), so the
#'   denominators are 1,450 rather than 28,655.
#'   Output: cache/table_descriptives.csv, Tabs/table_descriptives.md

library(haven)
library(dplyr)

d <- read_dta("dta/analysis_model_input_imputed.dta") |> haven::zap_labels()

# one row per respondent
r <- d |> distinct(id, .keep_all = TRUE)
stopifnot(nrow(r) == n_distinct(d$id))

fmt <- function(x, k = 2) formatC(x, format = "f", digits = k)

cont <- tibble(
  Variable = c("Childhood Arts Exposure (1-7)",
               "Education (1-6)",
               "Parental Education (1-7)",
               "Age Category (1-6, under 30 to over 70)",
               "Household Income (1-12, <$10k to $150k+)"),
  N = nrow(r),
  Mean = c(mean(r$child_arts), mean(r$educ2), mean(r$parent_educ),
           mean(r$agecat), mean(r$income)),
  SD = c(sd(r$child_arts), sd(r$educ2), sd(r$parent_educ),
         sd(r$agecat), sd(r$income)),
  Min = c(min(r$child_arts), min(r$educ2), min(r$parent_educ),
          min(r$agecat), min(r$income)),
  Max = c(max(r$child_arts), max(r$educ2), max(r$parent_educ),
          max(r$agecat), max(r$income))
)

cat_block <- function(var, header, labels = NULL) {
  x <- r[[var]]
  if (is.null(labels)) labels <- names(attr(x, "labels"))[order(attr(x, "labels"))]
  tb <- table(factor(x, levels = sort(unique(x))))
  tibble(Variable = header,
         Category = labels,
         N = as.integer(tb),
         Pct = 100 * as.numeric(tb) / sum(tb))
}

race_labels <- c("White", "Black", "Hispanic", "Asian", "Other/Mixed")

cat_tabs <- bind_rows(
  cat_block("female", "Woman", c("Man", "Woman")),
  cat_block("race5", "Race / Ethnicity", race_labels),
  cat_block("platform", "Platform (streaming source)",
            c("Free Recall", "Spotify", "iTunes", "Winamp"))
)

state <- d |>
  mutate(engagement_state = factor(engagement_state, levels = 1:4,
                                   labels = c("Neither", "Listen Only", "Like Only", "Both"))) |>
  count(engagement_state) |>
  mutate(Pct = 100 * n / sum(n))

genre <- bind_rows(
  tibble(Variable = "College Preference Ratio", N = 20L,
         Mean = mean(read.csv("cache/ame_genre_ratios.csv")$ratio_col),
         SD = sd(read.csv("cache/ame_genre_ratios.csv")$ratio_col),
         Min = min(read.csv("cache/ame_genre_ratios.csv")$ratio_col),
         Max = max(read.csv("cache/ame_genre_ratios.csv")$ratio_col)),
  tibble(Variable = "Genre Popularity (1 - Neither share)", N = 20L,
         Mean = mean(read.csv("cache/m1_genre_popularity.csv")$pop_med),
         SD = sd(read.csv("cache/m1_genre_popularity.csv")$pop_med),
         Min = min(read.csv("cache/m1_genre_popularity.csv")$pop_med),
         Max = max(read.csv("cache/m1_genre_popularity.csv")$pop_med))
)

write.csv(cont,  "cache/table_descriptives_continuous.csv", row.names = FALSE)
write.csv(cat_tabs, "cache/table_descriptives_categorical.csv", row.names = FALSE)
write.csv(state, "cache/table_descriptives_state.csv", row.names = FALSE)
write.csv(genre, "cache/table_descriptives_genre.csv", row.names = FALSE)

md <- c(
  "**Table 1. Descriptive Statistics for Variables in the Regression Models**",
  "",
  sprintf("Respondent-level predictors (N = %s respondents).", format(nrow(r), big.mark = ",")),
  "",
  "| Variable | Mean | SD | Min | Max |",
  "|:---|---:|---:|---:|---:|",
  sprintf("| %s | %s | %s | %d | %d |", cont$Variable, fmt(cont$Mean), fmt(cont$SD),
          as.integer(cont$Min), as.integer(cont$Max)),
  "",
  "Categorical predictors (percent of respondents).",
  "",
  "| Variable | Category | N | % |",
  "|:---|:---|---:|---:|",
  sprintf("| %s | %s | %s | %s |", cat_tabs$Variable, cat_tabs$Category,
          trimws(format(cat_tabs$N, big.mark = ",")), fmt(cat_tabs$Pct, 1)),
  "",
  "Genre-level moderators (N = 20 genres).",
  "",
  "| Variable | Mean | SD | Min | Max |",
  "|:---|---:|---:|---:|---:|",
  sprintf("| %s | %s | %s | %s | %s |", genre$Variable, fmt(genre$Mean), fmt(genre$SD),
          fmt(genre$Min), fmt(genre$Max)),
  "",
  sprintf("Outcome: engagement state, %s person-genre dyads.", format(nrow(d), big.mark = ",")),
  "",
  "| State | N | % |",
  "|:---|---:|---:|",
  sprintf("| %s | %s | %s |", state$engagement_state, trimws(format(state$n, big.mark = ",")),
          fmt(state$Pct, 1)),
  "",
  paste("Notes. Education, parental education, age and household income enter the",
        "models as single linear terms, so they are summarized by mean and range",
        "rather than by category shares. Race/ethnicity and platform enter as",
        "factors. All statistics are computed on the analysis sample (1,645 respondents; one proportional-odds draw fills each missing income or parental-education value).")
)

writeLines(md, "cache/table_descriptives.md")
file.copy("cache/table_descriptives.md", "Tabs/table_descriptives.md", overwrite = TRUE)
cat(paste(md, collapse = "\n"), "\n")
