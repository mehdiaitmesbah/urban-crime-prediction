# Analyse prédictive de la criminalité urbaine aux États-Unis

Projet réalisé individuellement dans le cadre de mon Master 2 en économie appliquée à Université Paris Cité.

L’objectif était de prédire le taux de crimes violents dans les communautés américaines à partir de données socio-économiques et démographiques, en comparant différentes méthodes de Machine Learning sous R.

Je me suis notamment intéressé à l’apport de la régularisation, de la sélection de variables et de la modélisation des relations non linéaires sur les performances prédictives.

[Script R](scripts/crime_prediction.R) · [Résultats des modèles](resultats/test_externe.csv) · [Validation interne](resultats/validation_interne.csv) · [Visualisation](resultats/effet_revenu.pdf)

## Données

Les données proviennent du jeu de données *Communities and Crime*, disponible sur le UCI Machine Learning Repository.

| Caractéristique | Description |
|---|---|
| Nombre d’observations | 1 494 |
| Nombre de colonnes | 128 |
| Variables prédictives disponibles | 122 |
| Variables explicatives initialement retenues | 17 |
| Échantillon de développement | 1 200 observations |
| Échantillon de test externe | 294 observations |
| Variable cible | ViolentCrimesPerPop |

La variable cible représente le taux de crimes violents pour 100 000 habitants, normalisé entre 0 et 1.

[Source des données](https://archive.ics.uci.edu/dataset/183/communities+and+crime) · [Dictionnaire des variables](data/communities.names)

## Méthodologie

### 1. Analyse exploratoire et préparation des données

- Analyse exploratoire des données (EDA).
- Identification des valeurs manquantes.
- Statistiques descriptives et analyse des corrélations de Pearson.
- Étude de la multicolinéarité et sélection des variables explicatives.
- Création de variables artificielles pour étudier la sensibilité des modèles au bruit et à la redondance.

### 2. Modélisation prédictive

Afin de comparer les performances et la complexité des modèles, j’ai étudié plusieurs approches de régression supervisée.

- Régression linéaire multiple (OLS).
- Sélection exhaustive des variables (Best Subset Selection).
- Sélection ascendante et descendante (Forward et Backward Selection).
- Régression Lasso (régularisation L1).
- Régression Ridge (régularisation L2).
- Régression polynomiale.
- B-splines et splines naturelles.

### 3. Validation et évaluation des modèles

L’échantillon de développement a été divisé en deux sous-ensembles de 900 observations pour l’apprentissage et de 300 observations pour la validation interne.

Les méthodes suivantes ont été mobilisées au cours de l’analyse.

- Validation croisée à 10 plis (K-Fold Cross-Validation).
- Leave-One-Out Cross-Validation (LOOCV).
- Bootstrap avec 20 640 rééchantillonnages.
- Optimisation des hyperparamètres de régularisation.
- Sélection de modèles selon le critère BIC.
- Évaluation hors échantillon (Out-of-Sample).

Les performances prédictives ont été mesurées à l’aide de trois métriques : RMSE, MAE et R².

La sélection initiale des 17 variables ayant porté sur les 1 200 observations, les résultats de validation interne restent exploratoires. L’évaluation finale repose sur un échantillon externe de 294 observations.

## Résultats

Après réentraînement sur les 1 200 observations de développement, les modèles ont été évalués sur l’échantillon externe.

| Modèle | RMSE | MAE | R² |
|---|---:|---:|---:|
| Régression linéaire multiple | 0,1386 | 0,0944 | 0,6123 |
| Best Subset Selection | 0,1385 | 0,0948 | 0,6126 |
| Forward Selection | 0,1385 | 0,0948 | 0,6126 |
| Backward Selection | 0,1385 | 0,0948 | 0,6126 |
| Lasso | 0,1412 | 0,0971 | 0,5974 |
| Ridge | 0,1401 | 0,0976 | 0,6037 |
| Régression linéaire restreinte | 0,1383 | **0,0936** | 0,6140 |
| Régression polynomiale | 0,1385 | 0,0945 | 0,6130 |
| B-spline | 0,1389 | 0,0943 | 0,6106 |
| Spline naturelle | **0,1382** | 0,0942 | **0,6143** |

La spline naturelle présente les meilleures performances en matière de RMSE et de R², avec un coefficient de détermination de 0,6143 sur les données de test.

Toutefois, la régression linéaire restreinte atteint des performances très proches et présente la meilleure MAE.

Au regard de ces résultats, je privilégierais le modèle linéaire restreint lorsque l’interprétabilité est prioritaire, compte tenu du faible gain de précision apporté par la spline naturelle.

[Consulter les résultats détaillés](resultats/test_externe.csv)

## Limites de l’analyse

Les données utilisées sont issues du recensement américain de 1990, de l’enquête LEMAS de 1990 et des statistiques de criminalité du FBI de 1995.

L’ancienneté des données et les biais potentiels liés aux caractéristiques socio-démographiques limitent la généralisation des résultats. Les relations statistiques observées ne permettent pas d’établir de liens de causalité ni d’évaluer le risque individuel.

## Environnement technique

- **Langage** — R
- **Environnement de développement** — RStudio
- **Bibliothèques** — glmnet, leaps, splines, stats
- **Machine Learning** — Supervised Learning, Feature Selection, Regularization, Hyperparameter Tuning, Cross-Validation
- **Évaluation** — RMSE, MAE, R², BIC

## Reproduire l’analyse

Installer les bibliothèques nécessaires depuis la console R.

```r
install.packages(c("glmnet", "leaps"))
```

Depuis le dossier principal du projet, exécuter le script.

```r
source("scripts/crime_prediction.R")
```

Les tableaux de résultats et le graphique sont automatiquement générés dans le dossier `resultats/`.

Les versions de R et des bibliothèques utilisées sont disponibles dans [session.txt](resultats/session.txt).

## À propos de cette version

Le script publié reprend mon travail universitaire avec plusieurs améliorations méthodologiques concernant la standardisation, le calcul des résidus et l’évaluation hors échantillon. Ces modifications expliquent certains écarts avec les résultats du rapport initial.