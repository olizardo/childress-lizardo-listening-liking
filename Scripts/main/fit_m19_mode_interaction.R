#' @title Model 19 + Recall-Mode Interactions (Free Recall vs. Assisted)
#' @description The reported fit (Model 19 = Model 11's restricted 80-slope
#'   structure with child_arts x popularity_c and educ2 x prestige_c) augmented
#'   with a respondent-level recall-mode indicator. assisted_d = 1 for
#'   respondents who completed an assisted block (iTunes, Spotify, Winamp) and
#'   0 for the Free Recall block (including no recorded stream source). Three
#'   interaction tiers, all written explicitly per equation:
#'     tier 1: child_arts:assisted_d and educ2:assisted_d -- do the main
#'             cultural-capital effects differ by mode;
#'     tier 2: child_arts:popularity_c:assisted_d and educ2:prestige_c:assisted_d
#'             -- do the paper's two headline moderations differ by mode;
#'     tier 3: popularity_c:assisted_d and prestige_c:assisted_d -- lets the
#'             moderators' genre-level main gradients shift with mode so tier 2
#'             does not absorb that variation.
#'   The three-way coefficient IS the mode difference in the interaction slope,
#'   so the robustness claim rests on its posterior. Mode-specific genre
#'   baselines are NOT modeled (assisted_d enters at the respondent level only);
#'   the fitted mode main effects and the descriptive state-share differences
#'   absorb the level differences. Note the balance check
#'   (cache/balance_recall_mode.csv): the modes differ substantially on
#'   child_arts (-0.40 SMD), age (0.68) and race composition, so any result is
#'   about slopes holding composition fixed, not about sample homogeneity.
#'
#'   Defaults to the imputed paper input; takes PA_INPUT / PA_OUT_STEM so it
#'   never touches the paper fits. Sampling settings follow Model 19
#'   (iter 4000 / warmup 1500, adapt_delta 0.98, max_treedepth 14).
#'
#'   Output: rds/model_brms_m19_mode_interaction.rds,
#'           rds/waic_m19_mode_interaction.rds,
#'           cache/diagnostics_m19_mode_interaction.txt,
#'           cache/m19_mode_interaction_test.csv

library(cmdstanr)
library(brms)
library(haven)
library(dplyr)

cmdstanr::set_cmdstan_path("~/.cmdstan/cmdstan-2.33.1")

genre_names <- c(
  "1" = "Swing/Big Band", "2" = "Bluegrass", "3" = "R&B/Blues", "4" = "Classic Rock",
  "5" = "Classical", "6" = "Contemporary Pop", "7" = "Contemporary Rock", "8" = "Country",
  "9" = "Easy Listening", "10" = "Folk", "11" = "Gospel", "12" = "Heavy Metal",
  "13" = "Jazz", "14" = "Latin", "15" = "Musicals", "16" = "New Age",
  "17" = "Oldies", "18" = "Opera", "19" = "Rap/Hip Hop", "20" = "Reggae"
)

cat("Loading model input...\n")
out_stem <- Sys.getenv("PA_OUT_STEM", "m19_mode_interaction")
cat("Input:", Sys.getenv("PA_INPUT", "dta/analysis_model_input_imputed.dta"),
    "| output stem:", out_stem, "\n")

df_long <- read_dta(Sys.getenv("PA_INPUT", "dta/analysis_model_input_imputed.dta")) |>
  mutate(
    id = as.factor(id),
    genre_id = as.factor(genre_id),
    genre_name = genre_names[as.character(genre_id)],
    engagement_state = factor(
      as.integer(engagement_state),
      levels = 1:4,
      labels = c("Neither", "ListenOnly", "LikeOnly", "Both")
    ),
    race5 = factor(
      as.integer(race5),
      levels = 1:5,
      labels = c("White", "Black", "Hispanic", "Asian", "Other/Mixed")
    ),
    platform = factor(
      as.integer(platform),
      levels = 1:5,
      labels = c("Free Recall", "Spotify", "iTunes", "Winamp", "Other")
    ),
    assisted_d = as.integer(platform != "Free Recall")
  ) |>
  # the fit never saw the empty Other level; drop it or posterior_epred dies
  mutate(platform = droplevels(platform))
