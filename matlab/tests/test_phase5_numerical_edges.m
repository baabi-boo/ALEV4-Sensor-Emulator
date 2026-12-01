function report = test_phase5_numerical_edges()
%TEST_PHASE5_NUMERICAL_EDGES Cross-stage arithmetic, knowledge and budgets.
%   Complements the per-stage suites with small end-to-end fixtures. Large
%   represented inputs remain sparse and verified allocation sentinels guard
%   their conversion and numeric scans. No throughput claim is implied.
    previous = rng;
    guard = onCleanup(@()rng(previous)); %#ok<NASGU>
    rng(517017,'twister'); rand(1,3); randn(1,2); before = rng;
    names = {'signed_subnormal_normalization_interpolation_and_amplification', ...
        'later_scales_cannot_rescue_invalid_normalization_intermediates', ...
        'finite_signed_camera_extremes_and_separate_preview', ...
        'known_invalid_samples_do_not_suppress_arithmetic_rejections', ...
        'cancelled_and_underflowed_outputs_keep_contributor_knowledge', ...
        'dual_rail_rescue_unknown_and_saturated_support_through_preview', ...
        'represented_numeric_node_depth_and_field_inventory_boundaries', ...
        'ignored_nested_history_obeys_public_preflight_bounds', ...
        'exact_source_reservation_through_mapped_and_unmapped_development', ...
        'public_preflight_precedes_sparse_conversion_and_numeric_scan'};
    checks = {@subnormalChain,@normalizationIntermediates,@finiteExtremes, ...
        @invalidArithmetic,@cancelledSupport,@dualKnowledge,@inventoryBounds, ...
        @nestedSources,@sourceBudget,@allocationPreflight};
    tests = repmat(struct('name','','status','passed','passed',true,'metrics',struct()),1,numel(names));
    for k = 1:numel(names)
        tests(k).name = names{k};
        tests(k).metrics = checks{k}();
        assert(isequal(before,rng),'A numerical-edge group changed caller RNG state.');
    end
    report = struct('suite','phase5_numerical_edges','status','passed','passed',true, ...
        'test_count',numel(tests),'tests',tests);
    fprintf('PASS: Phase 5 numerical edges, %d test groups.\n',numel(tests));
end

function metrics = subnormalChain()
    cfg = singleFixture([2 2]); cfg.black_level_dn = .5; cfg.gain_dn_per_e = 2^511;
    source = struct('raw_dn',uint16([1 0;0 1]),'full_well_saturated',false(2));
    profile = colorProfile(2^562,eye(3),2^512*ones(1,3));
    saved = {source,profile,cfg};
    result = alev4.developSyntheticRaw(source,profile,cfg);
    signs = [1 -1;-1 1];
    assert(isequal(result.normalized.electrons,signs*2^-512));
    assert(isequal(result.normalized.mosaic,signs*eps(0)));
    expected = zeros(2,2,3);
    expected(1,1,1) = eps(0); expected(1,2,2) = -eps(0);
    expected(2,1,2) = -eps(0); expected(2,2,3) = eps(0);
    % Fixed half/quarter weights may erase interpolated subnormals. Own
    % samples survive, and subsequent white balance amplifies only survivors.
    assert(isequal(result.demosaic.rgb,expected));
    expected = expected*2^512;
    assert(isequal(result.awg4.rgb,expected) && nnz(result.awg4.rgb)==4);
    assert(all(result.logc4.rgb(:)==95/1023));
    assert(isequal(result,alev4.colorValidateResult(result)));
    assert(isequal(saved,{source,profile,cfg}));
    metrics = struct('signed_minimum_subnormal_samples',4, ...
        'permitted_interpolated_zeros',8,'amplified_nonzero_components',4, ...
        'native_replay_passed',true,'curve_rounding_to_black_permitted',true);
end

