function report = test_phase5_demosaic()
%TEST_PHASE5_DEMOSAIC Scalar references for fixed-support Bayer development.
%   The oracle enumerates a scalar 3-by-3 neighbourhood and selects samples
%   by CFA colour; it does not call production CFA/interpolation helpers.
    previous = rng;
    cleanup = onCleanup(@()rng(previous)); %#ok<NASGU>
    rng(520501,'twister'); rand(1,4); randn(1,3);
    names = {'exact_output_schema_domains_and_logical_masks', ...
        'constant_channel_isolation_all_patterns_and_shapes', ...
        'own_samples_bit_preserved_including_signed_zero_and_subnormals', ...
        'exhaustive_impulses_independent_scalar_reference', ...
        'signed_ramps_edges_and_colour_coded_scalar_reference', ...
        'explicit_two_by_two_and_repeated_reflection_weights', ...
        'crop_adjusted_cfa_parity_and_equivalent_interior_support', ...
        'each_unusable_contributor_propagates_without_renormalization', ...
        'reconstruction_knownness_exhaustive_four_contributor_truth_table', ...
        'mixed_unknown_and_known_invalid_masks_all_patterns', ...
        'strict_descriptor_and_cfa_validation', ...
        'numeric_input_shape_type_and_finiteness_validation', ...
        'logical_mask_shape_and_canonical_truth_validation', ...
        'numeric_representations_sparse_inputs_rng_and_immutability', ...
        'sparse_size_preflight_before_dense_and_rgb_allocation', ...
        'finite_extremes_signed_cancellation_and_wrong_model_controls'};
    checks = {@outputContract,@constantChannels,@ownSamples,@impulses, ...
        @rampsAndEdges,@boundaryWeights,@cropParity,@unusableSupport, ...
        @knownnessTruthTable,@mixedMasks,@descriptorErrors,@inputErrors, ...
        @maskErrors,@representations,@allocationBounds,@extremesAndControls};
    groups = cell(1,numel(checks)); before = rng;
    for k = 1:numel(checks)
        groups{k} = checks{k}();
        assert(isequal(before,rng()),'Demosaic changed caller RNG state.');
    end
    tests = repmat(struct('name','','status','passed','passed',true),1,numel(names));
    for k = 1:numel(names), tests(k).name = names{k}; end
    report = struct('suite','phase5_demosaic','status','passed','passed',true, ...
        'test_count',numel(tests),'tests',tests,'metrics',struct( ...
        'groups',{groups},'runtime_version',version(),'numeric_value_limit',1e7, ...
        'large_dense_fixtures_allocated',false,'synthetic',true,'calibrated_alev4',false));
    fprintf('PASS: Phase 5 demosaic, %d test groups.\n',numel(tests));
end

function metrics = outputContract()
    mosaic = reshape(-7:7,3,5)/4;
    descriptor = allValid(size(mosaic),'RGGB');
    result = alev4.demosaicBayerLinear(mosaic,descriptor);
    expected_fields = {'schema_version';'stage';'domain';'units';'channel_order'; ...
        'method';'boundary_policy';'support_radius_pixels';'rgb';'masks'};
    assert(isequal(sort(fieldnames(result)),sort(expected_fields)));
    assert(strcmp(result.schema_version,'1.0') && strcmp(result.stage,'demosaic'));
    assert(strcmp(result.domain,'camera_rgb_linear') && strcmp(result.units,'relative'));
    assert(strcmp(result.channel_order,'RGB') && strcmp(result.method,'bilinear'));
    assert(strcmp(result.boundary_policy,'reflect_about_sample_centers'));
    assert(isequal(result.support_radius_pixels,1));
    assert(isa(result.rgb,'double') && ~issparse(result.rgb));
    assert(isequal(size(result.rgb),[3 5 3]));
    mask_names = {'observed_usable';'reconstruction_known';'reconstruction_valid'};
    assert(isequal(sort(fieldnames(result.masks)),sort(mask_names)));
    for k = 1:numel(mask_names)
        mask = result.masks.(mask_names{k});
        assert(islogical(mask) && isequal(size(mask),[3 5 3]) && all(mask(:)));
    end
    metrics = struct('output_fields',numel(expected_fields),'mask_fields',3, ...
        'channel_order','RGB','domain','camera_rgb_linear');
end

