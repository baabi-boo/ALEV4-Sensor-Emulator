function report = test_phase5_normalization()
%TEST_PHASE5_NORMALIZATION Observed-only reconstruction and honest diagnostics.
%   Exact fractional fixtures and a separate scalar merge oracle test the
%   adapter without using simulation expectations as reference color values.
    caller_rng = rng;
    guard = onCleanup(@() rng(caller_rng)); %#ok<NASGU>
    names = {'single_fractional_black_signed_values_and_exact_schema', ...
        'minimal_decoded_observations_unknown_diagnostics', ...
        'partial_known_diagnostic_replay', ...
        'strict_logical_diagnostics_and_rail_consistency', ...
        'independent_dual_handoff_and_both_invalid_fallback', ...
        'single_inaccessible_truth_does_not_correct_values', ...
        'dual_retained_merge_and_truth_are_ignored', ...
        'complete_configuration_resolution_and_canonical_agreement', ...
        'all_cfa_crop_parities_and_direct_geometry_identity', ...
        'geometry_binding_conflicts_reject', ...
        'legacy_spatial_envelope_observation_selection', ...
        'enabled_structured_single_and_dual_observations', ...
        'structured_spatial_readout_excludes_retained_baseline', ...
        'disabled_models_keep_actual_legacy_dispatch', ...
        'raw_type_range_shape_and_layout_rejections', ...
        'recognized_source_identity_and_missing_observations', ...
        'whole_source_profile_configuration_preflight', ...
        'explicit_overflow_and_nonzero_underflow_rejections', ...
        'rng_purity_repeatability_and_input_immutability'};
    testSingleKnownAndSchema();
    testDecodedUnknown();
    testPairedKnownness();
    rejected_diagnostics = testDiagnosticRejections();
    merge_error = testDualOracle();
    testSingleTruthIndependence();
    testDualTruthIndependence();
    testConfigurationResolution();
    cfa_cases = testDirectGeometry();
    geometry_schema_rejections = testGeometryConflicts();
    testSpatialAdapters();
    testStructuredAdapters();
    testStructuredSpatialSelection();
    disabled_cases = testDisabledDispatch();
    testRawRejections();
    testIdentityRejections();
    testSizeReservation();
    testNumericRange();
    testIsolation();
    tests = repmat(struct('name', '', 'status', 'passed', 'passed', true), 1, numel(names));
    for k = 1:numel(names), tests(k).name = names{k}; end
    metrics = struct('cfa_crop_cases', cfa_cases, 'disabled_dispatch_cases', disabled_cases, ...
        'diagnostic_rejections', rejected_diagnostics, ...
        'geometry_schema_rejections', geometry_schema_rejections, ...
        'maximum_scalar_merge_error_e', merge_error, ...
        'reservation_values_per_photosite', 128, 'maximum_represented_values', 1e8, ...
        'source_kinds', {{'direct', 'spatial', 'structured', 'structured_spatial'}}, ...
        'source_stages', {{'direct', 'readout'}}, 'expected_random_draws', 0);
    report = struct('suite', 'phase5_normalization', 'status', 'passed', 'passed', true, ...
        'test_count', numel(names), 'tests', tests, 'metrics', metrics);
    fprintf('PASS: Phase 5 observed RAW normalization, %d test groups.\n', numel(names));
end