function metrics = normalizationIntermediates()
    cfg = singleFixture([2 2]); cfg.gain_dn_per_e = 2^512;
    source = struct('raw_dn',uint16(ones(2)));
    boundary = 2^563; preceding = boundary-eps(boundary)/2;
    assert(preceding<boundary && 2^-512/preceding==eps(0) && 2^-512/boundary==0);
    control = alev4.developSyntheticRaw(source,colorProfile(preceding),cfg);
    assert(all(control.normalized.mosaic(:)==eps(0)));
    reject(@()alev4.developSyntheticRaw(source, ...
        colorProfile(boundary,eye(3),2^512*ones(1,3)),cfg),'ALEV4:ColorNumericRange');
    reject(@()alev4.developSyntheticRaw(source, ...
        colorProfile(boundary,zeros(3),ones(1,3)),cfg),'ALEV4:ColorNumericRange');
    % Combining the two divisions algebraically could produce a finite
    % answer, but the retained electron intermediate itself is unsupported.
    cfg.gain_dn_per_e = eps(0);
    reject(@()alev4.developSyntheticRaw(source,colorProfile(realmax),cfg), ...
        'ALEV4:ColorNumericRange');
    cfg.gain_dn_per_e = realmax; cfg.black_level_dn = eps(0);
    source.raw_dn = zeros(2,'uint16');
    reject(@()alev4.developSyntheticRaw(source,colorProfile(eps(0)),cfg), ...
        'ALEV4:ColorNumericRange');
    metrics = struct('rejected_unrecoverable_intermediates',4, ...
        'accepted_preceding_reference_decimal',sprintf('%.17g',preceding), ...
        'rejected_reference_decimal',sprintf('%.17g',boundary));
end

function metrics = finiteExtremes()
    cfg = singleFixture([2 2]); cfg.gain_dn_per_e = realmin;
    source = struct('raw_dn',uint16(3*ones(2))); profile = colorProfile(1);
    options = struct('input_domain','camera_rgb_as_linear_srgb');
    for sign_value = [1 -1]
        cfg.black_level_dn = 3-3*sign_value;
        saved = {source,profile,cfg};
        result = alev4.developSyntheticRaw(source,profile,cfg); original = result;
        expected = sign_value*3*2^1022;
        assert(isfinite(expected) && all(result.demosaic.rgb(:)==expected));
        assert(isequal(result,alev4.colorValidateResult(result)));
        preview = alev4.renderColorPreview(result,options);
        assert(all(preview.rgb(:)==uint8(255*(sign_value>0))));
        assert(preview.invalid_pixel_count==0 && preview.unknown_reconstruction_pixel_count==4);
        assert(preview.low_clipped_component_count==12*(sign_value<0));
        assert(preview.high_clipped_component_count==12*(sign_value>0));
        boosted = options; boosted.exposure_stops = 1;
        reject(@()alev4.renderColorPreview(result,boosted),'ALEV4:PreviewOverflow');
        assert(isequal(result,original) && isequal(saved,{source,profile,cfg}));
    end
    metrics = struct('finite_signed_extreme_developments',2, ...
        'magnitude',3*2^1022,'separate_display_clipping_cases',2, ...
        'exposure_overflow_rejections',2,'unknown_pixels_per_case',4);
end