function metrics = constantChannels()
    patterns = {'RGGB','GRBG','GBRG','BGGR'};
    shapes = {[2 2],[2 5],[5 2],[3 5],[5 3],[4 6],[7 9]};
    constants = [-2 .25 8]; cases = 0;
    for p = 1:numel(patterns)
        for s = 1:numel(shapes)
            dimensions = shapes{s}; descriptor = allValid(dimensions,patterns{p});
            for active = 0:3
                values = constants;
                if active > 0, values(:) = 0; values(active) = constants(active); end
                mosaic = colorField(dimensions,patterns{p},values);
                actual = alev4.demosaicBayerLinear(mosaic,descriptor);
                for channel = 1:3
                    plane = actual.rgb(:,:,channel);
                    assert(all(plane(:)==values(channel)));
                end
                cases = cases+1;
            end
        end
    end
    metrics = struct('patterns',{patterns},'shape_count',numel(shapes), ...
        'constant_and_isolated_channel_cases',cases);
end

function metrics = ownSamples()
    patterns = {'RGGB','GRBG','GBRG','BGGR'};
    samples = [-0.0 eps(0) -eps(0) realmin realmin/2 -realmax realmax ...
        -1/8 1/16 3 -4 0 5/8 -7/4 2^52];
    mosaic = reshape(samples,3,5); colors = 'RGB'; checked = 0;
    for p = 1:numel(patterns)
        actual = alev4.demosaicBayerLinear(mosaic,allValid(size(mosaic),patterns{p}));
        for row = 1:size(mosaic,1)
            for column = 1:size(mosaic,2)
                channel = find(colors==colorAt(row,column,patterns{p}));
                value = actual.rgb(row,column,channel);
                assert(isequal(value,mosaic(row,column)));
                if mosaic(row,column)==0
                    assert(isequal(1/value,1/mosaic(row,column)), ...
                        'Own-channel signed zero was changed.');
                end
                checked = checked+1;
            end
        end
        assert(all(isfinite(actual.rgb(:))));
    end
    metrics = struct('exact_own_sample_checks',checked, ...
        'signed_zero_and_subnormal_preserved',true);
end

function metrics = impulses()
    patterns = {'RGGB','GRBG','GBRG','BGGR'};
    shapes = {[2 2],[3 5],[4 3]}; cases = 0; maximum_error = 0;
    for p = 1:numel(patterns)
        for s = 1:numel(shapes)
            descriptor = allValid(shapes{s},patterns{p});
            for site = 1:prod(shapes{s})
                mosaic = zeros(shapes{s}); mosaic(site) = (-1)^site*8;
                actual = alev4.demosaicBayerLinear(mosaic,descriptor);
                expected = scalarReference(mosaic,descriptor,'reflect');
                maximum_error = max(maximum_error,max(abs(actual.rgb(:)-expected.rgb(:))));
                assertSame(actual,expected); cases = cases+1;
            end
        end
    end
    metrics = struct('signed_impulse_cases',cases,'maximum_absolute_error',maximum_error);
end

function metrics = rampsAndEdges()
    patterns = {'RGGB','GRBG','GBRG','BGGR'};
    shapes = {[3 7],[7 3],[6 5]}; cases = 0;
    for p = 1:numel(patterns)
        for s = 1:numel(shapes)
            dimensions = shapes{s}; descriptor = allValid(dimensions,patterns{p});
            [rows,columns] = ndgrid(1:dimensions(1),1:dimensions(2));
            channel_ids = colorField(dimensions,patterns{p},[1 2 3]);
            inputs = {3*rows-2*columns-4, ...
                channel_ids.*(rows/4-columns/8)+8*channel_ids, ...
                8*(columns>=3)-2*(rows>=3)+channel_ids/8};
            for k = 1:numel(inputs)
                actual = alev4.demosaicBayerLinear(inputs{k},descriptor);
                expected = scalarReference(inputs{k},descriptor,'reflect');
                assertSame(actual,expected); cases = cases+1;
                if k == 1
                    for channel = 1:3
                        plane = actual.rgb(2:end-1,2:end-1,channel);
                        assert(isequal(plane,inputs{k}(2:end-1,2:end-1)));
                    end
                end
            end
        end
    end
    metrics = struct('scalar_reference_cases',cases,'signed_and_over_one_values',true, ...
        'interior_affine_reproduction',true);
end