function testSingleKnownAndSchema()
    cfg = singleFixture([2 3]);
    raw = uint16([0 4 5; 15 255 63]);
    source = struct('raw_dn', raw, ...
        'full_well_saturated', logical([0 0 1; 0 1 0]), ...
        'adc_low_clipped', logical([1 0 0; 0 0 0]), ...
        'adc_high_clipped', logical([0 0 0; 0 1 0]));
    actual = alev4.normalizeSyntheticRaw(source, colorProfile(8), cfg);
    expected_e = [-2.125 -.125 .375; 5.375 125.375 29.375];
    expected_mosaic = [-.265625 -.015625 .046875; .671875 15.671875 3.671875];
    assert(isequal(actual.electrons, expected_e));
    assert(isequal(actual.mosaic, expected_mosaic));
    assert(isa(actual.electrons, 'double') && ~issparse(actual.electrons));
    assert(isa(actual.mosaic, 'double') && ~issparse(actual.mosaic));
    required = {'schema_version', 'stage', 'domain', 'units', 'electrons', 'mosaic', ...
        'reference_e', 'image_size', 'cfa_pattern', 'configuration', 'readout_mode', ...
        'geometry', 'source_kind', 'source_stage', 'observed', 'masks', ...
        'synthetic', 'calibrated_alev4'};
    assert(isequal(fieldnames(actual), required.'));
    assert(strcmp(actual.schema_version, '1.0') && strcmp(actual.stage, 'raw_normalized'));
    assert(strcmp(actual.domain, 'camera_linear_bayer') && strcmp(actual.units, 'relative'));
    assert(actual.reference_e == 8 && isequal(actual.image_size, [2 3]));
    assert(strcmp(actual.cfa_pattern, cfg.cfa_pattern) && isequal(actual.configuration, cfg));
    assert(strcmp(actual.readout_mode, 'single') && isequal(actual.geometry, []));
    assert(strcmp(actual.source_kind, 'direct') && strcmp(actual.source_stage, 'direct'));
    assert(isequal(actual.observed, struct('raw_dn', raw)) && isa(actual.observed.raw_dn, 'uint16'));
    assert(isequal(actual.synthetic, true) && isequal(actual.calibrated_alev4, false));
    usable = logical([0 1 1; 1 0 1]);
    assert(isequal(actual.masks.observed_usable, usable));
    assert(isequal(actual.masks.physical_saturation_known, true(2, 3)));
    assert(isequal(actual.masks.physical_saturated, source.full_well_saturated));
    assert(isequal(actual.masks.reconstruction_known, true(2, 3)));
    assert(isequal(actual.masks.reconstruction_valid, usable & ~source.full_well_saturated));
    assert(isequal(actual.masks.paths.single.adc_clipping_known, true(2, 3)));
    assert(isequal(actual.masks.paths.single.adc_low_clipped, source.adc_low_clipped));
    assert(isequal(actual.masks.paths.single.adc_high_clipped, source.adc_high_clipped));
    assertMaskSchema(actual, {'single'});
end

function testDecodedUnknown()
    cfg = singleFixture([2 3]);
    raw = [0 4 5; 15 255 63];
    actual = alev4.normalizeSyntheticRaw(struct('raw_dn', raw), colorProfile(2), cfg);
    assert(isequal(actual.observed.raw_dn, uint16(raw)));
    assertUnknown(actual);
    assert(isequal(actual.masks.paths.single.rail_low, raw == 0));
    assert(isequal(actual.masks.paths.single.rail_high, raw == 255));
    assert(isequal(actual.masks.paths.single.usable, raw > 0 & raw < 255));
    % A rail code can be a rounded, unclipped observation. Its conservative
    % usability is identical whether actual clipping is false or unknown.
    source = struct('raw_dn', raw, 'adc_low_clipped', false(2, 3), ...
        'adc_high_clipped', false(2, 3));
    known = alev4.normalizeSyntheticRaw(source, colorProfile(2), cfg);
    assert(isequal(known.electrons, actual.electrons));
    assert(isequal(known.masks.observed_usable, actual.masks.observed_usable));
    assert(all(known.masks.paths.single.adc_clipping_known(:)));
    assert(~any(known.masks.paths.single.adc_low_clipped(:)));
    assert(~any(known.masks.paths.single.adc_high_clipped(:)));
    dual = dualFixture([2 3]);
    source = dualObservation([0 20 255; 40 0 255], [0 12 30; 0 20 255]);
    actual = alev4.normalizeSyntheticRaw(source, colorProfile(2), dual);
    assertUnknown(actual);
    assertMaskSchema(actual, {'high_gain', 'low_gain'});
    assert(isequal(fieldnames(actual.observed), {'high_gain'; 'low_gain'}));
    assert(isequal(fieldnames(actual.observed.high_gain), {'raw_dn'}));
    assert(isequal(fieldnames(actual.observed.low_gain), {'raw_dn'}));
end

function testPairedKnownness()
    cfg = singleFixture([2 3]);
    known = logical([0 1 1; 1 0 0]);
    source = struct('raw_dn', [0 3 255; 7 8 9], ...
        'physical_saturation_known', sparse(known), ...
        'full_well_saturated', logical([0 0 1; 1 0 0]), ...
        'adc_clipping_known', logical([0 1 1; 0 1 0]), ...
        'adc_low_clipped', false(2, 3), ...
        'adc_high_clipped', logical([0 0 1; 0 0 0]));
    actual = alev4.normalizeSyntheticRaw(source, colorProfile(4), cfg);
    usable = logical([0 1 0; 1 1 1]);
    assert(isequal(actual.masks.physical_saturation_known, known));
    assert(~issparse(actual.masks.physical_saturation_known));
    assert(isequal(actual.masks.reconstruction_known, ~usable | known));
    assert(isequal(actual.masks.reconstruction_valid, usable & known & ~source.full_well_saturated));
    assert(isequal(actual.masks.paths.single.adc_clipping_known, source.adc_clipping_known));
    source.physical_saturation_known = false(2, 3);
    source.full_well_saturated = false(2, 3);
    source.adc_clipping_known = false(2, 3);
    source.adc_high_clipped = false(2, 3);
    actual = alev4.normalizeSyntheticRaw(source, colorProfile(4), cfg);
    bare = alev4.normalizeSyntheticRaw(struct('raw_dn', source.raw_dn), colorProfile(4), cfg);
    assert(isequal(actual, bare), 'Explicit all-unknown diagnostics must replay missing diagnostics.');
    dual = dualFixture([2 3]);
    source = dualObservation([0 8 255; 1 20 80], [0 15 255; 1 20 30]);
    source.physical_saturation_known = known;
    source.full_well_saturated = logical([0 0 1; 0 0 0]);
    source.high_gain.adc_clipping_known = known;
    source.high_gain.adc_low_clipped = false(2, 3);
    source.high_gain.adc_high_clipped = logical([0 0 1; 0 0 0]);
    actual = alev4.normalizeSyntheticRaw(source, colorProfile(1), dual);
    assert(isequal(actual.masks.physical_saturation_known, known));
    assert(isequal(actual.masks.paths.high_gain.adc_clipping_known, known));
    assert(~any(actual.masks.paths.low_gain.adc_clipping_known(:)));
end

function count = testDiagnosticRejections()
    cfg = singleFixture([2 3]); profile = colorProfile(4);
    source = struct('raw_dn', [0 3 255; 7 8 9]); count = 0;
    invalid_masks = {0, true, zeros(2, 3), ones(2, 3), false(3, 2), false(6, 1), ...
        false(2, 3, 2), [], NaN(2, 3), {false(2, 3)}};
    fields = {'full_well_saturated', 'physical_saturation_known', ...
        'adc_low_clipped', 'adc_high_clipped', 'adc_clipping_known'};
    for f = 1:numel(fields)
        for k = 1:numel(invalid_masks)
            candidate = source;
            candidate.full_well_saturated = false(2, 3);
            candidate.adc_low_clipped = false(2, 3);
            candidate.adc_high_clipped = false(2, 3);
            candidate.(fields{f}) = invalid_masks{k};
            expectError(@() alev4.normalizeSyntheticRaw(candidate, profile, cfg), 'ALEV4:InvalidRawDiagnostic');
            count = count + 1;
        end
    end
    for field = {'adc_low_clipped', 'adc_high_clipped', 'adc_clipping_known', 'physical_saturation_known'}
        candidate = source; candidate.(field{1}) = false(2, 3);
        expectError(@() alev4.normalizeSyntheticRaw(candidate, profile, cfg), 'ALEV4:InvalidRawDiagnostic');
        count = count + 1;
    end
    for field = {'adc_low_clipped', 'adc_high_clipped'}
        candidate = source;
        candidate.adc_low_clipped = false(2, 3); candidate.adc_high_clipped = false(2, 3);
        candidate.(field{1})(2, 2) = true; % Interior code 8 cannot be clipped to a rail.
        expectError(@() alev4.normalizeSyntheticRaw(candidate, profile, cfg), 'ALEV4:InvalidRawDiagnostic');
        count = count + 1;
    end
    candidate = source; candidate.full_well_saturated = true(2, 3);
    candidate.physical_saturation_known = false(2, 3);
    expectError(@() alev4.normalizeSyntheticRaw(candidate, profile, cfg), 'ALEV4:InvalidRawDiagnostic');
    candidate = source; candidate.adc_low_clipped = source.raw_dn == 0;
    candidate.adc_high_clipped = false(2, 3); candidate.adc_clipping_known = false(2, 3);
    expectError(@() alev4.normalizeSyntheticRaw(candidate, profile, cfg), 'ALEV4:InvalidRawDiagnostic');
    count = count + 2;
end

function maximum_error = testDualOracle()
    cfg = dualFixture([2 5]); cfg.merge.start_e = 10.5; cfg.merge.end_e = 30.5;
    high = [20 100 120 160 255; 0 20 0 255 3];
    low = [10 19 29 39 58; 18 0 0 255 8];
    source = dualObservation(high, low);
    actual = alev4.normalizeSyntheticRaw(source, colorProfile(8), cfg);
    expected = [3.9375 23.9375 24.71875 30.5 49.5; 9.5 3.9375 -8.5 246.5 -.3125];
    assert(isequal(actual.electrons, expected), 'Independent exact dual handoff fixture failed.');
    assert(isequal(actual.mosaic, expected / 8));
    assert(~actual.masks.observed_usable(2, 3) && ~actual.masks.observed_usable(2, 4));
    assert(actual.electrons(2, 3) < 0 && actual.electrons(2, 4) > cfg.sensor.full_well_e);
    assert(actual.masks.reconstruction_known(2, 3) && ~actual.masks.reconstruction_valid(2, 3));
    % Quarter/three-quarter handoffs and differing channel residuals prevent
    % a constant average, high-only or low-only implementation from passing.
    high = [90 110 150 80 180; 255 0 8 40 100];
    low = [24 34 29 39 19; 60 20 0 255 8];
    actual = alev4.normalizeSyntheticRaw(dualObservation(high, low), colorProfile(13), cfg);
    expected = scalarDual(high, low, cfg);
    maximum_error = max(abs(actual.electrons(:) - expected(:)));
    assert(maximum_error <= 2e-14);
    assert(max(abs(actual.mosaic(:) - expected(:)/13)) <= 2e-15);
    assert(any(abs(expected(:) - ((high(:)-4.25)/4 + (low(:)-8.5))/2) > 1));
    assertMaskSchema(actual, {'high_gain', 'low_gain'});
    % Each path owns its ADC range. Code 255 is a high-path rail but an
    % interior low-path observation when the low ADC has nine bits.
    cfg = dualFixture([2 3]); cfg.low_gain.adc_bits = 9;
    high = [255 255 1; 0 1 255]; low = [255 511 255; 0 511 1];
    actual = alev4.normalizeSyntheticRaw(dualObservation(high, low), colorProfile(1), cfg);
    assert(isequal(actual.masks.paths.high_gain.rail_high, high == 255));
    assert(isequal(actual.masks.paths.low_gain.rail_high, low == 511));
    assert(isequal(actual.masks.observed_usable, logical([1 0 1; 0 1 1])));
    expected = scalarDual(high, low, cfg);
    assert(isequal(actual.electrons, expected));
end

function testSingleTruthIndependence()
    cfg = singleFixture([2 3]); expected = [0 1 2; 40 110 3];
    source = alev4.applyNoise(expected, cfg, 5001);
    actual = alev4.normalizeSyntheticRaw(source, colorProfile(8), cfg);
    changed = source;
    changed.expected_electrons = complex(NaN(2, 3), ones(2, 3));
    changed.collected_electrons = -ones(2, 3);
    changed.charge_electrons = 1e200 * ones(2, 3);
    changed.read_electrons = Inf(2, 3);
    changed.reconstruction_valid = NaN;
    changed.expected_photoelectrons = zeros(2, 3);
    changed.expected_dark_electrons = 777 * ones(2, 3);
    assert(isequal(actual, alev4.normalizeSyntheticRaw(changed, colorProfile(8), cfg)));
    changed.full_well_saturated = ~source.full_well_saturated;
    diagnostics_changed = alev4.normalizeSyntheticRaw(changed, colorProfile(8), cfg);
    assert(isequal(actual.electrons, diagnostics_changed.electrons));
    assert(isequal(actual.mosaic, diagnostics_changed.mosaic));
    assert(~isequal(actual.masks.physical_saturated, diagnostics_changed.masks.physical_saturated));
end

function testDualTruthIndependence()
    cfg = dualFixture([2 3]); source = alev4.applyDualGainNoise([0 4 12; 24 110 50], cfg, 5002);
    actual = alev4.normalizeSyntheticRaw(source, colorProfile(8), cfg);
    changed = source;
    changed.merged = struct('electrons', NaN, 'valid', true, 'weight_high', 1e100);
    changed.reconstruction_valid = 'ignored';
    changed.expected_electrons = Inf(2, 3); changed.collected_electrons = -999;
    changed.charge_electrons = complex(1, 2); changed.high_gain.read_electrons = -1e100;
    changed.low_gain.read_electrons = NaN;
    assert(isequal(actual, alev4.normalizeSyntheticRaw(changed, colorProfile(8), cfg)));
    expected = scalarDual(source.high_gain.raw_dn, source.low_gain.raw_dn, cfg);
    assert(max(abs(actual.electrons(:)-expected(:))) <= 8*eps(max(1, max(abs(expected(:))))));
end

function testConfigurationResolution()
    cfg = singleFixture([2 3]); source = struct('raw_dn', ones(2, 3)); profile = colorProfile(8);
    expectError(@() alev4.normalizeSyntheticRaw(source, profile), 'ALEV4:MissingRawConfiguration');
    for bad = {[], struct(), rmfield(cfg, 'gain_dn_per_e'), struct('image_size', [2 3])}
        expectError(@() alev4.normalizeSyntheticRaw(source, profile, bad{1}), 'ALEV4:InvalidRawConfiguration');
    end
    cfg_extra = cfg; cfg_extra.guessed = true;
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, cfg_extra), 'ALEV4:InvalidRawConfiguration');
    source.configuration = cfg;
    expected = alev4.normalizeSyntheticRaw(source, profile);
    assert(isequal(expected.configuration, cfg));
    assert(isequal(expected, alev4.normalizeSyntheticRaw(source, profile, cfg)));
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, []), 'ALEV4:InvalidRawConfiguration');
    canonical_equivalent = cfg;
    canonical_equivalent.cfa_pattern = lower(cfg.cfa_pattern);
    canonical_equivalent.image_size = uint16(cfg.image_size.');
    canonical_equivalent.qe = sparse(cfg.qe);
    canonical_equivalent.black_level_dn = single(cfg.black_level_dn);
    canonical_equivalent = orderfields(canonical_equivalent, numel(fieldnames(cfg)):-1:1);
    assert(isequal(expected, alev4.normalizeSyntheticRaw(source, profile, canonical_equivalent)));
    conflict = cfg; conflict.black_level_dn = cfg.black_level_dn + .25;
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, conflict), 'ALEV4:RawConfigurationConflict');
    source.configuration = rmfield(cfg, 'black_level_dn');
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, cfg), 'ALEV4:InvalidRawConfiguration');
    dual = dualFixture([2 3]); source = dualObservation(ones(2, 3), 2*ones(2, 3));
    expectError(@() alev4.normalizeSyntheticRaw(source, profile), 'ALEV4:MissingRawConfiguration');
    source.configuration = dual;
    equivalent = dual; equivalent.sensor.cfa_pattern = lower(dual.sensor.cfa_pattern);
    equivalent.high_gain.black_level_dn = single(dual.high_gain.black_level_dn);
    assert(isequal(alev4.normalizeSyntheticRaw(source, profile), ...
        alev4.normalizeSyntheticRaw(source, profile, equivalent)));
    conflict = dual; conflict.low_gain.gain_dn_per_e = .875;
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, conflict), 'ALEV4:RawConfigurationConflict');
    missing = dual; missing.low_gain = rmfield(missing.low_gain, 'black_level_dn');
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, missing), 'ALEV4:InvalidRawConfiguration');
end