function metrics = invalidArithmetic()
    cfg = singleFixture([2 2]); source = struct('raw_dn',uint16(ones(2)), ...
        'full_well_saturated',true(2)); saved = source;
    cfg.gain_dn_per_e = realmin;
    reject(@()alev4.developSyntheticRaw(source,colorProfile(1,zeros(3),[8 1 1]),cfg), ...
        'ALEV4:ColorOverflow');
    cfg.gain_dn_per_e = 1;
    reject(@()alev4.developSyntheticRaw(source,colorProfile(2,zeros(3),[eps(0) 1 1]),cfg), ...
        'ALEV4:ColorUnderflow');
    reject(@()alev4.developSyntheticRaw(source,colorProfile(.5,diag([realmax 1 1]),[1 1 1]),cfg), ...
        'ALEV4:ColorOverflow');
    cfg.gain_dn_per_e = realmin;
    reject(@()alev4.developSyntheticRaw(source, ...
        colorProfile(1,[2 2 -2;0 0 0;0 0 0],[1 1 1]),cfg),'ALEV4:ColorOverflow');
    reject(@()alev4.developSyntheticRaw(source,colorProfile(1,eye(3),[1 1 1]),cfg), ...
        'ALEV4:LogC4Overflow');
    source.raw_dn(:) = 3;
    result = alev4.developSyntheticRaw(source,colorProfile(1),cfg);
    options = struct('input_domain','camera_rgb_as_linear_srgb');
    preview = alev4.renderColorPreview(result,options);
    assert(preview.invalid_pixel_count==4 && preview.unknown_reconstruction_pixel_count==0);
    assert(all(all(preview.rgb(:,:,1)==255)) && all(all(preview.rgb(:,:,2)==0)) && ...
        all(all(preview.rgb(:,:,3)==255)));
    options.exposure_stops = 1;
    reject(@()alev4.renderColorPreview(result,options),'ALEV4:PreviewOverflow');
    source.raw_dn(:) = 1; assert(isequal(source,saved));
    metrics = struct('known_invalid_arithmetic_rejections',6, ...
        'finite_invalid_preview_control',true,'all_zero_mapping_does_not_bypass_white_balance',true);
end

function metrics = cancelledSupport()
    cfg = singleFixture([2 2]);
    source = struct('raw_dn',uint16(ones(2)), ...
        'physical_saturation_known',logical([0 1;1 1]), ...
        'full_well_saturated',logical([0 0;1 0]));
    profile = colorProfile(2,[1 -1 0;0 0 0;eps(0) 0 0],[1 1 1]);
    result = alev4.developSyntheticRaw(source,profile,cfg);
    assert(all(result.demosaic.rgb(:)==.5) && all(result.awg4.rgb(:)==0));
    % R is unknown, one G is known invalid, and B is known valid. Row one
    % cancels, row three underflows, while row two has empty input support.
    masks = result.awg4.masks;
    assert(all(masks.observed_usable(:)));
    assert(isequal(masks.reconstruction_known(:,:,1),logical([1 0;1 1])));
    assert(~any(any(masks.reconstruction_valid(:,:,1))));
    assert(all(all(masks.reconstruction_known(:,:,2))) && all(all(masks.reconstruction_valid(:,:,2))));
    assert(~any(any(masks.reconstruction_known(:,:,3))) && ~any(any(masks.reconstruction_valid(:,:,3))));
    assert(isequal(result.logc4.masks,masks));
    options = struct('invalid_rgb',[.25 .5 .75]);
    preview = alev4.renderColorPreview(result,options);
    expected = repmat(reshape(uint8([64 128 191]),1,1,3),2,2,1); expected(1,2,:) = 0;
    assert(isequal(preview.rgb,expected));
    assert(preview.invalid_pixel_count==3 && preview.unknown_reconstruction_pixel_count==1);
    source.full_well_saturated(2,2) = true;
    excluded = alev4.developSyntheticRaw(source,profile,cfg);
    assert(~any(any(excluded.demosaic.masks.reconstruction_valid(:,:,3))));
    assert(isequal(excluded.awg4,result.awg4) && isequal(excluded.logc4,result.logc4));
    assert(isequal(alev4.renderColorPreview(excluded,options),preview));
    assert(isequal(excluded,alev4.colorValidateResult(excluded)));
    metrics = struct('numerically_zero_output_components',12,'invalid_pixels',3, ...
        'unknown_pixels',1,'zero_row_known_valid',true,'excluded_blue_saturation_has_no_effect',true);
end

