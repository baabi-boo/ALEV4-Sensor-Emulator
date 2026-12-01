function report = test_phase5_profile()
%TEST_PHASE5_PROFILE Explicit reference, mapping domains and pure validation.
%   Fixtures are assumed synthetic profiles, not camera calibration data.
    caller_rng = rng;
    guard = onCleanup(@() rng(caller_rng)); %#ok<NASGU>
    names = {'explicit_reference_and_defaults', ...
        'strict_profile_schema_and_arguments', ...
        'reference_scale_numeric_domain', ...
        'complete_mapping_required_no_inference', ...
        'matrix_and_white_balance_domains', ...
        'exact_color_domain_descriptors', ...
        'assumption_text_bounds', ...
        'source_id_row_uniqueness_bounds', ...
        'dense_binary64_canonicalization', ...
        'singular_forward_matrices', ...
        'preconversion_shape_guards', ...
        'rng_and_input_immutability'};
    testDefaults();
    testProfileSchema();
    testReferenceScale();
    testCompleteMapping();
    testMappingNumeric();
    testDomainDescriptors();
    testAssumptionText();
    testSourceIds();
    classes = testCanonicalization();
    testSingularMatrices();
    testShapeGuards();
    testIsolation();
    tests = repmat(struct('name', '', 'status', 'passed', 'passed', true), ...
        1, numel(names));
    for k = 1:numel(names), tests(k).name = names{k}; end
    metrics = struct('numeric_classes', {classes}, 'profile_numeric_values', 13, ...
        'assumption_character_limit', 1024, 'source_id_character_limit', 128, ...
        'source_id_count_limit', 32, 'expected_random_draws', 0);
    report = struct('suite', 'phase5_profile', 'status', 'passed', 'passed', true, ...
        'test_count', numel(names), 'tests', tests, 'metrics', metrics);
    fprintf('PASS: Phase 5 explicit color profiles, %d test groups.\n', numel(names));
end

function testDefaults()
    profile = alev4.createColorProfile(struct('reference_e', 1024));
    expected = struct('schema_version', '1.0', 'reference_e', 1024, ...
        'mapping', [], 'demosaic_method', 'bilinear', ...
        'boundary_policy', 'reflect_about_sample_centers', ...
        'parameter_classification', 'assumed');
    assert(isequal(profile, expected));
    assert(isequal(fieldnames(profile), fieldnames(expected)));
    assert(isequal(profile, alev4.createColorProfile(profile)));
    explicit_empty = alev4.createColorProfile(struct('reference_e', 1024, 'mapping', []));
    assert(isequal(profile, explicit_empty));
    assert(isempty(profile.mapping) && isa(profile.mapping, 'double') && ...
        ~issparse(profile.mapping) && isequal(size(profile.mapping), [0 0]));
    changed_reference = alev4.createColorProfile(struct('reference_e', 3.25));
    assert(changed_reference.reference_e == 3.25 && isempty(changed_reference.mapping));
end

function testProfileSchema()
    expectError(@() alev4.createColorProfile(), 'ALEV4:ColorProfileArguments');
    expectError(@() alev4.createColorProfile(struct('reference_e', 1), 2), ...
        {'ALEV4:ColorProfileArguments', 'Octave:invalid-fun-call', ...
         'MATLAB:TooManyInputs', 'MATLAB:maxrhs'});
    invalid = {[], 1, true, 'profile', {struct()}, struct([]), repmat(struct(), 1, 2)};
    for k = 1:numel(invalid)
        expectError(@() alev4.createColorProfile(invalid{k}), 'ALEV4:InvalidColorProfile');
    end
    expectError(@() alev4.createColorProfile(struct()), 'ALEV4:InvalidColorProfile');
    expectError(@() alev4.createColorProfile(struct('mapping', mappingFixture())), ...
        'ALEV4:InvalidColorProfile');
    fields = {'schema_version', 'demosaic_method', 'boundary_policy', 'parameter_classification'};
    canonical = alev4.createColorProfile(struct('reference_e', 1));
    for f = 1:numel(fields)
        field = fields{f}; token = canonical.(field);
        invalid = {1, true, [], '', [token ' '], upper(token), token.', {token}, ...
            [token char(0)], [token; token]};
        if strcmp(upper(token), token), invalid(6) = []; end
        for k = 1:numel(invalid)
            candidate = canonical; candidate.(field) = invalid{k};
            expectError(@() alev4.createColorProfile(candidate), 'ALEV4:InvalidColorProfile');
        end
    end
    for field = {'ei', 'exposure_s', 'full_well_e', 'matrix_camera_to_awg4', ...
            'white_balance_gains', 'calibrated_alev4', 'unknown'}
        candidate = canonical; candidate.(field{1}) = 1;
        expectError(@() alev4.createColorProfile(candidate), 'ALEV4:UnknownColorProfileField');
    end
