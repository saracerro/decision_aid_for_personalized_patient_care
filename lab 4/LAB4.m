clc;
clear;
close all;

%% === 1. CONFIGURAZIONE PERCORSI E PARAMETRI ===
clusters_mat_path = 'PatientClustersD_n15_neighbor1.mat'; % Aggiorna path se in altra cartella
dataset_file      = 'dataset_weaning_prova.xlsx';         % Oppure 'dataset_weaning_D_denorm.xlsx' se allinei i nomi foglio
sheet_norm        = 'DATASET_Step3d';
sheet_orig        = 'DATASET_V1';                          % Verifica il nome del foglio originale nel file Excel in uso
cols_to_denorm    = 4:57;

nClust_total      = 22;

% Parametri per analisi gerarchica e centroidi
clust             = 15;   % Cluster di partenza (es. 15, 6, 14)
class_val         = 1;    % Classe target (es. 1 o 0)
nclust_default    = 10;   % Numero di cluster predefinito se non si usa il loop interattivo
use_interactive   = true; % Imposta su false per usare direttamente nclust_default
save_outputs      = true; % Imposta su true per salvare .mat e figure

% Feature per ciascun cluster
feat_map = struct();
feat_map.c15 = {'MRH','NP','chloride_min_value','hemoglobin_min_value', ...
                'heart_rate_max_value','heart_rate_trend','respiratory_rate_trend', ...
                'mean_airway_pressure_max_value'};
feat_map.c6  = {'heart_rate_trend','mean_airway_pressure_max_value','sedation_days', ...
                'respiratory_rate_trend','CPC','PT_min_value', ...
                'heart_rate_min_value','tidal_volume_trend'};
feat_map.c14 = {'heart_rate_trend','mean_airway_pressure_min_value','sedatives', ...
                'sedation_days','pH_max_value','respiratory_rate_min_value', ...
                'PEEP_trend','tidal_volume_trend'};

%% === 2. CARICAMENTO DATASET E CONTEGGIO PAZIENTI PER CLUSTER ===
load(clusters_mat_path, 'patient_clusters');
dataset     = readtable(dataset_file, 'Sheet', sheet_norm);
dataset_var = dataset(:, 4:end-1);

num_patients = zeros(1, nClust_total);
for i = 1:nClust_total
    num_patients(i) = sum(patient_clusters == i);
end

[sorted_num_patients, sorted_indices_num_patients] = sort(num_patients, 'descend'); %#ok<ASGLU>

variabili15 = [{'subject_id','stay_id','ICU'}, feat_map.c15, {'class'}];
variabili6  = [{'subject_id','stay_id','ICU'}, feat_map.c6,  {'class'}];
variabili14 = [{'subject_id','stay_id','ICU'}, feat_map.c14, {'class'}];

Cluster15 = dataset(patient_clusters == 15, variabili15);
Cluster6  = dataset(patient_clusters == 6,  variabili6);
Cluster14 = dataset(patient_clusters == 14, variabili14);

Cluster15_1 = Cluster15(Cluster15.class == 1, :);
Cluster15_0 = Cluster15(Cluster15.class == 0, :);
Cluster14_1 = Cluster14(Cluster14.class == 1, :);
Cluster14_0 = Cluster14(Cluster14.class == 0, :);
Cluster6_1  = Cluster6(Cluster6.class == 1, :);
Cluster6_0  = Cluster6(Cluster6.class == 0, :); %#ok<NASGU>

if save_outputs
    save('Dataset_rid_Cluster6.mat',  'Cluster6');
    save('Dataset_rid_Cluster14.mat', 'Cluster14');
    save('Dataset_rid_Cluster15.mat', 'Cluster15');
end

%% === 3. CLUSTERING GERARCHICO SU CLUSTER E CLASSE SELEZIONATI ===
switch clust
    case 15
        sub_table = (class_val == 1) * Cluster15_1 + (class_val == 0) * Cluster15_0; %#ok<*BDLYN>
        if class_val == 1, sub_table = Cluster15_1; else, sub_table = Cluster15_0; end
        selected_feats = feat_map.c15;
    case 6
        if class_val == 1, sub_table = Cluster6_1;  else, sub_table = Cluster6_0;  end
        selected_feats = feat_map.c6;
    case 14
        if class_val == 1, sub_table = Cluster14_1; else, sub_table = Cluster14_0; end
        selected_feats = feat_map.c14;
    otherwise
        error('Cluster %d non supportato. Usa 15, 6 o 14.', clust);