function metrics = boundaryWeights()
    patterns = {'RGGB','GRBG','GBRG','BGGR'};
    for p = 1:numel(patterns)
        mosaic = colorField([2 2],patterns{p},[7 0 -3]);
        greens = find(mosaic==0); mosaic(greens(1)) = 4; mosaic(greens(2)) = 12;
        expected_green = 8*ones(2); expected_green(greens) = mosaic(greens);
        actual = alev4.demosaicBayerLinear(mosaic,allValid([2 2],patterns{p}));
        assert(isequal(actual.rgb(:,:,1),7*ones(2)));
        assert(isequal(actual.rgb(:,:,2),expected_green));
        assert(isequal(actual.rgb(:,:,3),-3*ones(2)));
        descriptor = allValid([2 2],patterns{p});
        descriptor.reconstruction_known(greens(1)) = false;
        descriptor.reconstruction_valid(greens) = false;
        descriptor.observed_usable(greens(2)) = false;
        mixed = alev4.demosaicBayerLinear(mosaic,descriptor);
        expected_known = true(2); expected_known(greens(1)) = false;
        expected_usable = false(2); expected_usable(greens(1)) = true;
        assert(isequal(mixed.masks.reconstruction_known(:,:,2),expected_known));
        assert(isequal(mixed.masks.observed_usable(:,:,2),expected_usable));
        assert(isequal(mixed.masks.reconstruction_valid(:,:,2),false(2)));
        assert(isequal(mixed.rgb,actual.rgb));
        assertSame(mixed,scalarReference(mosaic,descriptor,'reflect'));
    end
    mosaic = [1 2 3 4 5;16 32 64 128 256;512 1024 2048 4096 8192];
    actual = alev4.demosaicBayerLinear(mosaic,allValid([3 5],'RGGB'));
    assert(actual.rgb(1,1,2)==(2+16)/2 && actual.rgb(1,1,3)==32);
    assert(actual.rgb(1,3,2)==(2+4+2*64)/4);
    assert(actual.rgb(1,3,3)==(32+128)/2);
    assert(actual.rgb(3,5,2)==(4096+256)/2 && actual.rgb(3,5,3)==128);
    assert(actual.rgb(2,1,3)==32 && actual.rgb(1,2,1)==2);
    metrics = struct('two_by_two_patterns',4,'two_by_two_mixed_mask_cases',4, ...
        'explicit_odd_edge_corner_checks',8, ...
        'reflected_contributors_keep_fixed_weights',true);
end

function metrics = cropParity()
    patterns = {'RGGB','GRBG','GBRG','BGGR'};
    [rows,columns] = ndgrid(1:8,1:9); mosaic = rows.^2+columns.^2/8-4*rows;
    cases = 0;
    for p = 1:numel(patterns)
        descriptor = allValid(size(mosaic),patterns{p});
        descriptor.reconstruction_known(4,4) = false;
        descriptor.reconstruction_valid(4,4) = false;
        descriptor.observed_usable(5,5) = false;
        descriptor.reconstruction_valid(5,5) = false;
        full_result = alev4.demosaicBayerLinear(mosaic,descriptor);
        for first_row = 1:2
            for first_column = 1:2
                rr = first_row:first_row+4; cc = first_column:first_column+5;
                crop_descriptor = descriptor;
                crop_descriptor.cfa_pattern = [colorAt(rr(1),cc(1),patterns{p}) ...
                    colorAt(rr(1),cc(2),patterns{p}) colorAt(rr(2),cc(1),patterns{p}) ...
                    colorAt(rr(2),cc(2),patterns{p})];
                for field = {'observed_usable','reconstruction_known','reconstruction_valid'}
                    crop_descriptor.(field{1}) = descriptor.(field{1})(rr,cc);
                end
                cropped = alev4.demosaicBayerLinear(mosaic(rr,cc),crop_descriptor);
                assert(isequal(cropped.rgb(2:end-1,2:end-1,:), ...
                    full_result.rgb(rr(2:end-1),cc(2:end-1),:)));
                for field = {'observed_usable','reconstruction_known','reconstruction_valid'}
                    assert(isequal(cropped.masks.(field{1})(2:end-1,2:end-1,:), ...
                        full_result.masks.(field{1})(rr(2:end-1),cc(2:end-1),:)));
                end
                cases = cases+1;
            end
        end
    end
    metrics = struct('full_crop_pattern_and_origin_cases',cases, ...
        'comparison_excludes_crop_boundary_with_different_support',true);