function count = testDirectGeometry()
    patterns = {'RGGB', 'GRBG', 'GBRG', 'BGGR'}; count = 0;
    for p = 1:4
        tile = [patterns{p}(1:2); patterns{p}(3:4)];
        for row = 1:2
            for col = 1:2
                geometry = alev4.createSensorGeometry(struct('full_grid_size', [5 6], ...
                    'active_roi', [row col 2 3], 'pixel_pitch_m', 1, ...
                    'origin_xy_m', [-3 5], 'full_grid_cfa_pattern', patterns{p}));
                expected_tile = tile(mod(row-1+(0:1), 2)+1, mod(col-1+(0:1), 2)+1);
                expected_pattern = [expected_tile(1, :) expected_tile(2, :)];
                cfg = singleFixture([2 3]); cfg.cfa_pattern = expected_pattern;
                source = struct('raw_dn', uint16(ones(2, 3)), 'geometry', geometry);
                actual = alev4.normalizeSyntheticRaw(source, colorProfile(1), cfg);
                assert(isequal(actual.geometry, geometry));
                assert(strcmp(actual.cfa_pattern, expected_pattern));
                assert(isequal(actual.configuration, cfg));
                count = count + 1;
            end
        end
    end
    cfg = singleFixture([1 3]);
    actual = alev4.normalizeSyntheticRaw(struct('raw_dn', uint16([1 2 3])), colorProfile(1), cfg);
    assert(isequal(actual.geometry, []) && isequal(actual.image_size, [1 3]));
    % The normalizer accepts singleton axes; the demosaic stage owns its
    % explicitly stricter requirement that both dimensions are at least two.