stopifnot(!any(is.na(df_long$genre_name)))

# Educational prestige: College Preference Ratio, P(likes | BA+) / P(likes | HS or less)
prest <- readRDS("rds/ame_genre_constrained.rds") |>
  select(genre_name, ratio_col)
stopifnot(nrow(prest) == 20)

p_mean <- mean(prest$ratio_col)
prest <- prest |> mutate(prestige_c = ratio_col - p_mean)

# Genre popularity from the baseline fit (post_m1_genre_popularity.R)
pop <- read.csv("cache/m1_genre_popularity.csv") |>
  select(genre_name, pop_med)
stopifnot(nrow(pop) == 20)

pop_mean <- mean(pop$pop_med)
pop <- pop |> mutate(popularity_c = pop_med - pop_mean)

df_long <- df_long |>
  left_join(prest |> select(genre_name, prestige_c), by = "genre_name") |>
  left_join(pop |> select(genre_name, popularity_c), by = "genre_name")
stopifnot(!any(is.na(df_long$prestige_c)), !any(is.na(df_long$popularity_c)))

cat("Prestige (College Preference Ratio): mean", round(p_mean, 3),
    "| range", paste(round(range(prest$ratio_col), 2), collapse = " to "), "\n")
cat("Popularity: mean", round(pop_mean, 3),
    "| range", paste(round(range(pop$pop_med), 2), collapse = " to "), "\n")
cat("Sample size:", nrow(df_long), "rows across", n_distinct(df_long$id), "respondents.\n")
cat("Assisted respondents:", n_distinct(df_long$id[df_long$assisted_d == 1]), "\n")
stopifnot(is.factor(df_long$race5), is.factor(df_long$platform))

n_cpus <- as.integer(Sys.getenv("SLURM_CPUS_PER_TASK",
                                unset = as.integer(Sys.getenv("NSLOTS", unset = 16))))
n_chains <- 4
threads_per_chain <- max(1, floor(n_cpus / n_chains))
cat("CPUs:", n_cpus, "| chains:", n_chains, "| threads/chain:", threads_per_chain, "\n")

# Model 19's restricted structure (arts and education slopes in the
# overclaiming and consistent-engagement equations, intercepts only for
# underclaiming) plus the three mode interaction tiers, terms written
# explicitly so the expansion adds nothing beyond the list above. Random
# effects are appended per equation exactly as in Model 19.
mode_terms <- paste(
  "child_arts + popularity_c + child_arts:popularity_c",
  "educ2 + prestige_c + educ2:prestige_c",
  "assisted_d",
  "child_arts:assisted_d + educ2:assisted_d",
  "popularity_c:assisted_d + prestige_c:assisted_d",
  "child_arts:popularity_c:assisted_d + educ2:prestige_c:assisted_d",
  sep = " + "
)

f_listen <- as.formula(paste(
  "muListenOnly ~", mode_terms, "+ (1 | id) + (1 | genre_id)"))
f_like <- as.formula(paste(
  "muLikeOnly ~", mode_terms, "+ (1 | id) + (1 + child_arts + educ2 | genre_id)"))
f_both <- as.formula(paste(
  "muBoth ~", mode_terms, "+ (1 | id) + (1 + child_arts + educ2 | genre_id)"))

bf_mode_ints <- bf(engagement_state ~ 1, f_listen, f_like, f_both)

priors_mode_ints <- c(
  prior(normal(0, 1.5), class = "b", dpar = "muListenOnly"),
  prior(normal(0, 1.5), class = "b", dpar = "muLikeOnly"),
  prior(normal(0, 1.5), class = "b", dpar = "muBoth"),
  prior(normal(0, 2), class = "Intercept", dpar = "muListenOnly"),
  prior(normal(0, 2), class = "Intercept", dpar = "muLikeOnly"),
  prior(normal(0, 2), class = "Intercept", dpar = "muBoth"),
  prior(exponential(1), class = "sd", dpar = "muListenOnly"),
  prior(exponential(1), class = "sd", dpar = "muLikeOnly"),
  prior(exponential(1), class = "sd", dpar = "muBoth"),
  prior(lkj(2), class = "cor")
)

dir.create("rds", showWarnings = FALSE)
dir.create("cache", showWarnings = FALSE)

