# Criminalité violente aux États-Unis | M2 Économie appliquée, Université Paris Cité
# Projet individuel réalisé par Mehdi Aït-Mesbah.
# Version révisée. Lancer depuis la racine avec Rscript scripts/crime_prediction.R
# Installation unique dans R : install.packages(c("glmnet", "leaps"))
# La cible est un taux normalisé entre 0 et 1 à l'échelle d'une communauté.
# Les associations observées sur ces données historiques ne sont pas causales.

for (pkg in c("glmnet", "leaps")) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    stop("Package manquant. Exécuter install.packages('", pkg, "')")
  }
}
library(splines)
args_file <- grep("^--file=", commandArgs(), value = TRUE)
script <- if (sys.nframe() > 0) sys.frame(1)$ofile else NULL
if (is.null(script) && length(args_file)) script <- sub("^--file=", "", args_file[1])
here <- if (is.null(script)) getwd() else dirname(normalizePath(script))
folders <- c(file.path(here, "../data"), file.path(here, "data"), here, "data", ".")
inputs <- c("for_student_G1.data", "out_of_sample.data", "communities.names")
found <- vapply(folders, function(p) all(file.exists(file.path(p, inputs))), logical(1))
if (!any(found)) stop("Placer les trois fichiers sources dans data/ ou à côté du script.")
data_dir <- normalizePath(folders[which(found)[1]])
root <- if (basename(data_dir) == "data") dirname(data_dir) else data_dir
output <- file.path(root, "resultats")
dir.create(output, showWarnings = FALSE)
save_table <- function(x, name) {
  write.csv(x, file.path(output, paste0(name, ".csv")), row.names = FALSE)
}

# 1. Les 17 prédicteurs et les contrôles sont ceux du rapport initial.
# Leur choix historique précède cette réanalyse. Le test externe reste séparé.
definitions <- readLines(file.path(data_dir, "communities.names"), warn = FALSE,
                         encoding = "latin1")
columns <- sub("^@attribute[[:space:]]+([^[:space:]]+).*", "\\1",
               grep("^@attribute", definitions, value = TRUE))
target <- "ViolentCrimesPerPop"
features <- c("PctVacantBoarded", "pctWPubAsst", "PctHousOwnOcc", "agePct12t29",
              "PopDens", "TotalPctDiv", "PctUsePubTrans", "NumStreet",
              "PctNotSpeakEnglWell", "medIncome", "pctWInvInc", "racepctblack",
              "PctKids2Par", "PctHousNoPhone", "PctUnemployed", "PctPopUnderPov", "PctIlleg")
read_sample <- function(filename) {
  raw <- read.csv(file.path(data_dir, filename), header = FALSE, na.strings = c("?", "NA"))
  stopifnot(length(columns) == 128L, ncol(raw) == length(columns), !anyDuplicated(columns))
  names(raw) <- columns
  selected <- raw[c(features, target)]
  if (!all(is.finite(as.matrix(selected)))) {
    stop("Valeur manquante ou non finie parmi les variables utilisées dans ", filename)
  }
  selected
}
development <- read_sample(inputs[1])
set.seed(123)
idx <- sample.int(nrow(development), floor(0.75 * nrow(development)))
training <- development[idx, ]
validation <- development[-idx, ]
message("Apprentissage interne : ", nrow(training), " / validation : ", nrow(validation))

scores <- function(actual, predicted) {
  predicted <- as.numeric(predicted)
  stopifnot(length(actual) == length(predicted), all(is.finite(predicted)))
  errors <- actual - predicted
  c(RMSE = sqrt(mean(errors^2)), MAE = mean(abs(errors)),
    R2 = 1 - sum(errors^2) / sum((actual - mean(actual))^2))
}
evaluate <- function(actual, predictions) {
  metrics <- t(vapply(predictions, function(p) scores(actual, p), numeric(3)))
  data.frame(modele = names(predictions), metrics, row.names = NULL)
}
stats <- data.frame(variable = names(training), moyenne = sapply(training, mean),
                    ecart_type = sapply(training, sd), minimum = sapply(training, min),
                    maximum = sapply(training, max),
                    correlation_cible = cor(training, training[[target]])[, 1])