end

function metrics = unusableSupport()
    patterns = {'RGGB','GRBG','GBRG','BGGR'};
    mosaic = reshape(1:15,3,5)/4; cases = 0; affected = 0;
    for p = 1:numel(patterns)
        descriptor = allValid(size(mosaic),patterns{p});
        baseline = alev4.demosaicBayerLinear(mosaic,descriptor);
        for site = 1:numel(mosaic)
            bad = descriptor; bad.observed_usable(site) = false;
            bad.reconstruction_valid(site) = false;
            actual = alev4.demosaicBayerLinear(mosaic,bad);
            expected = scalarReference(mosaic,bad,'reflect');
            assertSame(actual,expected);
            assert(isequal(actual.rgb,baseline.rgb),'Invalid contributor changed interpolation values.');
            assert(all(actual.masks.reconstruction_known(:)));
            assert(any(~actual.masks.observed_usable(:)));
            assert(any(actual.masks.observed_usable(:)));
            affected = affected+sum(~actual.masks.observed_usable(:)); cases = cases+1;
        end
    end
    metrics = struct('each_site_each_pattern_cases',cases, ...
        'total_affected_output_components',affected,'invalid_values_never_dropped',true);
end

function metrics = knownnessTruthTable()
    % States are [usable known valid]: valid, unknown, known physical
    % invalid, and known unusable. All 4^4 axial-neighbour combinations
    % exercise an independently stated three-valued AND truth table.
    states = logical([1 1 1;1 0 0;1 1 0;0 1 0]);
    sites = [2 3;4 3;3 2;3 4]; mosaic = reshape(1:25,5,5);
    cases = 0; unknown_outputs = 0; known_invalid_outputs = 0;
    for encoded = 0:255
        descriptor = allValid(size(mosaic),'RGGB');
        chosen = zeros(1,4); remainder = encoded;
        for k = 1:4
            chosen(k) = mod(remainder,4)+1; remainder = floor(remainder/4);
            row = sites(k,1); column = sites(k,2);
            descriptor.observed_usable(row,column) = states(chosen(k),1);
            descriptor.reconstruction_known(row,column) = states(chosen(k),2);
            descriptor.reconstruction_valid(row,column) = states(chosen(k),3);
        end
        actual = alev4.demosaicBayerLinear(mosaic,descriptor);
        expected_usable = ~any(chosen==4);
        expected_valid = all(chosen==1);
        expected_known = any(chosen>=3) || ~any(chosen==2);
        assert(actual.masks.observed_usable(3,3,2)==expected_usable);
        assert(actual.masks.reconstruction_known(3,3,2)==expected_known);
        assert(actual.masks.reconstruction_valid(3,3,2)==expected_valid);
        assert(actual.rgb(3,3,2)==13);
        unknown_outputs = unknown_outputs+~expected_known;
        known_invalid_outputs = known_invalid_outputs+(expected_known && ~expected_valid);
        cases = cases+1;
    end
    assert(unknown_outputs>0 && known_invalid_outputs>0);
    metrics = struct('truth_table_cases',cases,'unknown_outputs',unknown_outputs, ...
        'known_invalid_outputs',known_invalid_outputs);
end

function metrics = mixedMasks()
    patterns = {'RGGB','GRBG','GBRG','BGGR'};
    mosaic = reshape(-7:7,5,3); cases = 0;
    for p = 1:numel(patterns)
        descriptor = allValid(size(mosaic),patterns{p});
        descriptor.reconstruction_known([1 3 7 15]) = false;
        descriptor.reconstruction_valid([1 3 7 15]) = false;
        descriptor.reconstruction_valid([2 11]) = false;
        descriptor.observed_usable([5 13]) = false;
        descriptor.reconstruction_valid([5 13]) = false;
        actual = alev4.demosaicBayerLinear(mosaic,descriptor);
        assertSame(actual,scalarReference(mosaic,descriptor,'reflect'));
        assert(any(~actual.masks.reconstruction_known(:)));
        assert(~any(actual.masks.reconstruction_valid(:) & ~actual.masks.reconstruction_known(:)));
        assert(~any(actual.masks.reconstruction_valid(:) & ~actual.masks.observed_usable(:)));
        cases = cases+1;
    end
    metrics = struct('mixed_mask_pattern_cases',cases,'unknown_value_bits_false',true);
