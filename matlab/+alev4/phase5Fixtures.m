function fixtures = phase5Fixtures()
%PHASE5FIXTURES Fourteen small, explicitly assumed color-development inputs.
%   Each row record has name, result, configuration, profile, preview_options
%   and description. Results come from the existing single, dual, spatial
%   and structured simulators, apart from two explicit decoded-observation
%   cases that exercise recorded rails and unknown physical diagnostics.
%   Generation performs no file I/O and does not claim demo completion.
%
%   The ideal three-band QE, electron reference, camera mapping, white
%   balance and display choices are assumptions, not sensor calibration.
%   Seeded noisy results repeat only within the same runtime and version.
    if nargin ~= 0
        error('ALEV4:Phase5FixturesArguments','phase5Fixtures takes no arguments.');
    end
    caller_rng = rng;
    rng_guard = onCleanup(@() rng(caller_rng)); %#ok<NASGU>
    template = struct('name','','result',struct(),'configuration',struct(), ...
        'profile',struct(),'preview_options',struct(),'description','');
    fixtures = repmat(template,1,0);
    exposure_s = .01;
    single = singleConfig(false,0,'RGGB');
    profile = mappedProfile(false);
    preview = struct('exposure_stops',0,'input_domain','awg4_linear', ...
        'invalid_rgb',[1 0 1]);
    geometry = alev4.createSensorGeometry(struct('full_grid_size',[6 8], ...
        'pixel_pitch_m',single.pixel_pitch_m,'full_grid_cfa_pattern','RGGB'));
    grid = alev4.createSpatialGrid(struct('x_edges_m',(0:8)*single.pixel_pitch_m, ...
        'y_edges_m',(0:6)*single.pixel_pitch_m));

    cfg = singleConfig(true,3,'RGGB');
    result = alev4.simulateExposure(zeros(6,8,3),cfg,exposure_s,95001);
    fixtures(end+1) = record('single_dark',result,cfg,profile,preview, ...
        'Zero photons with seeded 3 RMS electron read noise; signed black-subtracted observations.');
    patterns = {'RGGB','BGGR','GRBG','GBRG'};
    for k = 1:numel(patterns)
        cfg = singleConfig(false,0,patterns{k});
        input = photonsForCharge(constantRGB([128 192 256]),cfg,exposure_s);
        result = alev4.simulateExposure(input,cfg,exposure_s,95001+k);
        fixtures(end+1) = record(['single_flat_' lower(patterns{k})], ...
            result,cfg,profile,preview, ...
            ['Ideal three-band flat with R/G/B charge 128/192/256 electrons and ' patterns{k} ' CFA.']);
    end

    ramp = repmat([32 64 96 128 256 512 768 1152],6,1);
    input = photonsForCharge(repmat(ramp,1,1,3),single,exposure_s);
    model = alev4.createStructuredNoise([6 8],struct( ...
        'realization_id','ASSUMED-P5-SIGNED-RAMP-v1','dark_shot_noise',false, ...
        'shared',struct('fixed_offset_e',-96)));
    result = alev4.simulateStructuredExposure(input,single,exposure_s,95006,model,geometry);
    fixtures(end+1) = record('single_ramp_signed',result,result.configuration,profile,preview, ...
        'Charge ramp with an explicit -96 electron shared offset; color development applies no offset correction.');

    edge = constantRGB([32 64 16]);
    for channel = 1:3
        values = [384 256 128];
        edge(:,5:8,channel) = values(channel);
    end
    input = photonsForCharge(edge,single,exposure_s);
    result = alev4.simulateSpatialExposure(input,grid,geometry,single, ...
        exposure_s,95007,struct('input_stage','post_optics'));
    fixtures(end+1) = record('single_edge',result,result.configuration,profile,preview, ...
        'Aligned cell-average post-optics color edge; spatial geometry is retained and no second PSF is applied.');

    colors = [512 64 32;32 512 64;64 32 512;384 384 384; ...
        0 0 0;1024 512 64;64 768 768;1536 1536 512];
    patches = zeros(6,8,3);
    for k = 1:8
        rows = (1:3)+3*floor((k-1)/4);
        columns = (1:2)+2*mod(k-1,4);
        for channel = 1:3, patches(rows,columns,channel) = colors(k,channel); end
    end
    input = photonsForCharge(patches,single,exposure_s);
    result = alev4.simulateExposure(input,single,exposure_s,95008);
    fixtures(end+1) = record('color_patches',result,single,mappedProfile(true),preview, ...
        'Eight synthetic spectral patches; explicit nonidentity assumed matrix and nonunit RGB white balance.');

    dual = dualConfig(true,.6,1.2);
    ramp = repmat([0 100 300 600 750 900 1100 2200],6,1);
    input = photonsForCharge(repmat(ramp,1,1,3),dual.sensor,exposure_s);
    result = alev4.simulateDualGainExposure(input,dual,exposure_s,95009);
    fixtures(end+1) = record('dual_handoff',result,dual,profile,preview, ...
        'One seeded shot-charge realization with independent path noise crosses the 600 to 900 electron handoff.');

    dual = dualConfig(false,0,0);
    high = uint16(repmat([0 4095 128 64 4095 0 4095 200],6,1));
    low = uint16(repmat([0 4095 0 64 400 400 0 80],6,1));
    result = struct('high_gain',struct('raw_dn',high, ...
        'adc_low_clipped',repmat(logical([1 0 0 0 0 0 0 0]),6,1), ...
        'adc_high_clipped',repmat(logical([0 1 0 0 1 0 0 0]),6,1)), ...
        'low_gain',struct('raw_dn',low, ...
        'adc_low_clipped',repmat(logical([1 0 0 0 0 0 0 0]),6,1), ...
        'adc_high_clipped',repmat(logical([0 1 0 0 0 0 0 0]),6,1)), ...
        'full_well_saturated',repmat(logical([0 1 0 0 0 0 0 0]),6,1));
    fixtures(end+1) = record('dual_rails',result,dual,profile,preview, ...
        'Explicit decoded RAW rails, clipping diagnostics and physical saturation; both-invalid finite fallback is retained.');

    [column,row] = meshgrid(1:8,1:6);
    crop = alev4.createSensorGeometry(struct('full_grid_size',[6 8], ...
        'active_roi',[2 2 4 5],'pixel_pitch_m',single.pixel_pitch_m, ...
        'full_grid_cfa_pattern','RGGB'));
    model = alev4.createStructuredNoise([6 8],struct( ...
        'realization_id','ASSUMED-P5-CROP-MAPS-v1', ...
        'prnu',1+.005*row+.01*column,'dark_current_e_per_s',2+.25*row, ...
        'dark_shot_noise',true,'shared',struct('fixed_offset_e',3*row-column, ...
            'row_noise_e',.5,'frame_noise_e',.25), ...
        'single',struct('fixed_offset_e',-8,'column_noise_e',.4), ...
        'high_gain',struct('fixed_offset_e',5,'row_noise_e',.4), ...
        'low_gain',struct('fixed_offset_e',-3,'column_noise_e',.8)));
    charge = 100+20*row+35*column;
    input = photonsForCharge(cat(3,charge,charge*.75,charge*.5),single,exposure_s);
    cfg = alev4.bindSensorGeometry(singleConfig(true,.75,'RGGB'),crop,'derive');
    result = alev4.simulateStructuredSpatialExposure(input,grid,crop,cfg, ...
        exposure_s,95011,model,struct('input_stage','post_optics'));
    fixtures(end+1) = record('structured_crop_single',result,result.configuration,profile,preview, ...
        'Seeded structured single crop at one-based ROI [2 2 4 5]; selected readout retains BGGR crop parity.');
    cfg = alev4.bindSensorGeometry(dualConfig(true,.6,1.2),crop,'derive');
    result = alev4.simulateStructuredSpatialExposure(input,grid,crop,cfg, ...
        exposure_s,95012,model,struct('input_stage','post_optics'));
    fixtures(end+1) = record('structured_crop_dual',result,result.configuration,profile,preview, ...
        'Seeded structured dual crop; observed structured paths are used instead of the retained spatial baseline.');

    cfg = singleConfig(true,1,'RGGB');
    input = photonsForCharge(constantRGB([96 192 384]),cfg,exposure_s);
    result = alev4.simulateExposure(input,cfg,exposure_s,95013);
    unmapped = alev4.createColorProfile(struct('reference_e',512));
    camera_preview = preview; camera_preview.input_domain = 'camera_rgb_as_linear_srgb';
    fixtures(end+1) = record('unmapped_camera',result,cfg,unmapped,camera_preview, ...
        'Development stops at camera RGB; the separate preview explicitly assumes camera RGB as linear sRGB.');

    raw = uint16(repmat([320 384 448 512 640 768 896 1024],6,1));
    raw(1,1) = 0; raw(6,8) = 4095;
    fixtures(end+1) = record('unknown_physical',struct('raw_dn',raw),single,profile,preview, ...
        'Minimal decoded single RAW with no clipping or physical diagnostics; unknown truth remains unknown.');