end

X_dend = table2array(sub_table);
Dendogram = linkage(X_dend, 'complete', 'cityblock');

fig0 = figure;
dendrogram(Dendogram, 0, 'ColorThreshold');
title(sprintf('Dendrogramma iniziale - Cluster %d (Classe %d)', clust, class_val));

if use_interactive
    flag = 'n';
    while strcmpi(flag, 'n')
        nclust = input('Inserisci il numero di cluster desiderato (>= 2): ');
        if ~isnumeric(nclust) || isscalar(nclust) == 0 || nclust < 2 || nclust > size(Dendogram, 1) + 1
            warning('Inserisci un intero valido tra 2 e %d.', size(Dendogram, 1) + 1);
            continue;
        end

        fig1 = figure;
        cut_height = Dendogram(end - nclust + 2, 3);
        dendrogram(Dendogram, 0, 'ColorThreshold', cut_height);
        hold on;
        yline(cut_height, '--r', 'Taglio cluster');
        title(sprintf('Cluster %d | Classe %d | nclust = %d', clust, class_val, nclust));
        hold off;

        clusters = cluster(Dendogram, 'maxclust', nclust);
        flag = input('Il numero di cluster ci piace? (y/n): ', 's');

        if strcmpi(flag, 'y') && save_outputs
            fig_name  = sprintf('Dendrogram%d_class%d_nclust=%d.png', clust, class_val, nclust);
            mat_name  = sprintf('Clusters%d_class%d_nclust=%d.mat', clust, class_val, nclust);
            saveas(fig1, fig_name);
            save(mat_name, 'clusters');
        end

        if ishandle(fig1)
            close(fig1);
        end
    end
else
    nclust = nclust_default;
    clusters = cluster(Dendogram, 'maxclust', nclust);
    if save_outputs
        mat_name = sprintf('Clusters%d_class%d_nclust=%d.mat', clust, class_val, nclust);
        save(mat_name, 'clusters');
    end
end

if ishandle(fig0)
    close(fig0);
end

%% === 4. CALCOLO CENTROIDI NORMALIZZATI (MODA) ===
clusters_file = sprintf('Clusters%d_class%d_nclust=%d.mat', clust, class_val, nclust);
if exist(clusters_file, 'file')
    loaded_c = load(clusters_file, 'clusters');
    clusters = loaded_c.clusters;
end

nclust_eff = max(clusters);
Cl_feats   = sub_table(:, selected_feats);
Cl_array   = table2array(Cl_feats);

centroid_array = zeros(nclust_eff, numel(selected_feats));
for i = 1:nclust_eff
    idx_i = (clusters == i);
    if any(idx_i)
        centroid_array(i, :) = mode(Cl_array(idx_i, :), 1);
    else
        centroid_array(i, :) = NaN;
    end
end

centroid = array2table(centroid_array, 'VariableNames', selected_feats);
norm_centroids_file = sprintf('Centroidi_norm_cluster%d_class%d.mat', clust, class_val);

if save_outputs
    save(norm_centroids_file, 'centroid');
end

%% === 5. DENORMALIZZAZIONE CENTROIDI ===
if exist(norm_centroids_file, 'file')
    loaded_norm = load(norm_centroids_file, 'centroid');
    centroid = loaded_norm.centroid;
end

dataset_orig = readtable(dataset_file, 'Sheet', sheet_orig);
varNames_orig = dataset_orig.Properties.VariableNames;
varNames_feat = varNames_orig(cols_to_denorm);

min_val = min(dataset_orig{:, cols_to_denorm}, [], 1, 'omitnan');
max_val = max(dataset_orig{:, cols_to_denorm}, [], 1, 'omitnan');

min_tbl = array2table(min_val, 'VariableNames', varNames_feat);
max_tbl = array2table(max_val, 'VariableNames', varNames_feat);

centroid_denorm = centroid;
var_giuste = centroid.Properties.VariableNames;

for i = 1:numel(var_giuste)
    col = var_giuste{i};
    if ismember(col, varNames_feat)
        centroid_denorm{:, col} = centroid{:, col} .* (max_tbl{1, col} - min_tbl{1, col}) + min_tbl{1, col};
    else
        warning('Variabile "%s" non trovata nelle colonne denormalizzabili.', col);
    end
end

denorm_centroids_file = sprintf('Centroidi_denorm_cluster%d_class%d.mat', clust, class_val);
if save_outputs
    save(denorm_centroids_file, 'centroid_denorm');
end
