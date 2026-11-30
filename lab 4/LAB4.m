clc;
clear;
close all;

%% === 1. PATHS AND PARAMETERS CONFIGURATION ===
clusters_mat_path = fullfile('INPUT', 'PatientClustersD_n15_neighbor1.mat');
dataset_file      = fullfile('INPUT', 'dataset_weaning_prova.xlsx');
sheet_norm        = 'DATASET_Step3d';
sheet_orig        = 'DATASET_V1';
cols_to_denorm    = 4:57;

nClust_total      = 22;

% Parameters for hierarchical clustering and centroid extraction
clust             = 15;   % Target initial cluster (e.g., 15, 6, or 14)
class_val         = 1;    % Target outcome class (1 or 0)
nclust_default    = 10;   % Default number of sub-clusters if interactive mode is disabled
use_interactive   = true; % Set to false to use nclust_default directly
save_outputs      = true; % Set to true to save .mat files and figures

% Selected clinical features per cluster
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

%% === 2. LOAD DATASET AND COUNT PATIENTS PER CLUSTER ===
load(clusters_mat_path, 'patient_clusters');
dataset     = readtable(dataset_file, 'Sheet', sheet_norm);
dataset_var = dataset(:, 4:end-1); %#ok<NASGU>

num_patients = zeros(1, nClust_total);
for i = 1:nClust_total
    num_patients(i) = sum(patient_clusters == i);
end

[sorted_num_patients, sorted_indices_num_patients] = sort(num_patients, 'descend'); %#ok<ASGLU>

vars_15 = [{'subject_id','stay_id','ICU'}, feat_map.c15, {'class'}];
vars_6  = [{'subject_id','stay_id','ICU'}, feat_map.c6,  {'class'}];
vars_14 = [{'subject_id','stay_id','ICU'}, feat_map.c14, {'class'}];

Cluster15 = dataset(patient_clusters == 15, vars_15);
Cluster6  = dataset(patient_clusters == 6,  vars_6);
Cluster14 = dataset(patient_clusters == 14, vars_14);

Cluster15_1 = Cluster15(Cluster15.class == 1, :);
Cluster15_0 = Cluster15(Cluster15.class == 0, :);
Cluster14_1 = Cluster14(Cluster14.class == 1, :);
Cluster14_0 = Cluster14(Cluster14.class == 0, :);
Cluster6_1  = Cluster6(Cluster6.class == 1, :);
Cluster6_0  = Cluster6(Cluster6.class == 0, :);

if save_outputs
    if ~exist(fullfile('OUTPUT', 'reduced_dataset'), 'dir')
        mkdir(fullfile('OUTPUT', 'reduced_dataset'));
    end
    save(fullfile('OUTPUT', 'reduced_dataset', 'Dataset_rid_Cluster6.mat'),  'Cluster6');
    save(fullfile('OUTPUT', 'reduced_dataset', 'Dataset_rid_Cluster14.mat'), 'Cluster14');
    save(fullfile('OUTPUT', 'reduced_dataset', 'Dataset_rid_Cluster15.mat'), 'Cluster15');
end

%% === 3. HIERARCHICAL CLUSTERING ON SELECTED CLUSTER AND CLASS ===
switch clust
    case 15
        if class_val == 1, sub_table = Cluster15_1; else, sub_table = Cluster15_0; end
        selected_feats = feat_map.c15;
    case 6
        if class_val == 1, sub_table = Cluster6_1;  else, sub_table = Cluster6_0;  end
        selected_feats = feat_map.c6;
    case 14
        if class_val == 1, sub_table = Cluster14_1; else, sub_table = Cluster14_0; end
        selected_feats = feat_map.c14;
    otherwise
        error('Unsupported cluster %d. Please choose 15, 6, or 14.', clust);
end

X_dend    = table2array(sub_table);
Dendogram = linkage(X_dend, 'complete', 'cityblock');

fig0 = figure;
dendrogram(Dendogram, 0, 'ColorThreshold');
title(sprintf('Initial Dendrogram - Cluster %d (Class %d)', clust, class_val));