end

function value = record(name,result,configuration,profile,preview_options,description)
    value = struct('name',name,'result',result,'configuration',configuration, ...
        'profile',profile,'preview_options',preview_options,'description',description);
end

function cfg = singleConfig(shot,read_noise,pattern)
    cfg = alev4.createBaselineSensor(struct('image_size',[6 8], ...
        'wavelength_nm',[450;550;650],'bin_width_nm',[10;10;10], ...
        'qe',[0 0 1;0 1 0;1 0 0],'pixel_pitch_m',6e-6,'fill_factor',1, ...
        'full_well_e',3000,'shot_noise',shot,'read_noise_e',read_noise, ...
        'gain_dn_per_e',2,'black_level_dn',256,'adc_bits',12,'cfa_pattern',pattern));
end

function cfg = dualConfig(shot,high_noise,low_noise)
    common = rmfield(singleConfig(shot,0,'RGGB'), ...
        {'read_noise_e','gain_dn_per_e','black_level_dn','adc_bits'});
    cfg = alev4.createDualGainSensor(struct('sensor',common, ...
        'high_gain',struct('gain_dn_per_e',4,'black_level_dn',64, ...
            'adc_bits',12,'read_noise_e',high_noise), ...
        'low_gain',struct('gain_dn_per_e',.5,'black_level_dn',64, ...
            'adc_bits',12,'read_noise_e',low_noise), ...
        'merge',struct('start_e',600,'end_e',900)));