end

function schema_rejections = testGeometryConflicts()
    [single, dual, geometry] = spatialFixture(); profile = colorProfile(1);
    geometry.origin_xy_m = [-3 5];
    sources = {struct('raw_dn', ones(2, 3)), dualObservation(ones(2, 3), ones(2, 3))};
    configs = {single, dual}; modes = {'single', 'dual'}; schema_rejections = 0;
    for k = 1:2
        source = sources{k}; source.geometry = geometry;
        actual = alev4.normalizeSyntheticRaw(source, profile, configs{k});
        assert(isequal(actual.geometry, geometry));
        % Retained geometry is a complete record, not constructor overrides.
        % In particular, missing origin must never replace [-3 5] with [0 0].
        spatial = struct('schema_version', '1.0', 'readout_mode', modes{k}, ...
            'configuration', configs{k}, 'geometry', geometry, 'readout', sources{k});
        structured = spatial;
        structured.format = 'ALEV4-SYNTHETIC-STRUCTURED-NOISE';
        structured.result_kind = 'exposure';
        structured_spatial = structured; structured_spatial.result_kind = 'spatial_exposure';
        variants = {source, spatial, structured, structured_spatial};
        kinds = {'direct', 'spatial', 'structured', 'structured_spatial'};
        fields = [{'origin_xy_m'}; setdiff(fieldnames(geometry), {'origin_xy_m'})];
        for v = 1:numel(variants)
            complete = alev4.normalizeSyntheticRaw(variants{v}, profile, configs{k});
            assert(isequal(complete.geometry, geometry));
            assert(isequal(complete.electrons, actual.electrons));
            assert(strcmp(complete.source_kind, kinds{v}));
            for f = 1:numel(fields)
                incomplete = variants{v};
                incomplete.geometry = rmfield(incomplete.geometry, fields{f});
                expectError(@() alev4.normalizeSyntheticRaw(incomplete, profile, configs{k}), ...
                    'ALEV4:InvalidRawObservation');
                schema_rejections = schema_rejections + 1;
            end
            unknown = variants{v}; unknown.geometry.guessed_origin = true;
            expectError(@() alev4.normalizeSyntheticRaw(unknown, profile, configs{k}), ...
                'ALEV4:InvalidRawObservation');
            schema_rejections = schema_rejections + 1;
        end
        wrong = geometry; wrong.pixel_pitch_m = .5; source.geometry = wrong;
        expectError(@() alev4.normalizeSyntheticRaw(source, profile, configs{k}), 'ALEV4:GeometryBindingConflict');
        wrong = geometry; wrong.active_roi = [1 2 2 3]; source.geometry = wrong;
        expectError(@() alev4.normalizeSyntheticRaw(source, profile, configs{k}), 'ALEV4:GeometryBindingConflict');
        wrong = geometry; wrong.active_roi = [2 2 3 2]; source.geometry = wrong;
        expectError(@() alev4.normalizeSyntheticRaw(source, profile, configs{k}), 'ALEV4:GeometryBindingConflict');
        source.geometry = false;
        expectError(@() alev4.normalizeSyntheticRaw(source, profile, configs{k}), 'ALEV4:InvalidRawObservation');
    end