function metrics = dualKnowledge()
    cfg = alev4.createDualGainSensor(struct('sensor',struct('image_size',[2 2], ...
        'wavelength_nm',550,'bin_width_nm',1,'qe',[1 1 1],'pixel_pitch_m',1, ...
        'fill_factor',1,'full_well_e',1024,'shot_noise',false), ...
        'high_gain',struct('gain_dn_per_e',4,'black_level_dn',0,'read_noise_e',0,'adc_bits',8), ...
        'low_gain',struct('gain_dn_per_e',1,'black_level_dn',0,'read_noise_e',0,'adc_bits',8), ...
        'merge',struct('start_e',32,'end_e',48)));
    source = struct('high_gain',struct('raw_dn',uint16([255 255;0 255])), ...
        'low_gain',struct('raw_dn',uint16([64 64;0 64])));
    profile = colorProfile(128,[1 -1 0;0 0 0;0 0 1],[1 1 1]);
    original = alev4.developSyntheticRaw(source,profile,cfg);
    usable = logical([1 1;0 1]);
    assert(isequal(original.normalized.electrons,[64 64;0 64]));
    assert(isequal(original.normalized.masks.observed_usable,usable));
    assert(isequal(original.normalized.masks.reconstruction_known,~usable));
    assert(~any(original.normalized.masks.reconstruction_valid(:)));
    assert(~any(original.normalized.masks.paths.high_gain.usable(:)));
    assert(~any(original.normalized.masks.paths.low_gain.adc_clipping_known(:)));
    preview = alev4.renderColorPreview(original);
    assert(preview.invalid_pixel_count==3 && preview.unknown_reconstruction_pixel_count==1);
    for name = {'high_gain','low_gain'}
        path = source.(name{1}); path.adc_clipping_known = true(2);
        path.adc_low_clipped = path.raw_dn==0; path.adc_high_clipped = path.raw_dn==255;
        source.(name{1}) = path;
    end
    diagnosed = alev4.developSyntheticRaw(source,profile,cfg);
    assert(isequal(diagnosed.demosaic,original.demosaic) && isequal(diagnosed.awg4,original.awg4));
    assert(isequal(alev4.renderColorPreview(diagnosed),preview));
    source.full_well_saturated = false(2);
    known = alev4.developSyntheticRaw(source,profile,cfg);
    preview = alev4.renderColorPreview(known);
    assert(preview.invalid_pixel_count==3 && preview.unknown_reconstruction_pixel_count==0);
    source.full_well_saturated(1,1) = true;
    saturated = alev4.developSyntheticRaw(source,profile,cfg);
    preview = alev4.renderColorPreview(saturated);
    assert(preview.invalid_pixel_count==4 && preview.unknown_reconstruction_pixel_count==0);
    for candidate = {diagnosed,known,saturated}
        assert(isequal(candidate{1}.normalized.electrons,original.normalized.electrons));
        assert(isequal(candidate{1}.awg4.rgb,original.awg4.rgb));
        assert(isequal(candidate{1}.logc4.rgb,original.logc4.rgb));
        assert(isequal(candidate{1},alev4.colorValidateResult(candidate{1})));
    end
    metrics = struct('diagnostic_variants',4,'low_path_rescued_sites',3, ...
        'finite_both_invalid_fallback_sites',1,'physical_diagnostics_do_not_change_color_values',true);
end

function metrics = inventoryBounds()
    large = sparse(1e8,1); description = whos('large');
    assert(description.bytes<1e6 && alev4.colorNumericSamples(large)==1e8);
    reject(@()alev4.colorNumericSamples(sparse(100000001,1)),'ALEV4:ColorSize');
    half = sparse(50000000,1);
    assert(alev4.colorNumericSamples({half,half})==1e8);
    reject(@()alev4.colorNumericSamples({half,half,true}),'ALEV4:ColorSize');
    assert(alev4.colorNumericSamples(nested(64))==1);
    reject(@()alev4.colorNumericSamples(nested(65)),'ALEV4:ColorSize');
    assert(alev4.colorNumericSamples(cell(1,9999))==0);
    reject(@()alev4.colorNumericSamples(cell(1,10000)),'ALEV4:ColorSize');
    fields = struct();
    for k = 1:256, fields.(sprintf('field_%03d',k)) = 1; end
    assert(alev4.colorNumericSamples(fields)==256);
    fields.field_257 = 1;
    reject(@()alev4.colorNumericSamples(fields),'ALEV4:ColorSize');
    metrics = struct('accepted_represented_values',1e8,'sparse_fixture_bytes',description.bytes, ...
        'accepted_depth',64,'accepted_nodes',10000,'accepted_struct_fields',256, ...
        'adjacent_boundary_rejections',5,'repeated_aliases_count_separately',true);