end

function rgb = constantRGB(values)
    rgb = zeros(6,8,3);
    for channel = 1:3, rgb(:,:,channel) = values(channel); end
end

function photons = photonsForCharge(rgb,cfg,exposure_s)
% Ideal QE selects blue/green/red from the ascending 450/550/650 nm bins.
    photons = zeros(size(rgb));
    for band = 1:3
        collection = cfg.pixel_pitch_m^2*cfg.fill_factor*exposure_s*cfg.bin_width_nm(band);
        photons(:,:,band) = rgb(:,:,4-band)/collection;
    end
end

function profile = mappedProfile(nonidentity)
    matrix = eye(3); white_balance = [1 1 1]; source = 'ASSUMED-P5-IDENTITY-MAPPING';
    if nonidentity
        matrix = [1.05 -.04 -.01;-.02 1.03 -.01;.01 -.03 1.02];
        white_balance = [1.25 .875 1.125]; source = 'ASSUMED-P5-PATCH-MAPPING';
    end
    mapping = struct('matrix_camera_to_awg4',matrix, ...
        'white_balance_gains',white_balance,'input_domain','camera_rgb_linear', ...
        'output_domain','awg4_linear','channel_order','RGB', ...
        'matrix_convention','column_vector', ...
        'illuminant_assumption','Synthetic ideal three-band illumination; no measured camera illuminant.', ...
        'reference_white_assumption','Assumed D65-relative display interpretation; no camera white calibration.', ...
        'source_ids',{{source}},'parameter_classification','assumed');
    profile = alev4.createColorProfile(struct('reference_e',512,'mapping',mapping));
end
