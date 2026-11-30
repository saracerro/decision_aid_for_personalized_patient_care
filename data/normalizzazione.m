
clear 
close all
clc


%% Dataset Loading 

% Specify the path of the Excel sheet
path = '/Users/antonellaalbanese/Library/CloudStorage/OneDrive-PolitecnicodiTorino/DAPPC/dataset_weaning_prova.xlsx';
sheetName = "DATASET_Step3a";
% Read the Excel sheet
dataset = readtable(path, 'Sheet', sheetName);
fprintf('Original dataset: %d rows, %d columns. Total missing values: %d \n', size(dataset,1), size(dataset,2), sum(ismissing(dataset),"all"));

% % Patients division based on the class
% 
% class0 = dataset(dataset.class == 0,:);
% class1 = dataset(dataset.class == 1,:);
% 
%% Normalizzazione
% Normalize the features
num_colonne = 4:57;
num_variabili = numel(num_colonne);

% Inizializzazione degli array per min e max
min_val = zeros(1, num_variabili);
max_val = zeros(1, num_variabili);

dataset_norm = dataset(:,4:end-1);

% Calcolo dei valori minimi e massimi
for i = 1:num_variabili  % Ciclo su 1:num_variabili per evitare problemi di indicizzazione
    col_idx = num_colonne(i); % Otteniamo l'indice reale della colonna
    min_val(i) = min(dataset{:, col_idx});
    max_val(i) = max(dataset{:, col_idx});
end

% Normalizzazione 
for i = 1:num_variabili
    %col_idx = num_colonne(i);
    col_idx=i;

    % Evita divisioni per zero
    if max_val(i) ~= min_val(i)
        dataset_norm{:, col_idx} = (dataset_norm{:, col_idx} - min_val(i)) / (max_val(i) - min_val(i));
    else
        dataset_norm{:, col_idx} = 0; % Se min = max, assegna 0
    end
end