end

function metrics = descriptorErrors()
    mosaic = ones(2); descriptor = allValid([2 2],'RGGB'); count = 0;
    bad_descriptors = {[],1,'RGGB',{descriptor},repmat(descriptor,1,2),struct()};
    for k = 1:numel(bad_descriptors)
        reject(@()alev4.demosaicBayerLinear(mosaic,bad_descriptors{k}), ...
            'ALEV4:InvalidDemosaicDescriptor'); count = count+1;
    end
    fields = fieldnames(descriptor);
    for k = 1:numel(fields)
        bad = rmfield(descriptor,fields{k});
        reject(@()alev4.demosaicBayerLinear(mosaic,bad),'ALEV4:InvalidDemosaicDescriptor');
        count = count+1;
    end
    bad = descriptor; bad.method = 'bilinear';
    reject(@()alev4.demosaicBayerLinear(mosaic,bad),'ALEV4:InvalidDemosaicDescriptor');
    count = count+1;
    patterns = {'','RGBG','RRGB','RGGB ',['RGGB' char(0)],['RG';'GB'],{'RGGB'},1,true};
    for k = 1:numel(patterns)
        bad = descriptor; bad.cfa_pattern = patterns{k};
        reject(@()alev4.demosaicBayerLinear(mosaic,bad),'ALEV4:InvalidDemosaicDescriptor');
        count = count+1;
    end
    lower_case = descriptor; lower_case.cfa_pattern = 'rggb';
    assert(isequal(alev4.demosaicBayerLinear(mosaic,lower_case), ...
        alev4.demosaicBayerLinear(mosaic,descriptor)));
    metrics = struct('descriptor_rejections',count,'lower_case_existing_cfa_convention',true);
end

function metrics = inputErrors()
    descriptor = allValid([2 2],'RGGB'); count = 0;
    inputs = {[],zeros(0,2),zeros(2,0),1,[1 2],[1;2], ...
        ones(2,2,2),ones(2,2,1,2),true(2),{'1','2';'3','4'}, ...
        struct(),['12';'34'],[1 NaN;2 3],[Inf 1;2 3],[-Inf 1;2 3], ...
        [1 2;3 4+1i],sparse([1 2;3 Inf])};
    for k = 1:numel(inputs)
        reject(@()alev4.demosaicBayerLinear(inputs{k},descriptor),'ALEV4:InvalidDemosaicInput');
        count = count+1;
    end
    reject(@()alev4.demosaicBayerLinear(),'ALEV4:InvalidDemosaicInput');
    reject(@()alev4.demosaicBayerLinear(ones(2)),'ALEV4:InvalidDemosaicInput');
    metrics = struct('input_rejections',count+2,'singleton_images_rejected',true);
end

function metrics = maskErrors()
    mosaic = ones(3,5); descriptor = allValid(size(mosaic),'RGGB'); count = 0;
    fields = {'observed_usable','reconstruction_known','reconstruction_valid'};
    values = {ones(3,5),zeros(3,5,'uint8'),true,false(5,3),false(3,5,2), ...
        false(0,5),repmat('0',3,5),cell(3,5),sparse(ones(3,5))};
    for k = 1:numel(fields)
        for n = 1:numel(values)
            bad = descriptor; bad.(fields{k}) = values{n};
            reject(@()alev4.demosaicBayerLinear(mosaic,bad),'ALEV4:InvalidDemosaicMask');
            count = count+1;
        end
    end
    bad = descriptor; bad.reconstruction_known(1,1) = false;
    reject(@()alev4.demosaicBayerLinear(mosaic,bad),'ALEV4:InvalidDemosaicMask');
    bad = descriptor; bad.observed_usable(1,1) = false;
    reject(@()alev4.demosaicBayerLinear(mosaic,bad),'ALEV4:InvalidDemosaicMask');
    metrics = struct('mask_rejections',count+2,'unknown_valid_and_unusable_valid_rejected',true);
end