end

function metrics = nestedSources()
    cfg = singleFixture([2 2]); source = struct('raw_dn',uint16(ones(2)));
    profile = colorProfile(1,eye(3),[1 1 1]);
    original = alev4.developSyntheticRaw(source,profile,cfg);
    source.ignored_history = nested(62);
    assert(isequal(alev4.developSyntheticRaw(source,profile,cfg),original));
    source.ignored_history = nested(63);
    reject(@()alev4.normalizeSyntheticRaw(source,profile,cfg),'ALEV4:ColorSize');
    reject(@()alev4.developSyntheticRaw(source,profile,cfg),'ALEV4:ColorSize');
    bad = original; bad.extra = nested(63);
    reject(@()alev4.colorValidateResult(bad),'ALEV4:InvalidColorResult');
    bad.extra = nested(64);
    reject(@()alev4.colorValidateResult(bad),'ALEV4:ColorSize');
    metrics = struct('accepted_ignored_nested_cells',62,'source_and_replay_boundary_rejections',4, ...
        'ignored_history_does_not_change_retained_result',true);
end

function metrics = sourceBudget()
    metrics = withAllocationSentinels(@exactSourceBudgets);
end

function metrics = exactSourceBudgets()
    cfg = singleFixture([2 2]);
    geometry = alev4.createSensorGeometry(struct('full_grid_size',[2 2],'pixel_pitch_m',1));
    source = struct('schema_version','1.0','readout_mode','single','configuration',cfg, ...
        'geometry',geometry,'readout',struct('raw_dn',uint16(ones(2))), ...
        'format','ALEV4-SYNTHETIC-STRUCTURED-NOISE','result_kind','spatial_exposure', ...
        'spatial_baseline',struct('readout',struct('raw_dn',sparse(0,1))));
    budgets = zeros(1,2);
    for mapped = 0:1
        profile = colorProfile(1);
        if mapped, profile = colorProfile(1,eye(3),[1 1 1]); end
        source.spatial_baseline.readout.raw_dn = sparse(0,1);
        % Independent inventory: 15 sensor + 9 geometry + 4 observed RAW +
        % one reference; an explicit matrix/gains adds twelve values.
        base = 29+12*mapped;
        assert(alev4.colorNumericSamples({source,profile,[]})==base);
        expected = alev4.developSyntheticRaw(source,profile);
        budgets(mapped+1) = 1e8-base-128*4;
        source.spatial_baseline.readout.raw_dn = sparse(budgets(mapped+1),1);
        actual = alev4.developSyntheticRaw(source,profile);
        assert(isequal(actual,expected) && isequal(actual,alev4.colorValidateResult(actual)));
        reject(@()alev4.developSyntheticRaw(source,profile,cfg),'ALEV4:ColorSize');
        source.spatial_baseline.readout.raw_dn = sparse(budgets(mapped+1)+1,1);
        reject(@()alev4.developSyntheticRaw(source,profile),'ALEV4:ColorSize');
    end
    metrics = struct('exact_boundary_developments',2,'ignored_baseline_values',budgets, ...
        'adjacent_or_duplicated_configuration_rejections',4,'source_kind','structured_spatial', ...
        'large_sparse_scan_and_expansion_guarded',true);
end

function metrics = allocationPreflight()
    metrics = withAllocationSentinels(@guardedPreflight);
end

