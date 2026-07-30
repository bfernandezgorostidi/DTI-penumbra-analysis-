function csf_out = align_CSF_to_T1(base, t1_file, csf_file)
% ALIGN_CSF_TO_T1  Coregisters and reslices the CSF map to T1 space.

    fprintf('--- ALIGN_CSF_TO_T1 ---\n');

    % Comprobación de archivos
    try
        t1_path  = fullfile(base, t1_file);
        csf_path = fullfile(base, csf_file);

        if ~exist(t1_path, 'file')
            error('El archivo T1 no existe: %s', t1_path);
        end
        if ~exist(csf_path, 'file')
            error('El archivo CSF no existe: %s', csf_path);
        end

        fprintf('Archivos encontrados correctamente.\n');
    catch ME
        fprintf(2, 'ERROR comprobando archivos: %s\n', ME.message);
        rethrow(ME);
    end

    % Construcción del batch
    try
        matlabbatch{1}.spm.spatial.coreg.estwrite.ref    = {t1_path};
        matlabbatch{1}.spm.spatial.coreg.estwrite.source = {csf_path};
        matlabbatch{1}.spm.spatial.coreg.estwrite.other  = {''};
        matlabbatch{1}.spm.spatial.coreg.estwrite.eoptions.cost_fun = 'nmi';
        matlabbatch{1}.spm.spatial.coreg.estwrite.eoptions.sep      = [4 2];
        matlabbatch{1}.spm.spatial.coreg.estwrite.eoptions.tol      = ...
            [0.02 0.02 0.02 0.001 0.001 0.001 0.01 0.01 0.01 0.001 0.001 0.001];
        matlabbatch{1}.spm.spatial.coreg.estwrite.eoptions.fwhm     = [7 7];
        matlabbatch{1}.spm.spatial.coreg.estwrite.roptions.interp   = 0;
        matlabbatch{1}.spm.spatial.coreg.estwrite.roptions.wrap     = [0 0 0];
        matlabbatch{1}.spm.spatial.coreg.estwrite.roptions.mask     = 0;
        matlabbatch{1}.spm.spatial.coreg.estwrite.roptions.prefix   = 'r';

        fprintf('Batch construido correctamente.\n');
    catch ME
        fprintf(2, 'ERROR construyendo matlabbatch: %s\n', ME.message);
        rethrow(ME);
    end

    % Ejecución del batch
    try
        fprintf('Ejecutando SPM jobman...\n');
        spm_jobman('run', matlabbatch);
        fprintf('SPM jobman ejecutado sin errores.\n');
    catch ME
        fprintf(2, 'ERROR ejecutando spm_jobman: %s\n', ME.message);
        rethrow(ME);
    end

    % Salida
    csf_out = fullfile(base, ['r' csf_file]);
    fprintf('Guardado: %s\n', csf_out);
end

