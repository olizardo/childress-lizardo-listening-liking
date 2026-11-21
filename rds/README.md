# rds/ layout (2026-11-21)

`rds/` at the top level holds only what the paper's primary analysis needs:

- `model_brms_{m1_corrected_v2,m4_corrected,m11_educarts_liking,m19_poparts_eduprestige}_imp.rds` — the four paper fits on the **imputed sample** (1,645 respondents / 32,431 dyads; race recode plus one-draw imputation of income and parental education). This is the sample every reported number now comes from.
- The matching four `waic_*_imp.rds` objects.
- `ame_genre_constrained.rds` — the College Preference Ratio by genre (data-level, rebuilt on the imputed input).

`rds/original_sample_1450/` holds every fit and WAIC object estimated on the **original 1,450-respondent sample** (before the 2026-11-20 race recode and the imputation): the complete-case M1 v2, M4 and M8 fits, all complete-case WAIC objects, and LOO objects. These back the superseded model-comparison ladder (`make_table5_fit_comparison.R`) and nothing in the current manuscript. They stay because the fits themselves are not rerun for retired models.

Fitting a retired model again writes its output to the top level or the path in its own script; move it here afterwards if it is estimated on the old input.