end

function testSpatialAdapters()
    [single, dual, geometry, grid, input] = spatialFixture();
    configs = {single, dual}; profile = colorProfile(7);
    for k = 1:2
        source = alev4.simulateSpatialExposure(input, grid, geometry, configs{k}, .5, 5100+k, ...
            struct('input_stage', 'post_optics'));
        actual = alev4.normalizeSyntheticRaw(source, profile);
        direct = alev4.normalizeSyntheticRaw(source.readout, profile, configs{k});
        assert(isequal(actual.electrons, direct.electrons) && isequal(actual.masks, direct.masks));
        assert(isequal(actual.geometry, geometry) && isequal(actual.configuration, configs{k}));
        assert(strcmp(actual.source_kind, 'spatial') && strcmp(actual.source_stage, 'readout'));
        assert(isequal(actual, alev4.normalizeSyntheticRaw(source, profile, configs{k})));
        changed = source;
        changed.input_irradiance = Inf; changed.optical_irradiance = NaN;
        changed.sampled_irradiance = complex(1, 2); changed.psf = 'ignored';
        assert(isequal(actual, alev4.normalizeSyntheticRaw(changed, profile)));
        if k == 1
            % Spatial single-channel readback can omit both clipping and
            % physical diagnostics. Its observed values remain developable.
            source.readout = struct('raw_dn', source.readout.raw_dn);
            decoded = alev4.normalizeSyntheticRaw(source, profile);
            assert(isequal(actual.electrons, decoded.electrons));
            assertUnknown(decoded);
        end
    end
end

function testStructuredAdapters()
    [single, dual, geometry] = spatialFixture(); profile = colorProfile(4);
    configs = {single, dual}; model = structuredFixture(geometry.full_grid_size);
    input = [1 4 8; 12 20 40];
    for k = 1:2
        source = alev4.simulateStructuredExposure(input, configs{k}, .5, 5200+k, model, geometry);
        actual = alev4.normalizeSyntheticRaw(source, profile);
        direct = alev4.normalizeSyntheticRaw(source.readout, profile, configs{k});
        assert(isequal(actual.electrons, direct.electrons) && isequal(actual.masks, direct.masks));
        assert(strcmp(actual.source_kind, 'structured') && strcmp(actual.source_stage, 'readout'));
        assert(any(abs(actual.electrons(:) - source.baseline_expected_electrons(:)) > .5));
        changed = source;
        changed.baseline_expected_electrons = Inf;
        changed.noise_model.prnu = NaN; changed.noise_model.dark_current_e_per_s = 99999;
        changed.active_maps = struct('prnu', -1, 'dark_current_e_per_s', 0);
        changed.components = struct('shared', struct('total_e', -1e200));
        changed.readout.expected_photoelectrons = complex(1, 2);
        changed.readout.expected_dark_electrons = -Inf;
        changed.readout.expected_electrons = NaN;
        assert(isequal(actual, alev4.normalizeSyntheticRaw(changed, profile)));
    end
end

function testStructuredSpatialSelection()
    [single, dual, geometry, grid, input] = spatialFixture(); profile = colorProfile(4);
    configs = {single, dual}; model = structuredFixture(geometry.full_grid_size);
    for k = 1:2
        source = alev4.simulateStructuredSpatialExposure(input, grid, geometry, configs{k}, ...
            .5, 5300+k, model, struct('input_stage', 'post_optics'));
        actual = alev4.normalizeSyntheticRaw(source, profile);
        direct = alev4.normalizeSyntheticRaw(source.readout, profile, configs{k});
        baseline = alev4.normalizeSyntheticRaw(source.spatial_baseline.readout, profile, configs{k});
        assert(isequal(actual.electrons, direct.electrons));
        assert(any(actual.electrons(:) ~= baseline.electrons(:)));
        assert(strcmp(actual.source_kind, 'structured_spatial') && strcmp(actual.source_stage, 'readout'));
        changed = source;
        changed.spatial_baseline.readout = struct('raw_dn', uint16(255*ones(2, 3)));
        changed.spatial_baseline.configuration = 'ignored verification history';
        changed.spatial_baseline.sampled_irradiance = NaN;
        assert(isequal(actual, alev4.normalizeSyntheticRaw(changed, profile)));
        changed = rmfield(source, 'readout');
        expectError(@() alev4.normalizeSyntheticRaw(changed, profile), 'ALEV4:InvalidRawObservation');
    end
