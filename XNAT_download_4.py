"""
Penumbra Analysis - XNAT File Downloader
=========================================
Downloads specific files for each participant in V1 (ALFA_PLUS).

Output structure:
  second_penumbra_analysis/V1/
    └── {subject_id}/
          ├── WMH_CorrectLesion.nii
          ├── WM.nii
          ├── CSF.nii
          ├── DTI_FA.nii
          ├── DTI_MD.nii
          ├── DTI_AD.nii  (optional)
          ├── DTI_RD.nii  (optional)
          ├── ArterialAtlas_2_t1_brain.nii
          └── wmparc.nii  (converted from FreeSurfer wmparc.mgz)

Notes:
  - Files are downloaded as .gz then decompressed to .nii (SPM does not support .gz).
  - wmparc.mgz is downloaded from FREESURFER7/mri/ and converted to .nii via nibabel.
  - If a participant has multiple MRI sessions, ALL sessions are searched.
  - ALL projects in PROJECT_ID are searched for each subject's sessions.
  - AD/RD files are optional — skipped silently if not found.
  - Already-downloaded files are skipped (safe to re-run).
  - Subject folders already exist — files are placed directly into them.
"""

import pyxnat
import os
import gzip
import shutil
import logging
import csv
import nibabel as nib
import numpy as np
import bx.lists as bxl

# ── Configuration ─────────────────────────────────────────────────────────────

CFG_FILE    = "/mnt/3c8f090a-e12d-442c-8d19-60c229b41185/u273699/config.json"
OUTPUT_ROOT = "/mnt/3c8f090a-e12d-442c-8d19-60c229b41185/u273699/second_penumbra_analysis/V1"
PROJECT_ID  = ['ALFA_PLUS', 'EPAD', 'ALFA_OPCIONAL']

# ── Logging ───────────────────────────────────────────────────────────────────

logging.basicConfig(
    level=logging.INFO,
    format='%(levelname)s: %(message)s'
)
log = logging.getLogger(__name__)

# ── File targets ──────────────────────────────────────────────────────────────
# For wmparc: res_type is 'freesurfer_resource' — handled separately below

FILE_TARGETS = [
     res_type               res_name          scan_descs  pattern                     out_name                        required
    ('exp_resource',         'BAMOS',           None,       'CorrectLesion',             'WMH_CorrectLesion.nii',        True),
    ('exp_resource',         'ALPS',            None,       'wm.nii',                   'WM.nii',                       True),
    #('exp_resource',         'SPM12_SEGMENT_T1T2', None,    'c3',                       'CSF.nii',                      True),
    ('exp_resource',         'ALPS',            None,       'dti_FA_2_t1w.nii',         'DTI_FA.nii',                   True),
    ('exp_resource',         'ALPS',            None,       'dti_MD_2_t1w.nii',         'DTI_MD.nii',                   True),
    ('exp_resource',        'ALPS',            None,       'dti_AD_2_t1w.nii',         'DTI_AD.nii',                   False),
    ('exp_resource',        'ALPS',            None,       'dti_RD_2_t1w.nii',         'DTI_RD.nii',                   False),
    ('exp_resource',         'BAMOS_ARTERIAL',  None,       'ArterialAtlas_2_t1_brain', 'ArterialAtlas_2_t1_brain.nii', True),
    ('freesurfer_resource',  'FREESURFER7',     None,       'wmparc.mgz',               'wmparc.nii',                   True),
]

# ── Helpers ───────────────────────────────────────────────────────────────────

def find_file_in_resource(resource, pattern):
    """Return the first file in resource whose label contains pattern (case-insensitive)."""
    try:
        files = list(resource.files())
    except Exception as e:
        log.debug(f"      Could not list files in resource: {e}")
        return None
    for f in files:
        if pattern.lower() in f.label().lower():
            return f
    return None


def find_exp_resource(experiment, res_name, pattern):
    """Look for pattern in an experiment-level resource. Returns file_obj or None."""
    try:
        resource = experiment.resource(res_name)
        return find_file_in_resource(resource, pattern)
    except Exception as e:
        log.debug(f"      Could not access resource {res_name}: {e}")
        return None


def find_freesurfer_wmparc(experiment, subject_id):
    """
    Fetch wmparc.mgz directly by path to avoid slow file listing.
    Path structure: FREESURFER7/{subject_id}/mri/wmparc.mgz
    """
    try:
        resource = experiment.resource('FREESURFER7')
        file_path = f'{subject_id}/mri/wmparc.mgz'
        file_obj = resource.file(file_path)
        if file_obj.exists():
            return file_obj
        return None
    except Exception as e:
        log.debug(f"      Could not fetch wmparc directly: {e}")
        return None


def search_all_sessions(experiments, res_type, res_name, pattern, subject_id=None):
    """
    Iterate over ALL MRI sessions for a subject and return the first
    matching file found. Handles participants with split sessions.
    For wmparc.mgz, uses direct path fetch to avoid slow file listing.
    """
    for experiment in experiments:
        if pattern == 'wmparc.mgz':
            file_obj = find_freesurfer_wmparc(experiment, subject_id)
        else:
            file_obj = find_exp_resource(experiment, res_name, pattern)
        if file_obj:
            return file_obj
    return None


