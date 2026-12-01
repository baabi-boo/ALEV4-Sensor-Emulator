function report = test_phase5_pipeline()
%TEST_PHASE5_PIPELINE Composite domains, observed-only replay and mutations.
    caller_rng = rng;
    guard = onCleanup(@() rng(caller_rng)); %#ok<NASGU>
    names = {'unmapped_exact_schema_and_camera_rgb_stop', ...
        'mapped_independent_scalar_chain_and_curve_sources', ...
        'direct_single_and_dual_legacy_readouts', ...
        'spatial_single_and_dual_source_identity', ...
        'structured_single_and_dual_observed_selection', ...
        'structured_spatial_selected_readout_not_baseline', ...
        'configuration_resolution_matches_normalizer', ...
        'all_cfa_crop_parities_and_direct_geometry', ...
        'unknown_partial_and_known_diagnostic_replay', ...
        'observed_inputs_ignore_hidden_truth_and_retained_merge', ...
        'mapped_masks_and_known_valid_zero_rows', ...
        'exact_operation_order_and_empty_stage_contract', ...
        'complete_nested_schema_mutations_reject', ...
        'all_numeric_logical_leaf_native_classes_reject', ...
        'fixed_domain_unit_stage_and_source_labels_reject', ...
        'every_deterministic_stage_value_mutation_rejects', ...
        'derived_masks_and_invalid_diagnostic_mutations_reject', ...
        'profile_configuration_and_geometry_mismatches_reject', ...
        'whole_input_and_retained_replay_preflight_closure', ...
        'numeric_failures_shapes_and_signed_zero_bits', ...
        'success_failure_rng_repeatability_and_input_immutability'};
    testUnmapped();
    oracle_error = testMappedOracle();
    direct_cases = testDirect();
    spatial_cases = testEnvelope('spatial');
    structured_cases = testEnvelope('structured');
    structured_spatial_cases = testEnvelope('structured_spatial');
    testConfiguration();
    cfa_cases = testGeometry();
    diagnostic_cases = testDiagnostics();
    testHiddenTruth();
    testMappedMasks();
    order_rejections = testOrderAndEmpty();
    schema_rejections = testSchemaMutations();
    class_rejections = testNativeClasses();
    label_rejections = testLabels();
    stage_rejections = testStageMutations();
    mask_rejections = testMaskMutations();
    testInputMismatches();
    preflight_cases = testPreflight();
    testNumericFailures();
    testIsolation();
    tests = repmat(struct('name', '', 'status', 'passed', 'passed', true), 1, numel(names));
    for k = 1:numel(names), tests(k).name = names{k}; end
    metrics = struct('source_readout_mapping_cases', direct_cases + spatial_cases + ...
        structured_cases + structured_spatial_cases, 'cfa_crop_cases', cfa_cases, ...
        'diagnostic_replay_cases', diagnostic_cases, ...
        'maximum_scalar_logc4_error', oracle_error, 'scalar_logc4_tolerance', 4e-15, ...
        'order_and_empty_rejections', order_rejections, ...
        'nested_schema_rejections', schema_rejections, ...
        'native_class_rejections', class_rejections, 'fixed_label_rejections', label_rejections, ...
        'retained_stage_rejections', stage_rejections, 'mask_rejections', mask_rejections, ...
        'preflight_cases', preflight_cases, 'reservation_values_per_photosite', 128, ...
        'maximum_represented_values', 1e8, 'expected_random_draws', 0);
    report = struct('suite', 'phase5_pipeline', 'status', 'passed', 'passed', true, ...
        'test_count', numel(names), 'tests', tests, 'metrics', metrics);
    fprintf('PASS: Phase 5 composite color pipeline, %d test groups.\n', numel(names));
end