save_table(stats, "statistiques_apprentissage")

# 2. Diagnostic de la régression linéaire sur le seul sous-échantillon d'apprentissage.
baseline <- lm(reformulate(features, target), data = training)
y_train <- training[[target]]
print(scores(y_train, fitted(baseline)))
design <- model.matrix(baseline)
n <- nrow(training)
folds <- function(n) sample(rep(1:10, length.out = n))
fold_id <- folds(n)
cv_pred <- numeric(n)
for (k in 1:10) {
  held <- fold_id == k
  fit <- lm.fit(design[!held, ], y_train[!held])
  cv_pred[held] <- design[held, ] %*% fit$coefficients
}
# Formule exacte des prédictions leave-one-out pour les moindres carrés.
loo_pred <- y_train - residuals(baseline) / (1 - hatvalues(baseline))
# Bootstrap hors sac. La valeur du script initial est conservée.
B <- 20640L
boot_rmse <- replicate(B, {
  draw <- sample.int(n, replace = TRUE)
  oob <- setdiff(seq_len(n), draw)
  fit <- lm.fit(design[draw, ], y_train[draw])
  scores(y_train[oob], design[oob, ] %*% fit$coefficients)[["RMSE"]]
})
save_table(data.frame(methode = c("Apprentissage", "CV 10 plis", "LOOCV", "Bootstrap hors sac"),
                      RMSE = c(scores(y_train, fitted(baseline))["RMSE"],
                               scores(y_train, cv_pred)["RMSE"], scores(y_train, loo_pred)["RMSE"],
                               mean(boot_rmse))), "diagnostic_lineaire")

# 3. Expérience pédagogique sur le bruit. Les colonnes artificielles restent
# dans cette expérience, car elles ne sont pas observées dans le jeu externe.
set.seed(12)
augmented <- training[features]
augmented$noise1 <- runif(n, -1, 1)
augmented$noise2 <- runif(n, -1, 1)
selection_methods <- c("exhaustive", "forward", "backward")
select_terms <- function(x, y, method) {
  search <- leaps::regsubsets(x = as.matrix(x), y = y, nvmax = ncol(x), method = method)
  info <- summary(search)
  size <- which.min(info$bic)
  list(terms = names(coef(search, size))[-1],
       path = data.frame(methode = method, taille = seq_along(info$bic),
                         BIC = info$bic, R2_ajuste = info$adjr2))
}
noise_test <- lapply(selection_methods, function(m) select_terms(augmented, y_train, m))
save_table(do.call(rbind, lapply(noise_test, function(s) s$path)), "selection_avec_bruit")
augmented$copy1 <- augmented$PctIlleg + rnorm(n, sd = 0.1)
augmented$copy2 <- augmented$medIncome + rnorm(n, sd = 0.1)
save_table(data.frame(variable = names(augmented), cor(augmented)), "correlations_avec_bruit")
# glmnet estime sa standardisation dans chaque ajustement et renvoie des
# coefficients sur l'échelle d'origine. predict reçoit les données brutes.
regularize <- function(x, y, alpha, fold) {
  glmnet::cv.glmnet(as.matrix(x), y, alpha = alpha, foldid = fold,
                    standardize = TRUE, type.measure = "mse")
}
penalties <- c(Lasso = 1, Ridge = 0)
noise_coefs <- lapply(penalties, function(a) {
  fit <- regularize(augmented, y_train, a, fold_id)
  as.matrix(coef(fit, s = "lambda.1se"))[, 1]
})
save_table(data.frame(variable = names(noise_coefs$Lasso), noise_coefs), "coefficients_avec_bruit")

# 4. Même protocole pour la validation interne puis le réajustement final.
# La taille des sous-modèles est choisie par BIC sur les données d'ajustement.
controls <- c("PctIlleg", "PctKids2Par", "NumStreet", "TotalPctDiv",
              "PctNotSpeakEnglWell", "agePct12t29", "pctWInvInc", "racepctblack")
