function select_WMH_within_WM(base, wmh_file, masks, threshold)
%% select_WMH_within_WM Removes WMH voxels that fall within the ventricles.
%
% Usage:
%   select_WMH_within_WM(base, wmh_file, masks)
%   select_WMH_within_WM(base, wmh_file, masks, threshold)
%
% Inputs:
%   base        - subject folder path
%   wmh_file    - WMH mask filename (e.g. 'WMH_CorrectLesion.nii')
%   masks       - output masks folder path
%   threshold   - binarization threshold (optional, default = 0.5)
%
% Requires: masks/ventricles_mask_r.nii (resliced to T1 space — done in Phase 1)
%
% Output:
%   masks/binarylesion_mask.nii  — binary WMH mask (before ventricle removal)
%   masks/WMH_within_WM.nii     — WMH mask with ventricle voxels removed

if nargin < 4
    threshold = 0.5;
end

wmh_path    = fullfile(base, wmh_file);
vent_r_path = fullfile(masks, 'ventricles_mask_r.nii');

% Check resliced ventricles mask exists
if ~exist(vent_r_path, 'file')
    error('Resliced ventricles mask not found: %s\nRun Phase 1 (reslice) first.', vent_r_path);
end

% Load volumes
V_wmh  = spm_vol(wmh_path);
V_vent = spm_vol(vent_r_path);
Y_wmh  = spm_read_vols(V_wmh);
Y_vent = spm_read_vols(V_vent);

% Check alignment
if ~isequal(V_wmh.dim, V_vent.dim)
    error('Dimension mismatch between WMH (%dx%dx%d) and resliced ventricles (%dx%dx%d).', ...
        V_wmh.dim(1), V_wmh.dim(2), V_wmh.dim(3), ...
        V_vent.dim(1), V_vent.dim(2), V_vent.dim(3));
end

% Binarize and subtract ventricles from WMH
Y_wmh_bin   = double(Y_wmh  >= threshold);
Y_vent_bin  = double(Y_vent >= threshold);
Y_wmh_clean = Y_wmh_bin .* (1 - Y_vent_bin);

% Save binary lesion mask (before ventricle removal)
V_out        = V_wmh;
V_out.fname  = fullfile(masks, 'binarylesion_mask.nii');
V_out.dt     = [2 0];
V_out.pinfo  = [1; 0; 0];
spm_write_vol(V_out, Y_wmh_bin);
fprintf('Saved: %s\n', V_out.fname);

% Save clean WMH mask (after ventricle removal)
V_out.fname = fullfile(masks, 'WMH_within_WM.nii');
spm_write_vol(V_out, Y_wmh_clean);
fprintf('Saved: %s\n', V_out.fname);

% Summary
fprintf('WMH voxels total:          %d\n', sum(Y_wmh_bin(:)));
fprintf('WMH voxels in ventricles:  %d\n', sum(Y_wmh_bin(:)) - sum(Y_wmh_clean(:)));
fprintf('WMH voxels after removal:  %d\n', sum(Y_wmh_clean(:)));

end

%[appendix]{"version":"1.0"}
%---