function testUnmapped()
    cfg = singleFixture([2 3]); profile = colorProfile(false);
    source = struct('raw_dn', uint16([0 4 5; 15 255 63]));
    result = alev4.developSyntheticRaw(source, profile, cfg);
    required = {'format', 'schema_version', 'result_kind', 'profile', ...
        'normalized', 'demosaic', 'awg4', 'logc4', 'operation_order', ...
        'parameter_classification', 'synthetic', 'calibrated_alev4', 'authentic_arriraw'};
    assert(isequal(fieldnames(result), required.'));
    assert(strcmp(result.format, 'ALEV4-SYNTHETIC-COLOR'));
    assert(strcmp(result.schema_version, '1.0') && strcmp(result.result_kind, 'sensor_development'));
    assert(isequal(result.profile, profile) && strcmp(result.parameter_classification, 'assumed'));
    assert(isequal(result.synthetic, true) && isequal(result.calibrated_alev4, false));
    assert(isequal(result.authentic_arriraw, false));
    assert(isa(result.awg4, 'double') && isequal(size(result.awg4), [0 0]) && ~issparse(result.awg4));
    assert(isa(result.logc4, 'double') && isequal(size(result.logc4), [0 0]) && ~issparse(result.logc4));
    assert(isequal(result.operation_order, baseOrder()));
    assert(strcmp(result.demosaic.domain, 'camera_rgb_linear') && strcmp(result.demosaic.units, 'relative'));
    assert(isequal(result.normalized.electrons, [-2.125 -.125 .375; 5.375 125.375 29.375]));
    expected = scalarDemosaic(result.normalized.electrons / 8, cfg.cfa_pattern);
    assert(isequal(result.demosaic.rgb, expected));
    assert(isequal(result, alev4.colorValidateResult(result)));
end

function maximum_error = testMappedOracle()
    cfg = singleFixture([3 5]); profile = colorProfile(true);
    raw = uint16([0 4 12 8 16; 20 24 28 255 32; 36 40 44 48 52]);
    source = struct('raw_dn', raw, 'full_well_saturated', false(3, 5));
    result = alev4.developSyntheticRaw(source, profile, cfg);
    % Independent scalar reconstruction and neighborhoods feed independent
    % scalar M*diag(g) and a component curve, without using retained stages.
    expected_mosaic = (double(raw) - 4.25) / 16;
    expected_camera = scalarDemosaic(expected_mosaic, 'RGGB');
    expected_awg = zeros(3, 5, 3);
    expected_log = zeros(3, 5, 3);
    matrix = profile.mapping.matrix_camera_to_awg4;
    gains = profile.mapping.white_balance_gains;
    for row = 1:3
        for column = 1:5
            for output = 1:3
                value = 0;
                for input = 1:3
                    value = value + matrix(output, input) * ...
                        (gains(input) * expected_camera(row, column, input));
                end
                expected_awg(row, column, output) = value;
                expected_log(row, column, output) = scalarLogC4(value);
            end
        end
    end
    assert(isequal(result.normalized.mosaic, expected_mosaic));
    assert(isequal(result.demosaic.rgb, expected_camera));
    assert(isequal(result.awg4.rgb, expected_awg));
    maximum_error = max(abs(result.logc4.rgb(:) - expected_log(:)));
    assert(maximum_error <= 4e-15);
    assert(any(result.awg4.rgb(:) < 0) && any(result.awg4.rgb(:) > 1));
    assert(any(result.logc4.rgb(:) < 0));
    log_fields = {'schema_version', 'stage', 'domain', 'units', 'channel_order', ...
        'rgb', 'masks', 'source_ids'};
    assert(isequal(fieldnames(result.logc4), log_fields.'));
    assert(strcmp(result.logc4.stage, 'logc4_encode') && strcmp(result.logc4.domain, 'awg4_logc4'));
    assert(strcmp(result.logc4.units, 'LogC4') && strcmp(result.logc4.channel_order, 'RGB'));
    assert(isequal(result.logc4.source_ids, {'S5-01', 'S5-03'}));
    assert(isequal(result.logc4.masks, result.awg4.masks));
    assert(isequal(result.operation_order, [baseOrder() ...
        {'explicit_white_balance', 'assumed_camera_to_awg4', 'logc4_encode'}]));
    assert(isequal(result, alev4.colorValidateResult(result)));
end

function count = testDirect()
    configs = {singleFixture([2 3]), dualFixture([2 3])};
    input = [0 2 8; 20 60 150]; count = 0;
    for mode = 1:2
        cfg = configs{mode};
        if mode == 1
            source = alev4.simulateExposure(input, cfg, 1, 6101);
        else
            source = alev4.simulateDualGainExposure(input, cfg, 1, 6102);
        end
        for mapped = 0:1
            profile = colorProfile(logical(mapped));
            result = alev4.developSyntheticRaw(source, profile, cfg);
            assert(strcmp(result.normalized.source_kind, 'direct'));
            assert(strcmp(result.normalized.source_stage, 'direct'));
            assert(isequal(result.normalized.geometry, []));
            assert(isequal(result.normalized, alev4.normalizeSyntheticRaw(source, profile, cfg)));
            assert(isequal(result, alev4.colorValidateResult(result)));
            count = count + 1;
        end
    end
end

function count = testEnvelope(kind)
    [single, dual, geometry, grid, input, model] = spatialFixture();
    configs = {single, dual}; count = 0;
    for mode = 1:2
        cfg = configs{mode};
        if strcmp(kind, 'spatial')
            source = alev4.simulateSpatialExposure(input, grid, geometry, cfg, .5, ...
                6200+mode, struct('input_stage', 'post_optics'));
        elseif strcmp(kind, 'structured')
            source = alev4.simulateStructuredExposure(input(2:3, 2:4), cfg, .5, ...
                6300+mode, model, geometry);
        else
            source = alev4.simulateStructuredSpatialExposure(input, grid, geometry, cfg, ...
                .5, 6400+mode, model, struct('input_stage', 'post_optics'));
        end
        for mapped = 0:1
            profile = colorProfile(logical(mapped));
            result = alev4.developSyntheticRaw(source, profile);
            assert(strcmp(result.normalized.source_kind, kind));
            assert(strcmp(result.normalized.source_stage, 'readout'));
            assert(isequal(result.normalized.geometry, geometry));
            assert(isequal(result.normalized.configuration, cfg));
            direct = alev4.developSyntheticRaw(source.readout, profile, cfg);
            assert(isequal(result.normalized.electrons, direct.normalized.electrons));
            assert(isequal(result.demosaic, direct.demosaic));
            assert(isequal(result.awg4, direct.awg4) && isequal(result.logc4, direct.logc4));
            assert(isequal(result, alev4.colorValidateResult(result)));
            if strcmp(kind, 'structured_spatial')
                baseline = alev4.developSyntheticRaw(source.spatial_baseline.readout, profile, cfg);
                assert(any(result.normalized.electrons(:) ~= baseline.normalized.electrons(:)));
                changed = source; changed.spatial_baseline = struct('readout', 'ignored history');
                assert(isequal(result, alev4.developSyntheticRaw(changed, profile)));
            end
            count = count + 1;
        end
    end
end

function testConfiguration()
    cfg = singleFixture([2 3]); profile = colorProfile(false);
    source = struct('raw_dn', uint16([0 4 5; 15 255 63]));
    expectError(@() alev4.developSyntheticRaw(source, profile), 'ALEV4:MissingRawConfiguration');
    expected = alev4.developSyntheticRaw(source, profile, cfg);
    source.configuration = cfg;
    assert(isequal(expected, alev4.developSyntheticRaw(source, profile)));
    equivalent = cfg; equivalent.image_size = uint16([2; 3]);
    equivalent.cfa_pattern = 'rggb'; equivalent.gain_dn_per_e = single(2);
    assert(isequal(expected, alev4.developSyntheticRaw(source, profile, equivalent)));
    conflict = cfg; conflict.black_level_dn = 4.5;
    expectError(@() alev4.developSyntheticRaw(source, profile, conflict), 'ALEV4:RawConfigurationConflict');
    expectError(@() alev4.developSyntheticRaw(source, profile, []), 'ALEV4:InvalidRawConfiguration');
    source.configuration = rmfield(cfg, 'gain_dn_per_e');
    expectError(@() alev4.developSyntheticRaw(source, profile, cfg), 'ALEV4:InvalidRawConfiguration');
    expectError(@() alev4.developSyntheticRaw(source), 'ALEV4:ColorDevelopmentArguments');
    expectError(@() alev4.colorValidateResult(), 'ALEV4:ColorValidationArguments');
end

function count = testGeometry()
    patterns = {'RGGB', 'GRBG', 'GBRG', 'BGGR'}; count = 0;
    for p = 1:4
        for row = 1:2
            for column = 1:2
                geometry = alev4.createSensorGeometry(struct('full_grid_size', [5 6], ...
                    'active_roi', [row column 3 5], 'pixel_pitch_m', 1, ...
                    'origin_xy_m', [-3 7], 'full_grid_cfa_pattern', patterns{p}));
                cfg = alev4.bindSensorGeometry(singleFixture([3 5]), geometry, 'derive');
                source = struct('raw_dn', uint16(reshape(1:15, 3, 5)), 'geometry', geometry);
                result = alev4.developSyntheticRaw(source, colorProfile(false), cfg);
                assert(isequal(result.normalized.geometry, geometry));
                assert(strcmp(result.normalized.source_kind, 'direct'));
                expected = scalarDemosaic((double(source.raw_dn)-4.25)/16, cfg.cfa_pattern);
                assert(isequal(result.demosaic.rgb, expected));
                assert(isequal(result, alev4.colorValidateResult(result)));
                count = count + 1;
            end
        end
    end
end

function count = testDiagnostics()
    [single, dual, geometry] = spatialFixture(); configs = {single, dual};
    kinds = {'direct', 'spatial', 'structured', 'structured_spatial'};
    known_values = {false(2, 3), logical([0 1 1; 1 0 1]), true(2, 3)};
    count = 0;
    for mode = 1:2
        for k = 1:numel(known_values)
            known = known_values{k};
            readout = decodedObservation(mode);
            readout.physical_saturation_known = known;
            readout.full_well_saturated = known & logical([0 0 1; 0 0 0]);
            if mode == 1
                readout = setDiagnostics(readout, known);
            else
                readout.high_gain = setDiagnostics(readout.high_gain, known);
                readout.low_gain = setDiagnostics(readout.low_gain, fliplr(known));
            end
            for source_index = 1:numel(kinds)
                source = envelope(readout, configs{mode}, geometry, kinds{source_index});
                for mapped = 0:1
                    result = alev4.developSyntheticRaw(source, colorProfile(logical(mapped)));
                    assert(isequal(result.normalized.masks.physical_saturation_known, known));
                    assert(isequal(result, alev4.colorValidateResult(result)));
                    assert(strcmp(result.normalized.source_kind, kinds{source_index}));
                    if mapped
                        assert(isequal(result.logc4.masks, result.awg4.masks));
                    end
                    count = count + 1;
                end
            end
        end
    end
end

function testHiddenTruth()
    cfg = dualFixture([2 3]); profile = colorProfile(true);
    source = alev4.applyDualGainNoise([0 2 8; 20 60 150], cfg, 6500);
    expected = alev4.developSyntheticRaw(source, profile, cfg);
    changed = source;
    changed.expected_electrons = Inf;
    changed.collected_electrons = NaN;
    changed.signal_electrons = -1e99;
    changed.high_gain.read_electrons = -Inf;
    changed.low_gain.preclip_dn = complex(NaN, 1);
    changed.merged = struct('electrons', 0, 'valid', true);
    assert(isequal(expected, alev4.developSyntheticRaw(changed, profile, cfg)));
    single = singleFixture([2 3]);
    source = alev4.applyNoise([0 2 8; 20 60 150], single, 6501);
    expected = alev4.developSyntheticRaw(source, profile, single);
    source.expected_electrons = 1e99; source.read_electrons = -1e99;
    assert(isequal(expected, alev4.developSyntheticRaw(source, profile, single)));
end

function testMappedMasks()
    cfg = singleFixture([2 3]); profile = colorProfile(true);
    profile.mapping.matrix_camera_to_awg4 = [0 0 0; 1 0 0; 0 0 1];
    source = struct('raw_dn', uint16([10 20 30; 40 50 60]));
    result = alev4.developSyntheticRaw(source, profile, cfg);
    assert(~any(result.demosaic.masks.reconstruction_known(:)));
    assert(all(all(result.awg4.masks.observed_usable(:,:,1))));
    assert(all(all(result.awg4.masks.reconstruction_known(:,:,1))));
    assert(all(all(result.awg4.masks.reconstruction_valid(:,:,1))));
    assert(~any(any(result.awg4.masks.reconstruction_known(:,:,2))));
    assert(~any(any(result.awg4.masks.reconstruction_valid(:,:,2))));
    assert(all(all(result.awg4.rgb(:,:,1) == 0)));
    assert(isequal(result.logc4.masks, result.awg4.masks));
    assert(isequal(result, alev4.colorValidateResult(result)));
end

function count = testOrderAndEmpty()
    unmapped = sampleResult(false); mapped = sampleResult(true); count = 0;
    candidates = {unmapped, mapped};
    for k = 1:numel(candidates)
        original = candidates{k};
        bad_values = {original.operation_order.', original.operation_order(1:end-1), ...
            original.operation_order([2 1 3:end]), [original.operation_order {'display_render'}], ...
            'observed_raw_reconstruction'};
        for n = 1:numel(bad_values)
            bad = original; bad.operation_order = bad_values{n};
            expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
            count = count + 1;
        end
    end
    bad_empties = {single([]), uint16([]), false(0, 0), zeros(0, 3), cell(0, 0), struct(), sparse([])};
    for field = {'awg4', 'logc4'}
        for k = 1:numel(bad_empties)
            bad = unmapped; bad.(field{1}) = bad_empties{k};
            expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
            count = count + 1;
        end
        bad = mapped; bad.(field{1}) = [];
        expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
        count = count + 1;
    end
end

function count = testSchemaMutations()
    original = sampleResult(true);
    paths = collectPaths(original, {}, 'struct'); count = 0;
    for k = 1:numel(paths)
        value = getAt(original, paths{k}); names = fieldnames(value);
        missing = rmfield(value, names{1});
        extra = value; extra.unrecognized_field = true;
        for replacement = {missing, extra}
            bad = setAt(original, paths{k}, replacement{1});
            expectAnyError(@() alev4.colorValidateResult(bad));
            count = count + 1;
        end
    end
    bad = original; bad.logc4.source_ids = {'S5-01', 'S5-03', 'invented'};
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    count = count + 1;
end

function count = testNativeClasses()
    originals = {sampleResult(false), sampleResult(true), sampleDualResult()}; count = 0;
    for fixture = 1:numel(originals)
        original = originals{fixture};
        paths = collectPaths(original, {}, 'numeric');
        for k = 1:numel(paths)
            value = getAt(original, paths{k});
            if isa(value, 'double'), changed = single(value); else, changed = double(value); end
            bad = setAt(original, paths{k}, changed);
            expectAnyError(@() alev4.colorValidateResult(bad));
            count = count + 1;
        end
    end
    original = sampleResult(true);
    bad = original; bad.normalized.mosaic = sparse(bad.normalized.mosaic);
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    bad = original; bad.normalized.configuration.qe = sparse(bad.normalized.configuration.qe);
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    bad = original; bad.profile.mapping.matrix_camera_to_awg4 = sparse(bad.profile.mapping.matrix_camera_to_awg4);
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    count = count + 3;
end

function count = testLabels()
    original = sampleResult(true); count = 0;
    stages = {'normalized', 'demosaic', 'awg4', 'logc4'};
    for k = 1:numel(stages)
        stage = original.(stages{k});
        for name = {'schema_version', 'stage', 'domain', 'units', 'channel_order', ...
                'method', 'boundary_policy'}
            if isfield(stage, name{1})
                bad = original; bad.(stages{k}).(name{1}) = 'unsupported';
                expectAnyError(@() alev4.colorValidateResult(bad));
                count = count + 1;
            end
        end
    end
    for name = {'format', 'schema_version', 'result_kind', 'parameter_classification'}
        bad = original; bad.(name{1}) = 'unsupported';
        expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult'); count = count + 1;
    end
    for name = {'source_kind', 'source_stage', 'readout_mode', 'cfa_pattern'}
        bad = original; bad.normalized.(name{1}) = 'unsupported';
        expectAnyError(@() alev4.colorValidateResult(bad)); count = count + 1;
    end
    bad = original; bad.normalized.source_stage = 'readout';
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    bad = original; bad.normalized.source_kind = 'spatial'; bad.normalized.source_stage = 'readout';
    expectAnyError(@() alev4.colorValidateResult(bad));
    bad = original; bad.logc4.source_ids = {'S5-03', 'S5-01'};
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    bad = original; bad.logc4.source_ids = {'S5-01'; 'S5-03'};
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    count = count + 4;
end

function count = testStageMutations()
    original = sampleResult(true); count = 0;
    paths = {{'normalized', 'electrons'}, {'normalized', 'mosaic'}, ...
        {'demosaic', 'rgb'}, {'awg4', 'rgb'}, {'logc4', 'rgb'}};
    for k = 1:numel(paths)
        value = getAt(original, paths{k});
        mutated = value; mutated(1) = mutated(1) + eps(mutated(1));
        assert(mutated(1) ~= value(1));
        bad = setAt(original, paths{k}, mutated);
        expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult'); count = count + 1;
        mutated = value; mutated(1) = Inf;
        bad = setAt(original, paths{k}, mutated);
        expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult'); count = count + 1;
        mutated = reshape(value, 1, numel(value));
        bad = setAt(original, paths{k}, mutated);
        expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult'); count = count + 1;
    end
    % A coupled downstream mutation cannot use the changed retained mosaic
    % as authoritative input: normalization is replayed from RAW first.
    bad = original; bad.normalized.mosaic = 2 * bad.normalized.mosaic;
    bad.demosaic.rgb = 2 * bad.demosaic.rgb;
    bad.awg4.rgb = 2 * bad.awg4.rgb;
    bad.logc4.rgb = alev4.logC4Encode(bad.awg4.rgb);
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult'); count = count + 1;
    bad = original; bad.normalized.observed.raw_dn(2, 1) = bad.normalized.observed.raw_dn(2, 1) + 1;
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult'); count = count + 1;
    bad = sampleDualResult(); bad.normalized.observed.low_gain.raw_dn(2, 3) = uint16(254);
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult'); count = count + 1;
end

function count = testMaskMutations()
    originals = {sampleResult(true), sampleDualResult()}; count = 0;
    for fixture = 1:numel(originals)
        original = originals{fixture};
        for stage = {'normalized', 'demosaic', 'awg4', 'logc4'}
            for name = {'observed_usable', 'reconstruction_known', 'reconstruction_valid'}
                bad = original; value = bad.(stage{1}).masks.(name{1}); value(1) = ~value(1);
                bad.(stage{1}).masks.(name{1}) = value;
                expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult'); count = count + 1;
            end
        end
        paths = fieldnames(original.normalized.masks.paths);
        for p = 1:numel(paths)
            for name = {'rail_low', 'rail_high', 'usable'}
                bad = original; value = bad.normalized.masks.paths.(paths{p}).(name{1});
                value(1) = ~value(1); bad.normalized.masks.paths.(paths{p}).(name{1}) = value;
                expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult'); count = count + 1;
            end
            bad = original; bad.normalized.masks.paths.(paths{p}).adc_high_clipped(2, 1) = true;
            expectAnyError(@() alev4.colorValidateResult(bad)); count = count + 1;
        end
        bad = original; bad.normalized.masks.physical_saturated(2, 1) = true;
        expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult'); count = count + 1;
        bad = original; bad.normalized.masks.physical_saturation_known(2, 1) = false;
        bad.normalized.masks.physical_saturated(2, 1) = true;
        expectAnyError(@() alev4.colorValidateResult(bad)); count = count + 1;
        bad = original; bad.normalized.masks.observed_usable = sparse(bad.normalized.masks.observed_usable);
        expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult'); count = count + 1;
    end
end

function testInputMismatches()
    original = sampleResult(true);
    bad = original; bad.profile.reference_e = 16;
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    bad = original; bad.profile.mapping.white_balance_gains(1) = 3;
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    bad = original; bad.profile.mapping.matrix_camera_to_awg4(1, 2) = .75;
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    bad = original; bad.profile.mapping = [];
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    bad = original; bad.normalized.configuration.black_level_dn = 4.5;
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    bad = original; bad.normalized.configuration.cfa_pattern = 'rggb';
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    bad = original; bad.normalized.image_size = [3 2];
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    [single, ~, geometry] = spatialFixture();
    source = envelope(decodedObservation(1), single, geometry, 'structured');
    original = alev4.developSyntheticRaw(source, colorProfile(true));
    bad = original; bad.normalized.geometry.pixel_pitch_m = .5;
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:GeometryBindingConflict');
    bad = original; bad.normalized.geometry.active_roi = [1 2 2 3];
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:GeometryBindingConflict');
end

function count = testPreflight()
    cfg = singleFixture([2 400000]); source = struct('raw_dn', sparse(2, 400000));
    expectError(@() alev4.developSyntheticRaw(source, colorProfile(false), cfg), 'ALEV4:ColorSize');
    cfg = singleFixture([2 300000]); source = struct('raw_dn', sparse(2, 300000));
    message = expectError(@() alev4.developSyntheticRaw(source, colorProfile(true), cfg), 'ALEV4:ColorSize');
    assert(~isempty(strfind(message, 'Projected color result'))); %#ok<STREMP>
    for mapped = 0:1
        result = sampleResult(logical(mapped)); pixels = prod(result.normalized.image_size);
        values_per_pixel = 12 + 24 * mapped;
        prediction = alev4.colorNumericSamples({result.profile, result.normalized}) + ...
            values_per_pixel * pixels + 4;
        assert(prediction == alev4.colorNumericSamples(result));
        assert(prediction + 128 * pixels <= 1e8);
        assert(isequal(result, alev4.colorValidateResult(result)));
    end
    result = sampleResult(false); pixels = prod(result.normalized.image_size);
    count_without_electrons = alev4.colorNumericSamples(result) - pixels;
    budget = 1e8 - count_without_electrons - 128 * pixels;
    bad = result; bad.normalized.electrons = sparse(budget + 1, 1);
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:ColorSize');
    % Exactly at the reservation boundary, the invalid retained shape is
    % reached without ever densifying that ignored retained sparse leaf.
    bad.normalized.electrons = sparse(budget, 1);
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    bad = result; bad.extra = sparse(1e8, 1);
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:ColorSize');
    count = 7;
end

function testNumericFailures()
    cfg = singleFixture([1 3]);
    expectError(@() alev4.developSyntheticRaw(struct('raw_dn', uint16([1 2 3])), ...
        colorProfile(false), cfg), 'ALEV4:InvalidDemosaicInput');
    cfg = singleFixture([2 3]); source = struct('raw_dn', uint16(5*ones(2, 3)));
    profile = colorProfile(true); profile.mapping.white_balance_gains = [realmin*eps 1 1];
    expectError(@() alev4.developSyntheticRaw(source, profile, cfg), 'ALEV4:ColorUnderflow');
    profile = colorProfile(true); profile.mapping.matrix_camera_to_awg4 = 1e307*eye(3);
    expectError(@() alev4.developSyntheticRaw(source, profile, cfg), 'ALEV4:LogC4Overflow');
    cfg.black_level_dn = 4; cfg.gain_dn_per_e = 1;
    original = alev4.developSyntheticRaw(struct('raw_dn', uint16(4*ones(2, 3))), ...
        colorProfile(false), cfg);
    bad = original; bad.normalized.electrons(1) = -0.0;
    assert(~isequal(typecast(bad.normalized.electrons(:), 'uint64'), ...
        typecast(original.normalized.electrons(:), 'uint64')));
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    bad = original; bad.demosaic.rgb(1) = -0.0;
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    bad = original; bad.normalized.observed.raw_dn = double(bad.normalized.observed.raw_dn);
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
end

function testIsolation()
    cfg = singleFixture([2 3]); source = struct('raw_dn', sparse([0 4 5; 15 255 63]));
    profile = colorProfile(true); saved = {source, profile, cfg};
    rng(6701, 'twister'); before = rng;
    first = alev4.developSyntheticRaw(source, profile, cfg);
    assert(isequal(before, rng()) && isequal(saved, {source, profile, cfg}));
    saved_result = first;
    assert(isequal(first, alev4.colorValidateResult(first)));
    assert(isequal(before, rng()) && isequal(first, saved_result));
    rng(6702, 'twister'); before = rng;
    assert(isequal(first, alev4.developSyntheticRaw(source, profile, cfg)));
    assert(isequal(before, rng()));
    bad = first; bad.logc4.domain = 'camera_logc4'; saved_bad = bad;
    expectError(@() alev4.colorValidateResult(bad), 'ALEV4:InvalidColorResult');
    assert(isequal(before, rng()) && isequal(bad, saved_bad));
    invalid_profile = profile; invalid_profile.reference_e = realmin*eps;
    saved_bad = invalid_profile;
    expectError(@() alev4.developSyntheticRaw(source, invalid_profile, cfg), 'ALEV4:ColorNumericRange');
    assert(isequal(before, rng()) && isequal(invalid_profile, saved_bad));
    assert(isequal(saved, {source, profile, cfg}));
end

function result = sampleResult(mapped)
    cfg = singleFixture([2 3]);
    source = struct('raw_dn', uint16([0 4 5; 15 255 63]), ...
        'full_well_saturated', false(2, 3), ...
        'adc_low_clipped', logical([1 0 0; 0 0 0]), ...
        'adc_high_clipped', logical([0 0 0; 0 1 0]));
    result = alev4.developSyntheticRaw(source, colorProfile(mapped), cfg);
end

function result = sampleDualResult()
    cfg = dualFixture([2 3]); source = decodedObservation(2);
    source.full_well_saturated = false(2, 3);
    source.high_gain = setDiagnostics(source.high_gain, true(2, 3));
    source.low_gain = setDiagnostics(source.low_gain, true(2, 3));
    result = alev4.developSyntheticRaw(source, colorProfile(true), cfg);
end

function source = decodedObservation(mode)
    if mode == 1
        source = struct('raw_dn', uint16([0 20 255; 30 40 60]));
    else
        source = struct('high_gain', struct('raw_dn', uint16([0 90 255; 100 80 255])), ...
            'low_gain', struct('raw_dn', uint16([0 24 255; 20 40 80])));
    end
end

function path = setDiagnostics(path, known)
    path.adc_clipping_known = known;
    path.adc_low_clipped = known & path.raw_dn == 0;
    path.adc_high_clipped = known & path.raw_dn == 255;
end

function source = envelope(readout, configuration, geometry, kind)
    if strcmp(configuration.schema_version, '2.0'), mode = 'dual'; else, mode = 'single'; end
    if strcmp(kind, 'direct')
        source = readout; source.configuration = configuration; source.geometry = geometry;
    else
        source = struct('schema_version', '1.0', 'readout_mode', mode, ...
            'configuration', configuration, 'geometry', geometry, 'readout', readout);
        if ~strcmp(kind, 'spatial')
            source.format = 'ALEV4-SYNTHETIC-STRUCTURED-NOISE'; source.result_kind = 'exposure';
            if strcmp(kind, 'structured_spatial'), source.result_kind = 'spatial_exposure'; end
        end
    end
end

function cfg = singleFixture(dimensions)
    cfg = alev4.createBaselineSensor(struct('image_size', dimensions, ...
        'wavelength_nm', 550, 'bin_width_nm', 1, 'qe', [1 1 1], ...
        'pixel_pitch_m', 1, 'fill_factor', 1, 'full_well_e', 100, ...
        'read_noise_e', 0, 'gain_dn_per_e', 2, 'black_level_dn', 4.25, ...
        'adc_bits', 8, 'shot_noise', false));
end

function cfg = dualFixture(dimensions)
    cfg = alev4.createDualGainSensor(struct('sensor', struct('image_size', dimensions, ...
        'wavelength_nm', 550, 'bin_width_nm', 1, 'qe', [1 1 1], 'pixel_pitch_m', 1, ...
        'fill_factor', 1, 'full_well_e', 100, 'shot_noise', false), ...
        'high_gain', struct('gain_dn_per_e', 4, 'black_level_dn', 4.25, 'read_noise_e', 0, 'adc_bits', 8), ...
        'low_gain', struct('gain_dn_per_e', 1, 'black_level_dn', 8.5, 'read_noise_e', 0, 'adc_bits', 8), ...
        'merge', struct('start_e', 10, 'end_e', 30)));
end

function [single, dual, geometry, grid, input, model] = spatialFixture()
    geometry = alev4.createSensorGeometry(struct('full_grid_size', [4 5], ...
        'active_roi', [2 2 2 3], 'pixel_pitch_m', 1, 'origin_xy_m', [0 0]));
    single = singleFixture([2 3]); single.cfa_pattern = 'BGGR';
    dual = dualFixture([2 3]); dual.sensor.cfa_pattern = 'BGGR';
    grid = struct('x_edges_m', 0:5, 'y_edges_m', 0:4);
    input = [2 4 6 8 10; 4 8 12 16 20; 6 12 18 24 30; 8 16 24 32 40];
    model = alev4.createStructuredNoise([4 5], struct('prnu', 2, ...
        'dark_current_e_per_s', 3, 'dark_shot_noise', false, ...
        'shared', struct('fixed_offset_e', -1), 'single', struct('fixed_offset_e', .75), ...
        'high_gain', struct('fixed_offset_e', 1.25), 'low_gain', struct('fixed_offset_e', -2)));
end

function profile = colorProfile(mapped)
    overrides = struct('reference_e', 8);
    if mapped
        overrides.mapping = struct('matrix_camera_to_awg4', [1 .5 -.25; -.5 2 .125; .25 -.75 1.5], ...
            'white_balance_gains', [2 .5 4], 'input_domain', 'camera_rgb_linear', ...
            'output_domain', 'awg4_linear', 'channel_order', 'RGB', ...
            'matrix_convention', 'column_vector', 'illuminant_assumption', 'synthetic fixture illuminant', ...
            'reference_white_assumption', 'synthetic fixture white', ...
            'source_ids', {{'ASSUMED-PIPELINE-TEST'}}, 'parameter_classification', 'assumed');
    end
    profile = alev4.createColorProfile(overrides);
end

function order = baseOrder()
    order = {'observed_raw_reconstruction', 'explicit_reference_normalization', 'bilinear_demosaic'};
end

function rgb = scalarDemosaic(mosaic, pattern)
    height = size(mosaic, 1); width = size(mosaic, 2);
    tile = [pattern(1:2); pattern(3:4)]; colors = 'RGB'; rgb = zeros(height, width, 3);
    for row = 1:height
        for column = 1:width
            own = tile(mod(row-1, 2)+1, mod(column-1, 2)+1);
            for channel = 1:3
                wanted = colors(channel);
                if own == wanted
                    offsets = [0 0];
                elseif own == 'G'
                    horizontal = tile(mod(row-1, 2)+1, mod(column, 2)+1);
                    if horizontal == wanted, offsets = [0 -1; 0 1]; else, offsets = [-1 0; 1 0]; end
                elseif wanted == 'G'
                    offsets = [-1 0; 1 0; 0 -1; 0 1];
                else
                    offsets = [-1 -1; -1 1; 1 -1; 1 1];
                end
                value = 0;
                for support = 1:size(offsets, 1)
                    rr = row + offsets(support, 1); cc = column + offsets(support, 2);
                    if rr < 1, rr = 2; elseif rr > height, rr = height-1; end
                    if cc < 1, cc = 2; elseif cc > width, cc = width-1; end
                    value = value + mosaic(rr, cc) / size(offsets, 1);
                end
                rgb(row, column, channel) = value;
            end
        end
    end
end

function value = scalarLogC4(linear)
    a = 262128 / 117.45; b = 928 / 1023; c = 95 / 1023;
    s = 7 * log(2) * 2^(7 - 14*c/b) / (a*b);
    t = (2^(6 - 14*c/b) - 64) / a;
    if linear < t
        value = (linear - t) / s;
    else
        value = (log(a*linear + 64) / log(2) - 6) * b / 14 + c;
    end
end

function paths = collectPaths(value, prefix, kind)
    paths = {};
    if isstruct(value)
        if strcmp(kind, 'struct'), paths{end+1} = prefix; end
        names = fieldnames(value);
        for k = 1:numel(names)
            child = collectPaths(value.(names{k}), [prefix names(k)], kind);
            paths = [paths child]; %#ok<AGROW>
        end
    elseif (isnumeric(value) || islogical(value)) && strcmp(kind, 'numeric')
        paths{end+1} = prefix;
    end
end

function value = getAt(value, path)
    for k = 1:numel(path), value = value.(path{k}); end
end

function value = setAt(value, path, replacement)
    if isempty(path)
        value = replacement;
    else
        value.(path{1}) = setAt(value.(path{1}), path(2:end), replacement);
    end
end

function message = expectError(call, identifier)
    failed = false; message = '';
    try
        call();
    catch err
        failed = true; message = err.message;
        assert(strcmp(err.identifier, identifier), 'Expected %s, got %s: %s', ...
            identifier, err.identifier, err.message);
    end
    assert(failed, 'Expected rejection %s.', identifier);
end

function expectAnyError(call)
    failed = false;
    try
        call();
    catch err
        failed = true;
        assert(strncmp(err.identifier, 'ALEV4:', 6), ...
            'Expected a deliberate ALEV4 rejection, got %s: %s', err.identifier, err.message);
    end
    assert(failed, 'Expected a deliberate invalid-result rejection.');
end