end

function testReferenceScale()
    invalid = {[], 0, -0, -1, -realmin, Inf, -Inf, NaN, 1+1i, true, false, ...
        '1', {1}, struct(), [1 2], [1; 2], ones(2, 2), ones(1, 1, 2)};
    for k = 1:numel(invalid)
        candidate = struct(); candidate.reference_e = invalid{k};
        expectError(@() alev4.createColorProfile(candidate), 'ALEV4:InvalidColorProfile');
    end
    % The profile stores a scale; supported divisions depend on later data.
    % Positive finite extremes must not be rejected as though pixels existed.
    for value = {realmin*eps, realmin, 0.5, realmax, uint64(intmax('uint64'))}
        profile = alev4.createColorProfile(struct('reference_e', value{1}));
        assertDenseDouble(profile.reference_e, double(value{1}));
        assert(profile.reference_e > 0 && isfinite(profile.reference_e));
    end
end

function testCompleteMapping()
    mapping = mappingFixture();
    profile = alev4.createColorProfile(struct('reference_e', 512, 'mapping', mapping));
    assert(isequal(profile.mapping, mapping));
    fields = fieldnames(mapping);
    for k = 1:numel(fields)
        incomplete = rmfield(mapping, fields{k});
        expectError(@() alev4.createColorProfile(struct('reference_e', 512, ...
            'mapping', incomplete)), 'ALEV4:InvalidColorProfile');
    end
    invalid = {0, 1, true, false, '', 'mapping', {}, {mapping}, ...
        struct(), struct([]), repmat(mapping, 1, 2), zeros(0, 3), zeros(3, 0)};
    for k = 1:numel(invalid)
        candidate = struct('reference_e', 512); candidate.mapping = invalid{k};
        expectError(@() alev4.createColorProfile(candidate), 'ALEV4:InvalidColorProfile');
    end
    for field = {'matrix', 'wb', 'ei', 'measured', 'unknown'}
        candidate = mapping; candidate.(field{1}) = 1;
        expectError(@() alev4.createColorProfile(struct('reference_e', 512, ...
            'mapping', candidate)), 'ALEV4:UnknownColorProfileField');
    end
    reversed = orderfields(mapping, numel(fields):-1:1);
    reordered = alev4.createColorProfile(struct('reference_e', 512, 'mapping', reversed));
    assert(isequal(fieldnames(reordered.mapping), fields));
    assert(isequal(profile, reordered));
end

function testMappingNumeric()
    invalid_matrix = {[], 1, true(3, 3), '123', {eye(3)}, struct(), ones(2, 2), ...
        ones(3, 4), ones(1, 9), ones(9, 1), ones(3, 3, 2), ...
        reshape(1:9, [3 1 3]), eye(3)+1i*eye(3)};
    for value = {NaN, Inf, -Inf}
        matrix = eye(3); matrix(2, 3) = value{1};
        invalid_matrix{end+1} = matrix; %#ok<AGROW>
    end
    for k = 1:numel(invalid_matrix)
        mapping = mappingFixture(); mapping.matrix_camera_to_awg4 = invalid_matrix{k};
        expectError(@() profileWithMapping(mapping), 'ALEV4:InvalidColorProfile');
    end
    invalid_gains = {[], 1, [1; 2; 3], ones(3, 3), true(1, 3), '123', ...
        {[1 2 3]}, struct(), ones(1, 3, 2), [1 2 3+1i], ...
        [0 1 1], [1 0 1], [1 1 0], [-1 1 1], [1 -eps 1], [1 1 -realmin], ...
        [NaN 1 1], [1 Inf 1], [1 1 -Inf]};
    for k = 1:numel(invalid_gains)
        mapping = mappingFixture(); mapping.white_balance_gains = invalid_gains{k};
        expectError(@() profileWithMapping(mapping), 'ALEV4:InvalidColorProfile');
    end
    mapping = mappingFixture();
    mapping.matrix_camera_to_awg4 = [-realmax 0 realmin; 0 0 0; -1 .25 2];
    mapping.white_balance_gains = [realmin*eps realmin realmax];
    profile = profileWithMapping(mapping);
    assert(isequal(profile.mapping.matrix_camera_to_awg4, mapping.matrix_camera_to_awg4));
    assert(isequal(profile.mapping.white_balance_gains, mapping.white_balance_gains));
end