function metrics = guardedPreflight()
    cfg = singleFixture([400000 2]); source = struct('raw_dn',sparse(400000,2));
    profile = colorProfile(1);
    reject(@()alev4.normalizeSyntheticRaw(source,profile,cfg),'ALEV4:ColorSize');
    reject(@()alev4.developSyntheticRaw(source,profile,cfg),'ALEV4:ColorSize');
    cfg = singleFixture([2 2]); source = struct('raw_dn',uint16(ones(2)));
    result = alev4.developSyntheticRaw(source,profile,cfg);
    source.physical_saturation_known = logical(sparse(1e8,1));
    reject(@()alev4.normalizeSyntheticRaw(source,profile,cfg),'ALEV4:ColorSize');
    reject(@()alev4.developSyntheticRaw(source,profile,cfg),'ALEV4:ColorSize');
    result.normalized.mosaic = sparse(1e8,1);
    reject(@()alev4.colorValidateResult(result),'ALEV4:ColorSize');
    metrics = struct('guarded_public_rejections',5,'represented_active_photosites',800000, ...
        'oversized_logical_diagnostic_values',1e8,'oversized_retained_mosaic_values',1e8, ...
        'full_and_isfinite_sentinels_verified',true);
end

function cfg = singleFixture(dimensions)
    cfg = alev4.createBaselineSensor(struct('image_size',dimensions, ...
        'wavelength_nm',550,'bin_width_nm',1,'qe',[1 1 1],'pixel_pitch_m',1, ...
        'fill_factor',1,'full_well_e',1024,'read_noise_e',0,'gain_dn_per_e',1, ...
        'black_level_dn',0,'adc_bits',8,'shot_noise',false));
end

function profile = colorProfile(reference,matrix,gains)
    values = struct('reference_e',reference);
    if nargin>1
        values.mapping = struct('matrix_camera_to_awg4',matrix,'white_balance_gains',gains, ...
            'input_domain','camera_rgb_linear','output_domain','awg4_linear','channel_order','RGB', ...
            'matrix_convention','column_vector','illuminant_assumption','Assumed numerical fixture', ...
            'reference_white_assumption','Assumed unit neutral','source_ids',{{'ASSUMED-EDGE-FIXTURE'}}, ...
            'parameter_classification','assumed');
    end
    profile = alev4.createColorProfile(values);
end

function value = nested(depth)
    value = 0;
    for k = 1:depth, value = {value}; end
end

function metrics = withAllocationSentinels(action)
    folder = tempname(); mkdir(folder); old_path = path; old_warning = warning;
    guard = onCleanup(@()removeSentinels(folder,old_path,old_warning)); %#ok<NASGU>
    for name = {'full','isfinite'}
        code = sprintf(['function value=%s(input)\n' ...
            'if issparse(input) && numel(input)>100000\n' ...
            'error(''ALEV4Test:ColorAllocationReached'',''Large sparse conversion or scan reached.'');\n' ...
            'end\nvalue=builtin(''%s'',input);\nend\n'],name{1},name{1});
        fid = fopen(fullfile(folder,[name{1} '.m']),'wb'); assert(fid>=0);
        fwrite(fid,code,'char'); assert(fclose(fid)==0);
    end
    warning('off','Octave:shadowed-function'); warning('off','MATLAB:dispatcher:nameConflict');
    addpath(folder,'-begin'); clear('full','isfinite'); rehash;
    probe = sparse(200000,1);
    reject(@()full(probe),'ALEV4Test:ColorAllocationReached');
    reject(@()isfinite(probe),'ALEV4Test:ColorAllocationReached');
    metrics = action();
end

function removeSentinels(folder,old_path,old_warning)
    path(old_path); clear('full','isfinite'); rehash;
    % Reset temporary per-identifier entries before restoring the snapshot;
    % Octave otherwise retains newly added warning identifiers in its state.
    warning('on','all'); warning(old_warning);
    if isfolder(folder), rmdir(folder,'s'); end
end

function reject(action,identifier)
    before = rng; caught = false;
    try, action(); catch err
        caught = true;
        assert(strcmp(err.identifier,identifier),'Expected %s, received %s: %s', ...
            identifier,err.identifier,err.message);
    end
    assert(caught,'Expected rejection %s.',identifier);
    assert(isequal(before,rng),'A rejected numerical-edge call changed caller RNG state.');
end
