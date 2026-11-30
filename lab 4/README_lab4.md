# Decision Aid for Personalized Patient Care LAB 4 — Clustering & Fuzzy Inference Pipeline

## Overview
This repository/module implements a data-driven clinical decision-aid workflow for mechanical ventilation **weaning** assessment in Intensive Care Unit (ICU) patients. The pipeline combines **unsupervised hierarchical clustering**, **prototype (centroid) extraction and denormalization**, **distributional/percentile analysis**, and **interpretable Fuzzy Rule-Based Systems (FRBS)** to identify clinically meaningful patient subgroups and support explainable weaning predictions.

Developed within the *Decision Aid for Personalized Patient Care* coursework at **Politecnico di Torino** (M.Sc. in Biomedical Engineering — eHealth Track).

---

## Repository & Workflow Structure

```text
progetto_weaning/
│
├── 01_dati/
│   ├── dataset_weaning_D_denorm.xlsx          # Normalized & denormalized datasets (DATASET_Step3d, DATASET_Step3d_denorm, LEGEND)
│   └── dataset_weaning_prova.xlsx            # Reference workbook containing original raw values (DATASET_V1) for min-max scaling
│
├── 02_clustering/
│   ├── LAB4_3.m                              # Hierarchical clustering, dendrogram cutting, modal centroid calculation & denormalization
│   ├── PatientClustersD_n15_neighbor1.mat    # Input patient cluster assignments from prior partitioning step
│   ├── Clusters<C>_class<Y>_nclust=<K>.mat   # Saved sub-cluster assignments
│   ├── Centroidi_norm_cluster<C>_class<Y>.mat   # Normalized modal centroids
│   └── Centroidi_denorm_cluster<C>_class<Y>.mat # Denormalized centroids in clinical units
│
├── 03_fuzzy_analisi/
│   └── Fuzzy.m                               # Exploratory statistical analysis (boxplots, histograms, percentiles) on denormalized features
│
├── 04_fuzzy_toolbox/
│   ├── bestfeat.docx                         # Selected cluster features and membership function (MF) parameter specifications
│   └── membership_function.fis               # MATLAB Fuzzy Logic Toolbox inference system definition
│
└── 05_output_figure/                         # Generated dendrograms, boxplots, and distribution plots
```

---

## Pipeline Steps

### 1. Subgroup Extraction & Hierarchical Clustering (`LAB4_3.m`)
* **Input:** Pre-computed patient cluster assignments (`patient_clusters` from `PatientClustersD_n15_neighbor1.mat`) and normalized clinical feature tables (`DATASET_Step3d`).
* **Subgroup Stratification:** Extracts patient subsets for target clusters (e.g., **Cluster 15**, **Cluster 6**, **Cluster 14**) using cluster-specific discriminative features and separates them by weaning outcome (`class = 1` vs. `class = 0`).
* **Agglomerative Clustering:** Computes hierarchical trees via `linkage(..., 'complete', 'cityblock')` and supports interactive or automated dendrogram cutting (`maxclust = nclust`) to refine homogeneous clinical sub-phenotypes.

### 2. Modal Centroid Extraction & Denormalization (`LAB4_3.m`)
* **Prototype Computation:** Computes representative sub-cluster profiles using the column-wise statistical **mode** across normalized features.
* **Clinical Denormalization:** Maps normalized centroids back to physical/clinical units via inverse min-max scaling derived from the original dataset:
  $$x_{\text{denorm}} = x_{\text{norm}} \cdot (x_{\max} - x_{\min}) + x_{\min}$$

### 3. Distributional & Percentile Analysis (`Fuzzy.m`)
* Analyzes feature distributions on the denormalized dataset (`DATASET_Step3d_denorm`) using boxplots, histograms, and empirical percentiles (`prctile`) to guide the definition of clinically grounded linguistic intervals.

### 4. Interpretable Fuzzy Inference (`membership_function.fis` & `bestfeat.docx`)
* Translates the selected cluster features and empirical thresholds/centroids into trapezoidal (`trapmf`) and triangular (`trimf`) membership functions within the **MATLAB Fuzzy Logic Toolbox**.
* *Note:* Input membership functions for `CPC`, `PT_min_value`, and `heart_rate_min_value`, as well as range calibration for `hemoglobin_min_value`, are finalized iteratively alongside `bestfeat.docx`.

---

## Requirements & How to Run

### Prerequisites
* **MATLAB** (tested with R2023b / R2024a)
* **Statistics and Machine Learning Toolbox** (`linkage`, `dendrogram`, `cluster`, `prctile`)
* **Fuzzy Logic Toolbox** (for inspecting and simulating `membership_function.fis`)

### Execution Steps
1. Place the `.mat` and `.xlsx` input files in your MATLAB working directory (or update the configuration paths at the top of `LAB4_3.m`).
2. Run **`LAB4_3.m`** to generate sub-cluster assignments, dendrogram plots, and normalized/denormalized centroid `.mat` files for the chosen `clust`, `class_val`, and `nclust`.
3. Run **`Fuzzy.m`** to inspect feature distributions and percentile cutoffs on `dataset_weaning_D_denorm.xlsx`.
4. Open **`membership_function.fis`** in MATLAB's Fuzzy Logic Designer (`fuzzyLogicDesigner('membership_function.fis')`) to inspect or refine membership functions and inference rules.