function testDomainDescriptors()
    fields = {'input_domain', 'output_domain', 'channel_order', ...
        'matrix_convention', 'parameter_classification'};
    wrong_domains = {'awg4_linear', 'camera_rgb_linear', 'BGR', 'row_vector', 'measured'};
    for f = 1:numel(fields)
        mapping = mappingFixture(); token = mapping.(fields{f});
        invalid = {wrong_domains{f}, '', [token ' '], token.', {token}, ...
            [token char(0)], [token; token], 1, true};
        for k = 1:numel(invalid)
            mapping.(fields{f}) = invalid{k};
            expectError(@() profileWithMapping(mapping), 'ALEV4:InvalidColorProfile');
        end
    end
    mapping = mappingFixture(); mapping.matrix_camera_to_awg4 = eye(3);
    mapping.parameter_classification = 'calibrated';
    expectError(@() profileWithMapping(mapping), 'ALEV4:InvalidColorProfile');
end

function testAssumptionText()
    fields = {'illuminant_assumption', 'reference_white_assumption'};
    invalid = {'', [], 1, true, {'D65'}, struct(), ['a'; 'b'], ['ab'; 'cd'], ...
        repmat('x', 1, 1025), ['before' char(0) 'after'], char(0)};
    for f = 1:numel(fields)
        for k = 1:numel(invalid)
            mapping = mappingFixture(); mapping.(fields{f}) = invalid{k};
            expectError(@() profileWithMapping(mapping), 'ALEV4:InvalidColorProfile');
        end
        for value = {'x', repmat('x', 1, 1024), ['Assumed ' char(233) char(10) 'D65']}
            mapping = mappingFixture(); mapping.(fields{f}) = value{1};
            profile = profileWithMapping(mapping);
            assert(isequal(profile.mapping.(fields{f}), value{1}));
        end
    end
end

function testSourceIds()
    invalid = {{}, 'ID', [], 1, true, {'same', 'same'}, {'one'; 'two'}, ...
        {'a', 'b'; 'c', 'd'}, repmat({'ID'}, 1, 33), {{'nested'}}, {''}, {1}, ...
        {true}, {['a'; 'b']}, {repmat('x', 1, 129)}, {['x' char(0)]}};
    for k = 1:numel(invalid)
        mapping = mappingFixture(); mapping.source_ids = invalid{k};
        expectError(@() profileWithMapping(mapping), 'ALEV4:InvalidColorProfile');
    end
    sources = cell(1, 32);
    for k = 1:32, sources{k} = [sprintf('%02d', k) repmat('x', 1, 126)]; end
    mapping = mappingFixture(); mapping.source_ids = sources;
    profile = profileWithMapping(mapping);
    assert(isequal(profile.mapping.source_ids, sources));
    % Only the frozen character-row/NUL/length contract constrains IDs.
    % Do not invent an identifier grammar or normalize case and whitespace.
    sources = {'ID', 'id', 'assumed source / test', ['source-' char(233)]};
    mapping.source_ids = sources; profile = profileWithMapping(mapping);
    assert(isequal(profile.mapping.source_ids, sources));
end

function classes = testCanonicalization()
    classes = {'double', 'single', 'uint8', 'uint16', 'uint32', 'uint64', ...
        'int8', 'int16', 'int32', 'int64'};
    for k = 1:numel(classes)
        mapping = mappingFixture();
        mapping.matrix_camera_to_awg4 = cast([1 2 3; 4 5 6; 7 8 9], classes{k});
        mapping.white_balance_gains = cast([1 2 3], classes{k});
        candidate = struct('reference_e', cast(7, classes{k}), 'mapping', mapping);
        original = candidate; profile = alev4.createColorProfile(candidate);
        assert(isequal(candidate, original));
        assertDenseDouble(profile.reference_e, 7);
        assertDenseDouble(profile.mapping.matrix_camera_to_awg4, ...
            double(mapping.matrix_camera_to_awg4));
        assertDenseDouble(profile.mapping.white_balance_gains, [1 2 3]);
        assert(isequal(profile, alev4.createColorProfile(profile)));
        empty_profile = alev4.createColorProfile(struct('reference_e', 1, ...
            'mapping', cast([], classes{k})));
        assertDenseDouble(empty_profile.mapping, []);
    end
    mapping = mappingFixture();
    mapping.matrix_camera_to_awg4 = sparse([-1 0 2; 0 3 0; 4 0 -.5]);
    mapping.white_balance_gains = sparse([.5 1 2]);
    profile = alev4.createColorProfile(struct('reference_e', sparse(3.5), 'mapping', mapping));
    assertDenseDouble(profile.reference_e, 3.5);
    assertDenseDouble(profile.mapping.matrix_camera_to_awg4, full(mapping.matrix_camera_to_awg4));
    assertDenseDouble(profile.mapping.white_balance_gains, [.5 1 2]);
    profile = alev4.createColorProfile(struct('reference_e', 1, 'mapping', sparse([])));
    assertDenseDouble(profile.mapping, []);