cat("Sampling Model 19 + mode interactions via cmdstanr...\n")
fit <- brm(
  formula = bf_mode_ints,
  data = df_long,
  family = categorical(link = "logit", refcat = "Neither"),
  prior = priors_mode_ints,
  chains = n_chains,
  cores = n_chains,
  threads = threading(threads_per_chain),
  iter = 4000,
  warmup = 1500,
  seed = 6114,
  backend = "cmdstanr",
  control = list(adapt_delta = 0.98, max_treedepth = 14),
  file = file.path("rds", paste0("model_brms_", out_stem)),
  file_refit = "always"
)

print(summary(fit))

sink(paste0("cache/diagnostics_", out_stem, ".txt"))
cat("== Model 19 + recall-mode interaction tiers (Free Recall vs Assisted) ==\n")
print(max(rhat(fit)))
cat("min bulk ESS ratio:", min(neff_ratio(fit)), "\n")
cat("Divergences:", sum(nuts_params(fit, "divergent__")$Value != 0), "\n")
cat("Max treedepth hits:", sum(nuts_params(fit, "treedepth__")$Value >= 14), "\n")
sink()
cat(readLines(paste0("cache/diagnostics_", out_stem, ".txt")), sep = "\n")

# Group-specific effects and the mode difference in each slope.
# brms orders interaction names by variable position in the formula, so try
# both orders at every level.
dr <- as_draws_df(fit)
rng_prest <- diff(range(prest$ratio_col))
rng_pop <- diff(range(pop$pop_med))

find_col <- function(st, ...) {
  pieces <- c(...)
  cands <- c(paste0("b_", st, "_", paste(pieces, collapse = ":")),
             paste0("b_", st, "_", paste(rev(pieces), collapse = ":")))
  cands <- cands[cands %in% names(dr)]
  if (!length(cands)) stop("no column for ", st, ": ", paste(pieces, collapse = ":"))
  cands[1]
}

rows <- lapply(c("muListenOnly", "muLikeOnly", "muBoth"), function(st) {
  bind_rows(lapply(
    list(list(v = "child_arts", m = "popularity_c", rng = rng_pop, mname = "popularity"),
         list(v = "educ2", m = "prestige_c", rng = rng_prest, mname = "prestige (CPR)")),
    function(spec) {
      v <- spec$v; m <- spec$m
      b_v    <- dr[[find_col(st, v)]]
      b_vm   <- dr[[find_col(st, v, m)]]
      b_va   <- dr[[find_col(st, v, "assisted_d")]]
      b_vma  <- dr[[find_col(st, v, m, "assisted_d")]]
      slope_fr <- b_v
      slope_as <- b_v + b_va
      data.frame(
        State = gsub("^mu", "", st),
        Exposure = v, Moderator = spec$mname,
        slope_free_recall = round(mean(slope_fr), 3),
        slope_assisted = round(mean(slope_as), 3),
        # the three-way coefficient is the mode difference in the slope
        diff_slope = round(mean(b_vma), 3),
        diff_CrI_2.5 = round(quantile(b_vma, 0.025), 3),
        diff_CrI_97.5 = round(quantile(b_vma, 0.975), 3),
        p_diff = round(2 * min(mean(b_vma <= 0), mean(b_vma >= 0)), 4),
        multiplier_fr_across_moderator_range = round(exp(mean(b_vm) * spec$rng), 3),
        multiplier_as_across_moderator_range =
          round(exp((mean(b_vm) + mean(b_vma)) * spec$rng), 3)
      )
    }
  ))
})

res <- bind_rows(rows)
write.csv(res, paste0("cache/", out_stem, "_test.csv"), row.names = FALSE)
cat("\n===== MODE INTERACTION TEST: FREE RECALL vs ASSISTED (slope differences) =====\n")
print(res)
cat("Saved cache/", out_stem, "_test.csv\n", sep = "")

cat("Computing WAIC...\n")
waic_res <- waic(fit)
saveRDS(waic_res, file.path("rds", paste0("waic_", out_stem, ".rds")))
fit$criteria$waic <- waic_res
saveRDS(fit, file.path("rds", paste0("model_brms_", out_stem, ".rds")))
cat("Done: rds/model_brms_", out_stem, ".rds\n", sep = "")
