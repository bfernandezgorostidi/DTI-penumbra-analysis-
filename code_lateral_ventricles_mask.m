% create_ventricle_masks.m
%
% Creates binary lateral ventricle masks from wmparc.nii for all subjects.
% Uses FreeSurfer labels: 4 (left lateral ventricle) and 43 (right lateral ventricle)
%
% Input:  {base_root}/{subject_id}/wmparc.nii
% Output: {base_root}/{subject_id}/masks/ventricles_mask.nii

%% ── PATHS ────────────────────────────────────────────────────────────────────

base_root = '/mnt/3c8f090a-e12d-442c-8d19-60c229b41185/u273699/second_penumbra_analysis/V1';

addpath(genpath('/mnt/3c8f090a-e12d-442c-8d19-60c229b41185/u273699/MATLAB/spm'))
savepath

%% ── GET SUBJECT LIST ─────────────────────────────────────────────────────────

subject_dirs = dir(base_root);
subject_dirs = subject_dirs([subject_dirs.isdir]);
is_subject   = arrayfun(@(d) ~isempty(regexp(d.name, '^\d+$', 'once')), subject_dirs);
subject_dirs = subject_dirs(is_subject);
subject_ids  = {subject_dirs.name};
n_subjects   = numel(subject_ids);
fprintf('Found %d subjects.\n\n', n_subjects);

%% ── MAIN LOOP ────────────────────────────────────────────────────────────────

n_done   = 0;
n_skip   = 0;
n_errors = 0;

for s = 1:2 #n_subjects
    subject_id = subject_ids{s};
    base       = fullfile(base_root, subject_id);
    masks      = fullfile(base, 'masks');
    wmparc_file = fullfile(base, 'wmparc.nii');
    out_file    = fullfile(masks, 'ventricles_mask.nii');

    fprintf('[%d/%d] %s ... ', s, n_subjects, subject_id);

    % Check wmparc exists
    if ~exist(wmparc_file, 'file')
        fprintf('SKIP — wmparc.nii not found.\n');
        n_skip = n_skip + 1;
        continue
    end

    % Skip if already done
    if exist(out_file, 'file')
        fprintf('SKIP — ventricles_mask.nii already exists.\n');
        n_skip = n_skip + 1;
        continue
    end

    % Create masks folder if needed
    if ~exist(masks, 'dir'), mkdir(masks); end

    try
        % Load wmparc
        V = spm_vol(wmparc_file);
        Y = spm_read_vols(V);

        % Binary mask: label 4 = left lateral ventricle, 43 = right lateral ventricle
        mask = (Y == 4) | (Y == 43);

        fprintf('%d ventricle voxels ... ', nnz(mask));

        % Save mask
        V_out        = V;
        V_out.fname  = out_file;
        V_out.dt     = [spm_type('uint8') 0];
        V_out.pinfo  = [1; 0; 0];
        spm_write_vol(V_out, double(mask));

        fprintf('done.\n');
        n_done = n_done + 1;

    catch ME
        fprintf('ERROR — %s\n', ME.message);
        n_errors = n_errors + 1;
    end

end

%% ── SUMMARY ──────────────────────────────────────────────────────────────────

fprintf('\n════════════════════════════════════════\n');
fprintf('  SUMMARY\n');
fprintf('════════════════════════════════════════\n');
fprintf('  Done:    %d\n', n_done);
fprintf('  Skipped: %d\n', n_skip);
fprintf('  Errors:  %d\n', n_errors);
fprintf('  Masks saved in: {subject}/masks/ventricles_mask.nii\n');
fprintf('════════════════════════════════════════\n');