end

function count = testDisabledDispatch()
    [single, dual, geometry, grid, input] = spatialFixture(); profile = colorProfile(1);
    configs = {single, dual}; model = structuredFixture(geometry.full_grid_size);
    model.enabled = false; count = 0;
    for k = 1:2
        direct = alev4.simulateStructuredExposure(input(2:3, 2:4), configs{k}, .5, 5400+k, model, geometry);
        actual = alev4.normalizeSyntheticRaw(direct, profile, configs{k});
        assert(strcmp(actual.source_kind, 'direct') && strcmp(actual.source_stage, 'direct'));
        assert(isequal(actual.geometry, []));
        expectError(@() alev4.normalizeSyntheticRaw(direct, profile), 'ALEV4:MissingRawConfiguration');
        spatial = alev4.simulateStructuredSpatialExposure(input, grid, geometry, configs{k}, ...
            .5, 5400+k, model, struct('input_stage', 'post_optics'));
        actual = alev4.normalizeSyntheticRaw(spatial, profile);
        assert(strcmp(actual.source_kind, 'spatial') && strcmp(actual.source_stage, 'readout'));
        assert(isequal(actual.geometry, geometry));
        count = count + 2;
    end
end

function testRawRejections()
    cfg = singleFixture([2 3]); profile = colorProfile(1);
    invalid = {[], true(2, 3), '123', {ones(2, 3)}, struct(), ones(3, 2), ...
        ones(2, 3, 2), NaN(2, 3), Inf(2, 3), complex(ones(2, 3), ones(2, 3)), ...
        -ones(2, 3), .5*ones(2, 3), 256*ones(2, 3), uint64(intmax('uint64'))*ones(2, 3, 'uint64')};
    for k = 1:numel(invalid)
        source = struct(); source.raw_dn = invalid{k};
        expectError(@() alev4.normalizeSyntheticRaw(source, profile, cfg), 'ALEV4:InvalidRawObservation');
    end
    classes = {'double', 'single', 'uint8', 'uint16', 'uint32', 'uint64', ...
        'int8', 'int16', 'int32', 'int64'};
    values = [0 1 2; 3 4 127];
    expected = alev4.normalizeSyntheticRaw(struct('raw_dn', values), profile, cfg);
    for k = 1:numel(classes)
        actual = alev4.normalizeSyntheticRaw(struct('raw_dn', cast(values, classes{k})), profile, cfg);
        assert(isequal(actual, expected));
    end
    actual = alev4.normalizeSyntheticRaw(struct('raw_dn', sparse(values)), profile, cfg);
    assert(isequal(actual, expected) && ~issparse(actual.observed.raw_dn));
    cfg.adc_bits = 16;
    actual = alev4.normalizeSyntheticRaw(struct('raw_dn', [0 1 65535; 2 255 65534]), profile, cfg);
    assert(isa(actual.observed.raw_dn, 'uint16') && actual.observed.raw_dn(1, 3) == 65535);
    assert(isequal(actual.masks.paths.single.rail_high, logical([0 0 1; 0 0 0])));
    cfg.adc_bits = 1; cfg.black_level_dn = .25;
    actual = alev4.normalizeSyntheticRaw(struct('raw_dn', [0 1 0; 1 0 1]), profile, cfg);
    assert(~any(actual.masks.observed_usable(:)) && all(actual.masks.reconstruction_known(:)));
    cfg = dualFixture([2 3]);
    source = dualObservation(ones(2, 3), ones(2, 3)); source.low_gain.raw_dn = ones(3, 2);
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, cfg), 'ALEV4:InvalidRawObservation');
    source = dualObservation(ones(2, 3), ones(2, 3)); source.raw_dn = ones(2, 3);
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, cfg), 'ALEV4:InvalidRawObservation');
    source = dualObservation(ones(2, 3), ones(2, 3)); source.high_gain = 1;
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, cfg), 'ALEV4:InvalidRawObservation');
    source = dualObservation(ones(2, 3), ones(2, 3)); source.low_gain = struct();
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, cfg), 'ALEV4:InvalidRawObservation');
end

function testIdentityRejections()
    [cfg, ~, geometry] = spatialFixture(); profile = colorProfile(1);
    direct = struct('raw_dn', ones(2, 3));
    expectError(@() alev4.normalizeSyntheticRaw(), 'ALEV4:RawNormalizationArguments');
    expectError(@() alev4.normalizeSyntheticRaw(direct), 'ALEV4:RawNormalizationArguments');
    for bad = {[], 1, true, 'raw', {direct}, struct(), struct([]), repmat(direct, 1, 2)}
        expectError(@() alev4.normalizeSyntheticRaw(bad{1}, profile, cfg), 'ALEV4:InvalidRawObservation');
    end
    envelope = struct('schema_version', '1.0', 'readout_mode', 'single', ...
        'configuration', cfg, 'geometry', geometry, 'readout', direct);
    for field = {'schema_version', 'readout_mode', 'configuration', 'geometry'}
        candidate = rmfield(envelope, field{1});
        expectError(@() alev4.normalizeSyntheticRaw(candidate, profile, cfg), 'ALEV4:InvalidRawObservation');
    end
    candidate = envelope; candidate.readout_mode = 'dual';
    expectError(@() alev4.normalizeSyntheticRaw(candidate, profile), 'ALEV4:InvalidRawObservation');
    candidate = envelope; candidate.format = 'unrecognized';
    expectError(@() alev4.normalizeSyntheticRaw(candidate, profile), 'ALEV4:InvalidRawObservation');
    candidate = envelope; candidate.result_kind = 'exposure';
    expectError(@() alev4.normalizeSyntheticRaw(candidate, profile), 'ALEV4:InvalidRawObservation');
    candidate = envelope; candidate.format = 'ALEV4-SYNTHETIC-STRUCTURED-NOISE';
    candidate.result_kind = 'sequence';
    expectError(@() alev4.normalizeSyntheticRaw(candidate, profile), 'ALEV4:InvalidRawObservation');
    candidate.result_kind = 'exposure'; candidate.geometry = [];
    expectError(@() alev4.normalizeSyntheticRaw(candidate, profile), 'ALEV4:InvalidRawObservation');