def convert_mgz_to_nii(mgz_path, nii_path):
    """Convert a FreeSurfer .mgz file to .nii using nibabel."""
    img = nib.load(mgz_path)
    # Convert to nifti1 format
    nii_img = nib.Nifti1Image(
        np.asarray(img.dataobj),
        affine=img.affine,
        header=img.header
    )
    nib.save(nii_img, nii_path)
    log.info(f"      ✓ Converted mgz → {os.path.basename(nii_path)}")


def download_and_decompress(file_obj, dest_path, pattern):
    """
    Download a pyxnat file object to dest_path.
    - If .gz: decompress to .nii
    - If .mgz: download then convert to .nii via nibabel
    - Otherwise: save as-is
    Returns True on success.
    """
    gz_path  = dest_path + '.gz'
    mgz_path = dest_path.replace('.nii', '.mgz')

    try:
        if pattern.endswith('.mgz'):
            # Download as .mgz then convert to .nii
            file_obj.get(mgz_path)
            convert_mgz_to_nii(mgz_path, dest_path)
            os.remove(mgz_path)
        else:
            # Download as .gz, check if actually compressed
            file_obj.get(gz_path)
            with open(gz_path, 'rb') as f:
                magic = f.read(2)
            if magic == b'\x1f\x8b':
                with gzip.open(gz_path, 'rb') as f_in:
                    with open(dest_path, 'wb') as f_out:
                        shutil.copyfileobj(f_in, f_out)
                os.remove(gz_path)
                log.info(f"      ✓ Downloaded & decompressed → {os.path.basename(dest_path)}")
            else:
                os.rename(gz_path, dest_path)
                log.info(f"      ✓ Downloaded → {os.path.basename(dest_path)}")

        return True

    except Exception as e:
        log.error(f"      ✗ Download/conversion failed: {e}")
        for tmp in [gz_path, mgz_path]:
            if os.path.exists(tmp):
                os.remove(tmp)
        return False


# ── Main ──────────────────────────────────────────────────────────────────────

def main():
    log.info(f"Connecting to XNAT — config: {CFG_FILE}")
    interface = pyxnat.Interface(config=CFG_FILE)

    missing_log = []

    # Build subject list from the curated experiment ID list
    log.info("Building subject list from ALFA_PLUS_V1_20231120...")
    subject_infos = []
    for eid in bxl.ALFA_PLUS_V1_20231120:
        try:
            info = interface.array.experiments(
                experiment_id=eid,
                columns=['subject_label', 'project']
            ).data[0]
            subject_infos.append(info)
        except Exception as e:
            log.warning(f"  Could not get subject for experiment {eid}: {e}")

    log.info(f"Found {len(subject_infos)} subjects.\n")

    n_done = 0
    n_skip = 0

    for sub_i, info in enumerate(subject_infos):
        subject_id = info['subject_label']
        log.info(f"── Subject {sub_i+1}/{len(subject_infos)}: {subject_id}")

        # Output folder
        subject_folder = os.path.join(OUTPUT_ROOT, subject_id)
        if not os.path.isdir(subject_folder):
            log.warning(f"    Folder not found: {subject_folder} — creating it.")
            os.makedirs(subject_folder, exist_ok=True)

        # Collect ALL sessions across ALL projects
        experiments = []
        for proj_id in PROJECT_ID:
            try:
                project = interface.select.project(proj_id)
                subject = project.subject(subject_id)
                sessions = list(subject.experiments())
                if sessions:
                    log.info(f"    Found {len(sessions)} session(s) in project '{proj_id}'.")
                    experiments.extend(sessions)
            except Exception as e:
                log.debug(f"    Subject not found in project '{proj_id}': {e}")

        if not experiments:
            log.warning(f"    No experiments found in any project — skipping.")
            missing_log.append((subject_id, 'ALL FILES — no experiments found'))
            n_skip += 1
            continue

        log.info(f"    Total sessions across all projects: {len(experiments)}")

        # Download each target file
        for (res_type, res_name, scan_descs, pattern, out_name, required) in FILE_TARGETS:
            dest_path = os.path.join(subject_folder, out_name)

            # Skip if already downloaded
            if os.path.exists(dest_path):
                log.info(f"    [SKIP] {out_name} already exists.")
                continue

            log.info(f"    Looking for '{pattern}' in {res_name}...")
            file_obj = search_all_sessions(experiments, res_type, res_name, pattern, subject_id=subject_id)

            if file_obj:
                download_and_decompress(file_obj, dest_path, pattern)
            else:
                if required:
                    log.warning(f"    ⚠ MISSING (required): '{pattern}' not found in any session.")
                    missing_log.append((subject_id, out_name))
                else:
                    log.info(f"    – Not found (optional): {out_name}")

        n_done += 1
        log.info("")

    # ── Final summary ─────────────────────────────────────────────────────────
    log.info(f"\n{'═'*55}")
    log.info("  FINAL SUMMARY")
    log.info(f"{'═'*55}")
    log.info(f"  Processed: {n_done}  |  Skipped: {n_skip}")
    if missing_log:
        log.info(f"  Missing required files ({len(missing_log)} total):")
        for subj, fname in missing_log:
            log.info(f"    {subj}  →  {fname}")
    else:
        log.info("  All required files downloaded successfully!")
    log.info(f"{'═'*55}\n")

    # Save missing files report
    missing_csv = os.path.join(OUTPUT_ROOT, 'missing_files_report.csv')
    with open(missing_csv, 'w', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(['SubjectID', 'MissingFile'])
        writer.writerows(missing_log)
    log.info(f"Missing files report saved → {missing_csv}")


if __name__ == '__main__':
    main()