if save_outputs && ~exist(fullfile('OUTPUT', 'clustering_gerarchico'), 'dir')
    mkdir(fullfile('OUTPUT', 'clustering_gerarchico'));
end

if use_interactive
    flag = 'n';
    while strcmpi(flag, 'n')
        nclust = input('Enter the desired number of clusters (>= 2): ');
        if ~isnumeric(nclust) || ~isscalar(nclust) || nclust < 2 || nclust > size(Dendogram, 1) + 1
            warning('Please enter a valid integer between 2 and %d.', size(Dendogram, 1) + 1);
            continue;
        end

        fig1 = figure;
        cut_height = Dendogram(end - nclust + 2, 3);
        dendrogram(Dendogram, 0, 'ColorThreshold', cut_height);
        hold on;
        yline(cut_height, '--r', 'Cluster cut threshold');
        title(sprintf('Cluster %d | Class %d | nclust = %d', clust, class_val, nclust));
        hold off;

        clusters = cluster(Dendogram, 'maxclust', nclust);
        flag = input('Are you satisfied with this number of clusters? (y/n): ', 's');

        if strcmpi(flag, 'y') && save_outputs
            fig_name = fullfile('OUTPUT', 'clustering_gerarchico', ...
                sprintf('Dendrogram%d_class%d_nclust=%d.png', clust, class_val, nclust));
            mat_name = fullfile('OUTPUT', 'clustering_gerarchico', ...
                sprintf('Clusters%d_class%d_nclust=%d.mat', clust, class_val, nclust));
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
        mat_name = fullfile('OUTPUT', 'clustering_gerarchico', ...
            sprintf('Clusters%d_class%d_nclust=%d.mat', clust, class_val, nclust));
        save(mat_name, 'clusters');
    end
end

if ishandle(fig0)
    close(fig0);
end

%% === 4. COMPUTE NORMALIZED CENTROIDS (MODE) ===
clusters_file = fullfile('OUTPUT', 'clustering_gerarchico', ...
    sprintf('Clusters%d_class%d_nclust=%d.mat', clust, class_val, nclust));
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

if save_outputs && ~exist(fullfile('OUTPUT', 'centroids_norm'), 'dir')
    mkdir(fullfile('OUTPUT', 'centroids_norm'));
end

norm_centroids_file = fullfile('OUTPUT', 'centroids_norm', ...
    sprintf('Centroidi_norm_cluster%d_class%d.mat', clust, class_val));

if save_outputs
    save(norm_centroids_file, 'centroid');
end

%% === 5. DENORMALIZE CENTROIDS ===
if exist(norm_centroids_file, 'file')
    loaded_norm = load(norm_centroids_file, 'centroid');
    centroid = loaded_norm.centroid;
end

dataset_orig  = readtable(dataset_file, 'Sheet', sheet_orig);
varNames_orig = dataset_orig.Properties.VariableNames;
varNames_feat = varNames_orig(cols_to_denorm);

min_val = min(dataset_orig{:, cols_to_denorm}, [], 1, 'omitnan');
max_val = max(dataset_orig{:, cols_to_denorm}, [], 1, 'omitnan');

min_tbl = array2table(min_val, 'VariableNames', varNames_feat);
max_tbl = array2table(max_val, 'VariableNames', varNames_feat);

centroid_denorm = centroid;
valid_vars = centroid.Properties.VariableNames;

for i = 1:numel(valid_vars)
    col = valid_vars{i};
    if ismember(col, varNames_feat)
        centroid_denorm{:, col} = centroid{:, col} .* (max_tbl{1, col} - min_tbl{1, col}) + min_tbl{1, col};
    else
        warning('Variable "%s" was not found among denormalizable columns.', col);
    end
end

denorm_centroids_file = fullfile('OUTPUT', ...
    sprintf('Centroidi_denorm_cluster%d_class%d.mat', clust, class_val));
if save_outputs
    save(denorm_centroids_file, 'centroid_denorm');
end