fit_models <- function(d, fold) {
  x <- d[features]
  y <- d[[target]]
  models <- list(Lineaire = lm(reformulate(features, target), data = d))
  for (m in selection_methods) {
    selected <- select_terms(x, y, m)
    models[[m]] <- lm(reformulate(selected$terms, target), data = d)
  }
  for (m in names(penalties)) models[[m]] <- regularize(x, y, penalties[[m]], fold)
  # Les nœuds et les bornes sont estimés sur d puis réutilisés par predict.lm.
  knots_bs <- quantile(d$medIncome, seq(0.1, 0.9, length.out = 5))
  knots_ns <- quantile(d$medIncome, c(0.275, 0.5, 0.725))
  bounds <- quantile(d$medIncome, c(0.05, 0.95))
  income_terms <- c(Lineaire_restreint = "medIncome",
                    Polynome = "poly(medIncome, 3, raw = TRUE)",
                    Spline_B = "bs(medIncome, knots = knots_bs)",
                    Spline_naturelle = "ns(medIncome, knots = knots_ns, Boundary.knots = bounds)")
  for (m in names(income_terms)) {
    formula <- reformulate(c(income_terms[[m]], controls), target)
    models[[m]] <- lm(formula, data = d)
  }
  models
}
predict_models <- function(models, new_data) {
  x <- new_data[features]
  lapply(models, function(fit) {
    if (inherits(fit, "cv.glmnet")) {
      return(as.numeric(predict(fit, newx = as.matrix(x), s = "lambda.1se")))
    }
    as.numeric(predict(fit, newdata = x))
  })
}
internal <- fit_models(training, fold_id)
validation_scores <- evaluate(validation[[target]], predict_models(internal, validation))
save_table(validation_scores, "validation_interne")
print(validation_scores)
set.seed(123)
final <- fit_models(development, folds(nrow(development)))
save_table(data.frame(modele = names(penalties),
                      lambda_min = sapply(final[names(penalties)], function(f) f$lambda.min),
                      lambda_1se = sapply(final[names(penalties)], function(f) f$lambda.1se)),
           "regularisation")
coefficients_final <- lapply(names(final), function(m) {
  fit <- final[[m]]
  b <- if (inherits(fit, "cv.glmnet")) as.matrix(coef(fit, s = "lambda.1se"))[, 1] else coef(fit)
  data.frame(modele = m, terme = names(b), coefficient = unname(b))
})
save_table(do.call(rbind, coefficients_final), "coefficients_finaux")

# 5. Comparaison des courbes à caractéristiques constantes.
income <- seq(min(development$medIncome), max(development$medIncome), length.out = 200)
grid <- as.data.frame(lapply(development[features], function(x) rep(mean(x), length(income))))
grid$medIncome <- income
curves <- predict_models(final[c("Lineaire_restreint", "Polynome", "Spline_B", "Spline_naturelle")], grid)
pdf(file.path(output, "effet_revenu.pdf"), width = 8, height = 5)
colors <- c("#375D81", "#A54514", "#745495", "#00735B")
matplot(income, do.call(cbind, curves), type = "l", col = colors, lwd = 2, lty = 1:4,
        xlab = "Revenu médian normalisé", ylab = "Taux de crimes violents prédit (normalisé)")
legend("topleft", c("Linéaire", "Polynôme cubique", "B-spline", "Spline naturelle"),
       col = colors, lty = 1:4, lwd = 2, bty = "n")
invisible(dev.off())

# 6. Test externe après réajustement sur les 1 200 observations.
external <- read_sample(inputs[2])
external_scores <- evaluate(external[[target]], predict_models(final, external))
message("Test externe : ", nrow(external), " observations")
print(external_scores)
save_table(external_scores, "test_externe")
writeLines(capture.output(sessionInfo()), file.path(output, "session.txt"))
