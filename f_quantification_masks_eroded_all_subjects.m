%This function calculates mean and standard deviation of FA, MD, AD and RD
%in each binary mask provided separately.
%
%Inputs:
%   mask_files  = cell array of paths to binary mask .nii files
%   mask_names  = cell array of label names (same order as mask_files)
%   FA          = path to FA map .nii
%   MD          = path to MD map .nii
%   AD          = path to AD map .nii (pass '' if not available)
%   RD          = path to RD map .nii (pass '' if not available)
%   out_name    = output filename suffix
%   out_path    = output directory
%Output:
%   T           = table with mean and std of FA, MD, AD, RD per mask zone

function [T] = f_quantification_masks_eroded_all_subjects(mask_files, mask_names, FA, MD, AD, RD, out_name, out_path)

% Load FA and MD (always required)
V_FA = spm_vol(FA); MFA = spm_read_vols(V_FA);
V_MD = spm_vol(MD); MMD = spm_read_vols(V_MD);

% Load AD and RD only if provided
has_AD = ~isempty(AD) && exist(AD, 'file');
has_RD = ~isempty(RD) && exist(RD, 'file');

if has_AD
    MAD = spm_read_vols(spm_vol(AD));
else
    MAD = NaN(size(MFA));
    fprintf('  NOTE: AD file not found — AD metrics will be NaN.\n');
end

if has_RD
    MRD = spm_read_vols(spm_vol(RD));
else
    MRD = NaN(size(MFA));
    fprintf('  NOTE: RD file not found — RD metrics will be NaN.\n');
end

% Preallocate
n = numel(mask_files);
FA_mean = zeros(n,1); FA_std = zeros(n,1);
MD_mean = zeros(n,1); MD_std = zeros(n,1);
AD_mean = zeros(n,1); AD_std = zeros(n,1);
RD_mean = zeros(n,1); RD_std = zeros(n,1);

% Compute metrics per mask
for i = 1:n
    M = spm_read_vols(spm_vol(mask_files{i})) > 0.5;
    if nnz(M) == 0
        fprintf('  WARNING: mask "%s" is empty — metrics will be NaN.\n', mask_names{i});
        FA_mean(i) = NaN; FA_std(i) = NaN;
        MD_mean(i) = NaN; MD_std(i) = NaN;
        AD_mean(i) = NaN; AD_std(i) = NaN;
        RD_mean(i) = NaN; RD_std(i) = NaN;
        continue
    end
    FA_mean(i) = mean(MFA(M));
    FA_std(i)  = std(MFA(M));
    MD_mean(i) = mean(MMD(M)) * 1000;
    MD_std(i)  = std(MMD(M))  * 1000;
    AD_mean(i) = mean(MAD(M)) * 1000;
    AD_std(i)  = std(MAD(M))  * 1000;
    RD_mean(i) = mean(MRD(M)) * 1000;
    RD_std(i)  = std(MRD(M))  * 1000;
end

% Build table
T = table(mask_names', ...
    round(FA_mean, 4), round(FA_std, 4), ...
    round(MD_mean, 4), round(MD_std, 4), ...
    round(AD_mean, 4), round(AD_std, 4), ...
    round(RD_mean, 4), round(RD_std, 4), ...
    'VariableNames', {'Zone','FA_mean','FA_std','MD_mean','MD_std','AD_mean','AD_std','RD_mean','RD_std'});

disp(T)
writetable(T, fullfile(out_path, ['Quant_' out_name '.csv']), 'FileType', 'text', 'Delimiter', ';');

end