function metrics = representations()
    mosaic = reshape(-7:7,3,5); descriptor = allValid(size(mosaic),'GBRG');
    descriptor.reconstruction_known(1,1) = false;
    descriptor.reconstruction_valid(1,1) = false;
    saved_mosaic = mosaic; saved_descriptor = descriptor; before = rng;
    baseline = alev4.demosaicBayerLinear(mosaic,descriptor);
    representations = {single(mosaic),int8(mosaic),int16(mosaic),int32(mosaic), ...
        int64(mosaic),sparse(mosaic)};
    for k = 1:numel(representations)
        assert(isequal(alev4.demosaicBayerLinear(representations{k},descriptor),baseline));
    end
    unsigned = abs(mosaic); unsigned_base = alev4.demosaicBayerLinear(unsigned,descriptor);
    representations = {uint8(unsigned),uint16(unsigned),uint32(unsigned),uint64(unsigned)};
    for k = 1:numel(representations)
        assert(isequal(alev4.demosaicBayerLinear(representations{k},descriptor),unsigned_base));
    end
    sparse_masks = descriptor;
    for field = {'observed_usable','reconstruction_known','reconstruction_valid'}
        sparse_masks.(field{1}) = sparse(descriptor.(field{1}));
    end
    assert(isequal(alev4.demosaicBayerLinear(sparse(mosaic),sparse_masks),baseline));
    assert(isequal(mosaic,saved_mosaic) && isequal(descriptor,saved_descriptor));
    assert(isequal(before,rng()));
    metrics = struct('equivalent_numeric_representation_cases',11, ...
        'sparse_native_logical_masks_supported',true,'input_immutability',true,'rng_unchanged',true);
end

function metrics = allocationBounds()
    descriptor = allValid([2 2],'RGGB');
    % A small number of sparse columns keeps these descriptors tiny. The
    % first case exceeds the RGB bound by two values while its numeric
    % input remains below ten million. Mismatched tiny masks ensure the
    % size error precedes any image-shape conversion/working allocation.
    shapes = {[1666667 2],[5000000 2],[5000001 2]};
    for k = 1:numel(shapes)
        shape = shapes{k}; oversized = sparse(shape(1),shape(2));
        reject(@()alev4.demosaicBayerLinear(oversized,descriptor),'ALEV4:DemosaicSize');
        assert(nnz(oversized)==0 && issparse(oversized));
    end
    metrics = struct('sparse_preflight_cases',numel(shapes), ...
        'smallest_rejected_input_values',3333334,'smallest_rejected_rgb_values',10000002, ...
        'numeric_input_limit',1e7,'rgb_output_limit',1e7,'large_dense_allocation',false);
end

function metrics = extremesAndControls()
    descriptor = allValid([3 3],'RGGB');
    positive = alev4.demosaicBayerLinear(realmax*ones(3),descriptor);
    negative = alev4.demosaicBayerLinear(-realmax*ones(3),descriptor);
    assert(all(positive.rgb(:)==realmax) && all(negative.rgb(:)==-realmax));
    mosaic = zeros(3); mosaic(1,2) = realmax; mosaic(3,2) = -realmax;
    mosaic(2,1) = realmax; mosaic(2,3) = -realmax;
    cancelled = alev4.demosaicBayerLinear(mosaic,descriptor);
    assert(cancelled.rgb(2,2,2)==0 && all(isfinite(cancelled.rgb(:))));

    mosaic = [1 2 3 4 5;16 32 64 128 256;512 1024 2048 4096 8192];
    descriptor = allValid(size(mosaic),'RGGB');
    correct = alev4.demosaicBayerLinear(mosaic,descriptor);
    clamp = scalarReference(mosaic,descriptor,'clamp');
    assert(~isequal(correct.rgb,clamp.rgb),'Fixture cannot reject edge clamping.');
    wrong_pattern = descriptor; wrong_pattern.cfa_pattern = 'BGGR';
    swapped = alev4.demosaicBayerLinear(mosaic,wrong_pattern);
    assert(~isequal(correct.rgb,swapped.rgb),'Fixture cannot reject reversed CFA channels.');
    assert(correct.rgb(1,1,2)~=mosaic(1,2),'Fixture cannot reject nearest-neighbour green.');
    bad = descriptor; bad.observed_usable(2,3) = false; bad.reconstruction_valid(2,3) = false;
    invalid = alev4.demosaicBayerLinear(mosaic,bad);
    assert(invalid.rgb(1,3,2)==(2+4+2*64)/4);
    assert(invalid.rgb(1,3,2)~=(2+4)/2,'Fixture cannot reject invalid-sample renormalization.');
    assert(~invalid.masks.observed_usable(1,3,2) && ...
        invalid.masks.reconstruction_known(1,3,2) && ~invalid.masks.reconstruction_valid(1,3,2));
    metrics = struct('finite_extreme_cases',3,'signed_cancellation_allowed',true, ...
        'wrong_models',{{'edge_clamping','reversed_cfa_channels', ...
        'nearest_neighbour_green','drop_invalid_and_renormalize'}});