end

function testSizeReservation()
    cfg = singleFixture([2 3]); profile = colorProfile(1);
    source = struct('raw_dn', ones(2, 3));
    original_count = alev4.colorNumericSamples({source, profile, cfg});
    spare = 1e8 - original_count - 128*6;
    source.ignored_retained_samples = sparse(spare, 1);
    % The exact accepted boundary can stay sparse because this retained
    % field is counted but never consumed or expanded by the adapter.
    actual = alev4.normalizeSyntheticRaw(source, profile, cfg);
    assert(isequal(actual.observed.raw_dn, uint16(ones(2, 3))));
    source.ignored_retained_samples = sparse(spare+1, 1);
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, cfg), 'ALEV4:ColorSize');
    source.ignored_retained_samples = sparse(100000001, 1);
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, cfg), 'ALEV4:ColorSize');
    source = struct('raw_dn', sparse(800000, 1)); cfg.image_size = [800000 1];
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, cfg), 'ALEV4:ColorSize');
    cfg = singleFixture([2 3]); source = struct('raw_dn', ones(2, 3));
    huge_profile = profile; huge_profile.reference_e = sparse(100000001, 1);
    expectError(@() alev4.normalizeSyntheticRaw(source, huge_profile, cfg), 'ALEV4:ColorSize');
    huge_cfg = cfg; huge_cfg.qe = sparse(100000001, 3);
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, huge_cfg), 'ALEV4:ColorSize');
    source.configuration = huge_cfg;
    expectError(@() alev4.normalizeSyntheticRaw(source, profile), 'ALEV4:ColorSize');
    % Both retained and explicitly supplied configuration occurrences count.
    cfg = singleFixture([2 3]); source = struct('raw_dn', ones(2, 3), 'configuration', cfg);
    base = alev4.colorNumericSamples({source, profile});
    source.ignored_retained_samples = sparse(1e8-base-128*6, 1);
    alev4.normalizeSyntheticRaw(source, profile);
    expectError(@() alev4.normalizeSyntheticRaw(source, profile, cfg), 'ALEV4:ColorSize');
end

function testNumericRange()
    cfg = singleFixture([2 3]); source = struct('raw_dn', ones(2, 3));
    cfg.black_level_dn = 0; cfg.gain_dn_per_e = realmin*eps;
    expectError(@() alev4.normalizeSyntheticRaw(source, colorProfile(1), cfg), 'ALEV4:ColorNumericRange');
    cfg.gain_dn_per_e = realmax; cfg.black_level_dn = realmin*eps;
    source.raw_dn = zeros(2, 3);
    expectError(@() alev4.normalizeSyntheticRaw(source, colorProfile(1), cfg), 'ALEV4:ColorNumericRange');
    cfg.gain_dn_per_e = 1; cfg.black_level_dn = 0; source.raw_dn = ones(2, 3);
    expectError(@() alev4.normalizeSyntheticRaw(source, colorProfile(realmin*eps), cfg), 'ALEV4:ColorNumericRange');
    cfg.gain_dn_per_e = realmax;
    expectError(@() alev4.normalizeSyntheticRaw(source, colorProfile(realmax), cfg), 'ALEV4:ColorNumericRange');
    % Representable subnormals are preserved; only erasure to zero rejects.
    cfg.gain_dn_per_e = 1; cfg.black_level_dn = realmin*eps; source.raw_dn = zeros(2, 3);
    actual = alev4.normalizeSyntheticRaw(source, colorProfile(1), cfg);
    assert(all(actual.electrons(:) == -realmin*eps) && isequal(actual.electrons, actual.mosaic));
    cfg.black_level_dn = 0;
    actual = alev4.normalizeSyntheticRaw(source, colorProfile(realmin*eps), cfg);
    assert(all(actual.electrons(:) == 0) && all(actual.mosaic(:) == 0));
    dual = dualFixture([2 3]);
    dual.high_gain.gain_dn_per_e = 1e308; dual.low_gain.gain_dn_per_e = 5e307;
    dual.high_gain.black_level_dn = realmin*eps; dual.low_gain.black_level_dn = 0;
    dual.merge.start_e = 1e-307; dual.merge.end_e = 2e-307;
    dual = alev4.createDualGainSensor(dual);
    source = dualObservation(zeros(2, 3), ones(2, 3));
    expectError(@() alev4.normalizeSyntheticRaw(source, colorProfile(1), dual), 'ALEV4:ColorNumericRange');
end

function testIsolation()
    [cfg, ~, geometry] = spatialFixture(); profile = colorProfile(8);
    source = struct('raw_dn', sparse([0 8 255; 1 2 3]), 'geometry', geometry);
    original = {source, profile, cfg};
    rng(55001, 'twister'); before = rng;
    first = alev4.normalizeSyntheticRaw(source, profile, cfg);
    assert(isequal(before, rng()) && isequal(original, {source, profile, cfg}));
    rng(55002, 'twister'); before = rng;
    second = alev4.normalizeSyntheticRaw(source, profile, cfg);
    assert(isequal(first, second) && isequal(before, rng()));
    bad = source; bad.adc_low_clipped = true;
    original_bad = bad;
    expectError(@() alev4.normalizeSyntheticRaw(bad, profile, cfg), 'ALEV4:InvalidRawDiagnostic');
    assert(isequal(before, rng()) && isequal(bad, original_bad));
