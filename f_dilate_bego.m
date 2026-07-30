%This function creates dilated masks from an original mask. 
%Inputs:
    % d_im: path to your clean lesion mask (1=lesion, 0=background)
    % v_erode_max: number of voxels to dilate (2 for our case)
    % out_name: output file name
    % out_path: folder where output will be saved

function f_dilate_bego(d_im,v_erode_max,out_name,out_path)
    kernel=[0 0 0;0 1 0;0 0 0];
    kernel(:,:,2)=[0 1 0;1 1 1;0 1 0];
    kernel(:,:,3)=kernel(:,:,1);
    
    % Load lesion mask
    V_im = spm_vol(d_im); %retrieves header/volume info from lesion mask
    M_im = spm_read_vols(V_im); %loads voxel data into M_im
    
    % Initialize mask
    M_new = M_im;  %a working copy is created from loaded mask so M_im 
    % is preserved in memory while M_new is modified across iterations
    unique(M_new(:)) 
    
    % Loop over number of voxels to dilate
    for i = 1:v_erode_max
        % Dilate current mask
        dilated = spm_dilate(M_new,kernel);
        
        % Voxels added in this step = perilesional ring
        peri_ring = dilated & ~ M_new;
        
        % Assign 2 to perilesional voxels
        M_new(peri_ring) = 2;
        
        % Make sure lesion voxels stay 1
        M_new(M_im ==1) = 1;
    end

% Save mask of WMH and lesion together %MAYBE NOT NECESSARY BUT SAVED JUST
% IN CASE
V_out = V_im;
V_out.fname = fullfile(out_path, [out_name '_w_peri.nii']);
V_out.dt = [2 0];   % uint8 (supports 0,1,2)
spm_write_vol(V_out, M_new);
fprintf('WMH + Peri file saved: \n')
fprintf('Lesion voxels (1): %d\n', nnz(M_new==1));
fprintf('Perilesional voxels (2): %d\n', nnz(M_new==2));
fprintf('Background voxels (0): %d\n', nnz(M_new == 0));

% Save perilesional ring only as binary mask — needed for quantification
V_out.fname = fullfile(out_path, 'perilesion_mask.nii');
spm_write_vol(V_out, double(M_new == 2));
fprintf('Perilesion ring mask saved\n')

%Sanity check: confirm perilesional mask has expected labels 
Y_peri = spm_read_vols(spm_vol(fullfile(out_path, 'perilesion_mask.nii'))); 
fprintf('Unique values in perilesional mask: ');
disp(unique(Y_peri(:))');

end