end

function descriptor = allValid(dimensions,pattern)
    descriptor = struct('cfa_pattern',pattern,'observed_usable',true(dimensions), ...
        'reconstruction_known',true(dimensions),'reconstruction_valid',true(dimensions));
end

function mosaic = colorField(dimensions,pattern,values)
    mosaic = zeros(dimensions); colors = 'RGB';
    for row = 1:dimensions(1)
        for column = 1:dimensions(2)
            channel = find(colors==colorAt(row,column,pattern));
            mosaic(row,column) = values(channel);
        end
    end
end

function color = colorAt(row,column,pattern)
    color = pattern(2*mod(row-1,2)+mod(column-1,2)+1);
end

function result = scalarReference(mosaic,descriptor,boundary)
    % Decide support from the unbounded Bayer lattice, then independently
    % resolve each scalar coordinate at the finite image boundary. Unlike
    % production this visits individual pixels and enumerates all 9 offsets.
    height = size(mosaic,1); width = size(mosaic,2); colors = 'RGB';
    rgb = zeros(height,width,3); usable = false(height,width,3);
    known = false(height,width,3); valid = false(height,width,3);
    for row = 1:height
        for column = 1:width
            own = colorAt(row,column,descriptor.cfa_pattern);
            for channel = 1:3
                total = 0; contributors = 0; usable_count = 0;
                known_count = 0; valid_count = 0; known_invalid_count = 0;
                for delta_row = -1:1
                    for delta_column = -1:1
                        if colors(channel)==own
                            included = delta_row==0 && delta_column==0;
                        elseif own=='G' || colors(channel)=='G'
                            included = abs(delta_row)+abs(delta_column)==1 && ...
                                colorAt(row+delta_row,column+delta_column,descriptor.cfa_pattern)==colors(channel);
                        else
                            included = abs(delta_row)==1 && abs(delta_column)==1;
                        end
                        if ~included, continue; end
                        rr = scalarBoundary(row+delta_row,height,boundary);
                        cc = scalarBoundary(column+delta_column,width,boundary);
                        total = total+double(mosaic(rr,cc)); contributors = contributors+1;
                        usable_count = usable_count+descriptor.observed_usable(rr,cc);
                        known_count = known_count+descriptor.reconstruction_known(rr,cc);
                        valid_count = valid_count+descriptor.reconstruction_valid(rr,cc);
                        if descriptor.reconstruction_known(rr,cc) && ~descriptor.reconstruction_valid(rr,cc)
                            known_invalid_count = known_invalid_count+1;
                        end
                    end
                end
                assert(contributors==1 || contributors==2 || contributors==4);
                rgb(row,column,channel) = total/contributors;
                usable(row,column,channel) = usable_count==contributors;
                known(row,column,channel) = known_invalid_count>0 || known_count==contributors;
                valid(row,column,channel) = valid_count==contributors;
            end
        end
    end
    result = struct('rgb',rgb,'masks',struct('observed_usable',usable, ...
        'reconstruction_known',known,'reconstruction_valid',valid));
end

function index = scalarBoundary(index,extent,boundary)
    if strcmp(boundary,'clamp')
        index = max(1,min(extent,index));
    elseif index < 1
        index = 2-index;
    elseif index > extent
        index = 2*extent-index;
    end
end

function assertSame(actual,expected)
    assert(isequal(actual.rgb,expected.rgb),'Bilinear values differ from the scalar expectation.');
    assert(isequal(actual.masks,expected.masks),'Support masks differ from the scalar expectation.');
end

function reject(callback,identifier)
    before = rng; caught = false;
    try
        callback();
    catch err
        caught = true;
        assert(strcmp(err.identifier,identifier), ...
            ['Expected ' identifier ', received ' err.identifier ': ' err.message]);
    end
    assert(caught,['Expected rejection: ' identifier]);
    assert(isequal(before,rng()),'Rejected demosaic call changed caller RNG state.');
end