end

function cfg = singleFixture(dimensions)
    cfg = alev4.createBaselineSensor(struct('image_size', dimensions, ...
        'wavelength_nm', 550, 'bin_width_nm', 1, 'qe', [1 1 1], ...
        'pixel_pitch_m', 1, 'fill_factor', 1, 'full_well_e', 100, ...
        'read_noise_e', 0, 'gain_dn_per_e', 2, 'black_level_dn', 4.25, ...
        'adc_bits', 8, 'shot_noise', false));
end

function cfg = dualFixture(dimensions)
    sensor = struct('image_size', dimensions, 'wavelength_nm', 550, 'bin_width_nm', 1, ...
        'qe', [1 1 1], 'pixel_pitch_m', 1, 'fill_factor', 1, ...
        'full_well_e', 100, 'shot_noise', false);
    cfg = alev4.createDualGainSensor(struct('sensor', sensor, ...
        'high_gain', struct('gain_dn_per_e', 4, 'black_level_dn', 4.25, 'read_noise_e', 0, 'adc_bits', 8), ...
        'low_gain', struct('gain_dn_per_e', 1, 'black_level_dn', 8.5, 'read_noise_e', 0, 'adc_bits', 8), ...
        'merge', struct('start_e', 10, 'end_e', 30)));
end

function source = dualObservation(high, low)
    source = struct('high_gain', struct('raw_dn', high), 'low_gain', struct('raw_dn', low));
end

function [single, dual, geometry, grid, input] = spatialFixture()
    geometry = alev4.createSensorGeometry(struct('full_grid_size', [4 5], ...
        'active_roi', [2 2 2 3], 'pixel_pitch_m', 1, 'origin_xy_m', [0 0]));
    single = singleFixture([2 3]); single.cfa_pattern = 'BGGR';
    dual = dualFixture([2 3]); dual.sensor.cfa_pattern = 'BGGR';
    grid = struct('x_edges_m', 0:5, 'y_edges_m', 0:4);
    input = [2 4 6 8 10; 4 8 12 16 20; 6 12 18 24 30; 8 16 24 32 40];
end

function model = structuredFixture(dimensions)
    model = alev4.createStructuredNoise(dimensions, struct('prnu', 2, ...
        'dark_current_e_per_s', 3, 'dark_shot_noise', false, ...
        'shared', struct('fixed_offset_e', -1), ...
        'single', struct('fixed_offset_e', .75), ...
        'high_gain', struct('fixed_offset_e', 1.25), ...
        'low_gain', struct('fixed_offset_e', -2)));
end

function profile = colorProfile(reference)
    profile = alev4.createColorProfile(struct('reference_e', reference));
end

function electrons = scalarDual(high, low, cfg)
    electrons = zeros(size(high));
    for row = 1:size(high, 1)
        for col = 1:size(high, 2)
            h = double(high(row, col)); l = double(low(row, col));
            he = (h-cfg.high_gain.black_level_dn)/cfg.high_gain.gain_dn_per_e;
            le = (l-cfg.low_gain.black_level_dn)/cfg.low_gain.gain_dn_per_e;
            hu = h ~= 0 && h ~= 2^cfg.high_gain.adc_bits-1;
            lu = l ~= 0 && l ~= 2^cfg.low_gain.adc_bits-1;
            if ~hu
                value = le;
            elseif ~lu || le <= cfg.merge.start_e
                value = he;
            elseif le >= cfg.merge.end_e
                value = le;
            else
                fraction = (le-cfg.merge.start_e)/(cfg.merge.end_e-cfg.merge.start_e);
                low_weight = 3*fraction*fraction-2*fraction*fraction*fraction;
                value = he*(1-low_weight)+le*low_weight;
            end
            electrons(row, col) = value;
        end
    end
end

function assertUnknown(actual)
    assert(~any(actual.masks.physical_saturation_known(:)));
    assert(~any(actual.masks.physical_saturated(:)));
    assert(isequal(actual.masks.reconstruction_known, ~actual.masks.observed_usable));
    assert(~any(actual.masks.reconstruction_valid(:)));
    paths = fieldnames(actual.masks.paths);
    for k = 1:numel(paths)
        path = actual.masks.paths.(paths{k});
        assert(~any(path.adc_clipping_known(:)));
        assert(~any(path.adc_low_clipped(:)) && ~any(path.adc_high_clipped(:)));
    end
end

function assertMaskSchema(actual, path_names)
    names = {'observed_usable', 'physical_saturation_known', 'physical_saturated', ...
        'reconstruction_known', 'reconstruction_valid', 'paths'};
    assert(isequal(fieldnames(actual.masks), names.'));
    assert(isequal(fieldnames(actual.masks.paths), path_names.'));
    for k = 1:5
        value = actual.masks.(names{k});
        assert(islogical(value) && ~issparse(value) && isequal(size(value), actual.image_size));
    end
    required = {'rail_low', 'rail_high', 'usable', 'adc_clipping_known', 'adc_low_clipped', 'adc_high_clipped'};
    for k = 1:numel(path_names)
        path = actual.masks.paths.(path_names{k});
        assert(isequal(fieldnames(path), required.'));
        for f = 1:numel(required)
            value = path.(required{f});
            assert(islogical(value) && ~issparse(value) && isequal(size(value), actual.image_size));
        end
    end
end

function expectError(callback, identifier)
    before = rng; caught = false;
    try
        callback();
    catch err
        caught = true;
        assert(strcmp(err.identifier, identifier), ...
            ['Expected ' identifier ', received ' err.identifier ': ' err.message]);
    end
    assert(caught, ['Expected malformed normalization input to reject with ' identifier '.']);
    assert(isequal(before, rng()), 'Rejected normalization changed caller RNG.');
end