end

function testSingularMatrices()
    matrices = {zeros(3, 3), [1 2 3; 2 4 6; 0 0 0], diag([1 0 -2]), ...
        [1 -1 0; 0 1 -1; -1 0 1], eye(3)};
    for k = 1:numel(matrices)
        mapping = mappingFixture(); mapping.matrix_camera_to_awg4 = matrices{k};
        profile = profileWithMapping(mapping);
        assert(isequal(profile.mapping.matrix_camera_to_awg4, matrices{k}));
        assert(strcmp(profile.mapping.parameter_classification, 'assumed'));
    end
end

function testShapeGuards()
    % Sparse descriptors represent hundreds of millions of entries while
    % storing only a few column pointers. Rejection must precede full().
    huge_scalar = sparse(100000001, 1);
    expectError(@() alev4.createColorProfile(struct('reference_e', huge_scalar)), ...
        'ALEV4:InvalidColorProfile');
    mapping = mappingFixture(); mapping.matrix_camera_to_awg4 = sparse(100000001, 3);
    expectError(@() profileWithMapping(mapping), 'ALEV4:InvalidColorProfile');
    mapping = mappingFixture(); mapping.white_balance_gains = huge_scalar;
    expectError(@() profileWithMapping(mapping), 'ALEV4:InvalidColorProfile');
    expectError(@() alev4.createColorProfile(struct('reference_e', 1, ...
        'mapping', sparse(100000001, 0))), 'ALEV4:InvalidColorProfile');
end

function testIsolation()
    rng(55001, 'twister'); before = rng;
    mapping = mappingFixture();
    mapping.matrix_camera_to_awg4 = sparse([-2 0 1; .25 3 0; 1 0 -4]);
    mapping.white_balance_gains = single([.5 1 2]);
    candidate = struct('reference_e', single(512), 'mapping', mapping);
    original = candidate; first = alev4.createColorProfile(candidate);
    assert(isequal(candidate, original) && isequal(before, rng()));
    rng(55002, 'twister'); second_before = rng;
    second = alev4.createColorProfile(candidate);
    assert(isequal(first, second), 'Color profile depends on caller random state.');
    assert(isequal(candidate, original) && isequal(second_before, rng()));
    retained = first; alev4.createColorProfile(first);
    assert(isequal(first, retained) && isequal(second_before, rng()));
    bad = candidate; bad.mapping.matrix_camera_to_awg4(2, 3) = NaN; original_bad = bad;
    expectError(@() alev4.createColorProfile(bad), 'ALEV4:InvalidColorProfile');
    assert(isequaln(bad, original_bad) && isequal(second_before, rng()));
end

function mapping = mappingFixture()
    mapping = struct('matrix_camera_to_awg4', [1.1 -.1 0; .2 .7 .1; 0 -.2 1.2], ...
        'white_balance_gains', [1.5 1 .75], 'input_domain', 'camera_rgb_linear', ...
        'output_domain', 'awg4_linear', 'channel_order', 'RGB', ...
        'matrix_convention', 'column_vector', ...
        'illuminant_assumption', 'Assumed D65 synthetic illuminant.', ...
        'reference_white_assumption', 'Assumed normalized synthetic neutral.', ...
        'source_ids', {{'ASSUMED-P5-MATRIX', 'ASSUMED-P5-WHITE-BALANCE'}}, ...
        'parameter_classification', 'assumed');
end

function profile = profileWithMapping(mapping)
    profile = alev4.createColorProfile(struct('reference_e', 1024, 'mapping', mapping));
end

function assertDenseDouble(actual, expected)
    assert(isa(actual, 'double') && ~issparse(actual) && isequal(actual, expected));
end

function expectError(callback, identifier)
    before = rng; caught = false;
    try
        callback();
    catch err
        caught = true;
        if iscell(identifier), expected = identifier; else, expected = {identifier}; end
        assert(any(strcmp(err.identifier, expected)), ...
            ['Expected ' strjoin(expected, ' or ') ', received ' err.identifier ': ' err.message]);
    end
    assert(caught, 'Expected malformed color profile to reject.');
    assert(isequal(before, rng()), 'Rejected color profile changed caller RNG.');
end
