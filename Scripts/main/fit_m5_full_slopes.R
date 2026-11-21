#' @title CORRECTED: Bayesian Categorical Model, Full Crossed Random Slopes (Model 5)
#' @description Model 5 refit on the corrected data.
#'   Changes relative to run_brms_slopes_refit.R:
#'   (1) Data from dta/analysis_model_input.dta (rebuilt genre_final, NA-safe
#'       listening; see Scripts/main/prep_model_input.R) instead of the corrupt
#'       analysis_time_CCC.dta.
#'   (2) Output names carry the _corrected suffix.
#'   Output: rds/model_brms_m5_corrected.rds + rds/waic_m5_corrected.rds

library(cmdstanr)
library(brms)
library(haven)
library(dplyr)

cmdstanr::set_cmdstan_path("~/.cmdstan/cmdstan-2.33.1")

cat("Loading corrected model input...\n")
# Imputed-sample support (2026-11-21): PA_INPUT / PA_OUT_STEM follow the
# pattern of fit_m1_baseline.R; defaults select the imputed sample.
stem <- Sys.getenv("PA_OUT_STEM", "m5_corrected_imp")
sfx <- if (grepl("_imp$", stem)) "_imp" else ""

df_long <- read_dta(Sys.getenv("PA_INPUT", "dta/analysis_model_input_imputed.dta"))
df_long$id <- as.factor(df_long$id)
df_long$genre_id <- as.factor(df_long$genre_id)
df_long$engagement_state <- factor(
  as.integer(df_long$engagement_state),
  levels = 1:4,
  labels = c("Neither", "ListenOnly", "LikeOnly", "Both")
)
# Categorical predictors entered as factors (matching the legacy run_brms.R
# specification); bug fix 2026-11-12 -- race5 and platform previously entered
# as numeric codes in the corrected fits.
df_long$race5 <- factor(as.integer(df_long$race5), levels = 1:5,
                        labels = c("White", "Black", "Hispanic", "Asian", "Other/Mixed"))
df_long$platform <- factor(as.integer(df_long$platform), levels = 1:5,
                           labels = c("Free Recall", "Spotify", "iTunes", "Winamp", "Other"))

cat("Sample size:", nrow(df_long), "rows across", n_distinct(df_long$id), "respondents.\n")
stopifnot(is.factor(df_long$race5), is.factor(df_long$platform))  # response coding guard: race5/platform must be factors

n_cpus <- as.integer(Sys.getenv("SLURM_CPUS_PER_TASK",
                                unset = as.integer(Sys.getenv("NSLOTS", unset = 16))))
n_chains <- 4
threads_per_chain <- max(1, floor(n_cpus / n_chains))
cat("CPUs:", n_cpus, "| chains:", n_chains, "| threads/chain:", threads_per_chain, "\n")

bf_slopes <- bf(
  engagement_state ~ educ2 + parent_educ + child_arts + agecat + female + income + race5 + platform +
    (1 | id) +
    (1 + child_arts | genre_id)
)

priors_slopes <- c(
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

cat("Sampling Model 5 (corrected) via cmdstanr...\n")
fit <- brm(
  formula = bf_slopes,
  data = df_long,
  family = categorical(link = "logit", refcat = "Neither"),
  prior = priors_slopes,
  chains = n_chains,
  cores = n_chains,
  threads = threading(threads_per_chain),
  iter = 4000,
  warmup = 1500,
  seed = 9051,
  backend = "cmdstanr",
  control = list(adapt_delta = 0.97, max_treedepth = 13),
  file = "rds/model_brms_m5_corrected",
  file_refit = "always"
)

print(summary(fit))

cat("Computing WAIC...\n")
waic_res <- waic(fit)
saveRDS(waic_res, paste0("rds/waic_", stem, ".rds"))
fit$criteria$waic <- waic_res
saveRDS(fit, paste0("rds/model_brms_", stem, ".rds"))
cat("Done: rds/model_brms_m5_corrected.rds\n")
