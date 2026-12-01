function report = test_phase5_mapping()
%TEST_PHASE5_MAPPING Independent camera and published linear-color oracles.
%   Published anchors are transcribed from PHASE5_SOURCES.md S5-02 and the
%   independently calculated decimal vectors in agent report a002.md.
%   AWG4 XYZ is also derived independently from the primary/white xy values.
    caller_rng = rng;
    guard = onCleanup(@() rng(caller_rng)); %#ok<NASGU>
    names = {'explicit_camera_mapping_and_metadata', ...
        'camera_orientation_channel_and_white_balance_controls', ...
        'singular_identity_and_zero_forward_matrices', ...
        'exhaustive_usable_known_valid_support', ...
        'exact_nonzero_support_and_matrix_underflow', ...
        'published_xyz_basis_neutral_and_signed_anchors', ...
        'independent_primary_derived_xyz', ...
        'published_aces_ap0_basis_neutral_and_signed_anchors', ...
        'published_transpose_and_channel_controls', ...
        'last_axis_shapes_and_numeric_representations', ...
        'strict_masks_profiles_inputs_and_finite_values', ...
        'white_balance_and_matrix_numeric_boundaries', ...
        'represented_size_preflight_before_sparse_expansion', ...
        'success_failure_rng_and_input_isolation'};
    fixture = cameraOracle();
    camera_controls = cameraControls(fixture);
    singularMatrices();
    mask_cases = supportMasks();
    tinySupport();
    xyz_error = xyzAnchors();
    derived_error = primaryDerivedXYZ();
    ap0_error = ap0Anchors();
    published_controls = publishedControls();
    shape_cases = shapesAndTypes();
    input_rejections = invalidInputs();
    boundary_rejections = numericBoundaries();
    budget_rejections = allocationPreflight();
    rngIsolation();
    tests = repmat(struct('name','','status','passed','passed',true),1,numel(names));
    for k = 1:numel(names), tests(k).name = names{k}; end
    metrics = struct('camera_scalar_oracle_tolerance',0, ...
        'source_anchor_absolute_tolerance',3e-15, ...
        'xyz_source_anchor_max_error',xyz_error, ...
        'primary_derived_xyz_max_error',derived_error, ...
        'ap0_source_anchor_max_error',ap0_error, ...
        'mask_input_combinations',mask_cases, ...
        'shape_and_representation_cases',shape_cases, ...
        'rejected_input_cases',input_rejections, ...
        'rejected_arithmetic_cases',boundary_rejections, ...
        'allocation_preflight_cases',budget_rejections, ...
        'wrong_model_controls',{[camera_controls published_controls]}, ...
        'all_zero_rows_known_valid',true,'random_samples_consumed_by_apis',0);
    report = struct('suite','phase5_mapping','status','passed','passed',true, ...
        'test_count',numel(names),'tests',tests,'metrics',metrics);
    fprintf('PASS: Phase 5 linear mappings, %d test groups.\n',numel(names));
end

function fixture = cameraOracle()
    camera = reshape([-2 4 8 1 -3 .5 .25 2 -1 -4 3 16 7 -.5 -8 2 -6 .125],2,3,3);
    matrix = [1 .5 -.25;-.5 2 .125;.25 -.75 1.5];
    gains = [2 .5 4];
    profile = fixtureProfile(matrix,gains);
    masks = goodMasks(size(camera));
    saved = {camera,profile,masks};
    result = alev4.cameraToAWG4(camera,profile,masks);
    % Independently reduced M*diag(g) coefficients are all binary fractions.
    expected = zeros(size(camera));
    expected(:,:,1) = 2*camera(:,:,1)+.25*camera(:,:,2)-camera(:,:,3);
    expected(:,:,2) = -camera(:,:,1)+camera(:,:,2)+.5*camera(:,:,3);
    expected(:,:,3) = .5*camera(:,:,1)-.375*camera(:,:,2)+6*camera(:,:,3);
    assert(isequal(result.rgb,expected));
    assert(isequal(reshape(result.rgb(1,1,:),1,3),[-10.9375 5.75 40.90625]));
    assert(any(result.rgb(:)<0) && any(result.rgb(:)>1));
    assert(isequal(result.masks,masks));
    expected_fields = {'schema_version','stage','domain','units','channel_order','rgb','masks'};
    assert(isequal(sort(fieldnames(result)),sort(expected_fields(:))));
    assert(strcmp(result.schema_version,'1.0') && strcmp(result.stage,'camera_to_awg4') && ...
        strcmp(result.domain,'awg4_linear') && strcmp(result.units,'relative') && ...
        strcmp(result.channel_order,'RGB'));
    assert(isequal(saved,{camera,profile,masks}));
    % reference_e belongs to RAW normalization, not a second matrix-stage scale.
    other = profile; other.reference_e = 4096;
    second = alev4.cameraToAWG4(camera,other,masks);
    assert(isequal(second,result));
    fixture = struct('camera',camera,'profile',profile,'masks',masks,'expected',expected);
end

function controls = cameraControls(fixture)
    rows = reshape(fixture.camera,[],3);
    expected = reshape(fixture.expected,[],3);
    matrix = fixture.profile.mapping.matrix_camera_to_awg4;
    gains = fixture.profile.mapping.white_balance_gains;
    wrong = {bsxfun(@times,rows,gains)*matrix, ...
        bsxfun(@times,rows*matrix.',gains), ...
        bsxfun(@times,rows(:,[3 2 1]),gains)*matrix.', ...
        rows*matrix.',min(max(expected,0),1)};
    for k = 1:numel(wrong)
        assert(max(abs(wrong{k}(:)-expected(:))) > 1, ...
            'The asymmetric fixture failed to distinguish wrong camera model %d.',k);
    end
    controls = {'camera_wrong_transpose','white_balance_after_matrix', ...
        'camera_wrong_rgb_order','omitted_white_balance','output_clamping'};
end

function singularMatrices()
    camera = reshape([1 2 3 -4 -5 -6],1,2,3);
    masks = goodMasks(size(camera));
    result = alev4.cameraToAWG4(camera,fixtureProfile(eye(3),[1 1 1]),masks);
    assert(isequal(result.rgb,camera));
    singular = [1 2 3;2 4 6;0 0 0];
    assert(rank(singular)==1);
    result = alev4.cameraToAWG4(camera,fixtureProfile(singular,[1 1 1]),masks);
    assert(isequal(result.rgb(:,:,2),2*result.rgb(:,:,1)) && all(result.rgb(:,:,3)==0));
    unknown = struct('observed_usable',false(size(camera)), ...
        'reconstruction_known',false(size(camera)),'reconstruction_valid',false(size(camera)));
    zero = alev4.cameraToAWG4(camera,fixtureProfile(zeros(3),[1 1 1]),unknown);
    assert(isequal(zero.rgb,zeros(size(camera))));
    for field = fieldnames(zero.masks).'
        value = zero.masks.(field{1});
        assert(all(value(:)));
    end
end

function count = supportMasks()
    % All allowed (usable,known,valid) states, including unknown unusability.
    states = logical([0 0 0;0 1 0;1 0 0;1 1 0;1 1 1]);
    count = 5^3;
    dimensions = [5 25 3];
    camera = reshape((-187:187)/8,dimensions);
    masks = goodMasks(dimensions);
    for first = 1:5
        for second = 1:5
            for third = 1:5
                column = (second-1)*5+third;
                selections = [first second third];
                for channel = 1:3
                    state = states(selections(channel),:);
                    masks.observed_usable(first,column,channel) = state(1);
                    masks.reconstruction_known(first,column,channel) = state(2);
                    masks.reconstruction_valid(first,column,channel) = state(3);
                end
            end
        end
    end
    matrix = [1 0 0;0 -.5 2;1 1 1];
    profile = fixtureProfile(matrix,[1 1 1]);
    result = alev4.cameraToAWG4(camera,profile,masks);
    supports = {1,[2 3],[1 2 3]};
    for row = 1:dimensions(1)
        for column = 1:dimensions(2)
            for channel = 1:3
                support = supports{channel};
                usable = true; valid = true; all_known = true; invalid_seen = false;
                for input_channel = support
                    u = masks.observed_usable(row,column,input_channel);
                    k = masks.reconstruction_known(row,column,input_channel);
                    v = masks.reconstruction_valid(row,column,input_channel);
                    usable = usable && u;
                    valid = valid && v;
                    all_known = all_known && k;
                    invalid_seen = invalid_seen || (k && ~v);
                end
                assert(result.masks.observed_usable(row,column,channel)==usable);
                assert(result.masks.reconstruction_valid(row,column,channel)==valid);
                assert(result.masks.reconstruction_known(row,column,channel)==(invalid_seen || all_known));
            end
        end
    end
    clean = alev4.cameraToAWG4(camera,profile,goodMasks(dimensions));
    assert(isequal(clean.rgb,result.rgb),'Mask flags must not drop or renormalize numeric contributions.');
    assert(~any(result.masks.reconstruction_valid(:) & ...
        (~result.masks.reconstruction_known(:) | ~result.masks.observed_usable(:))));
end

function tinySupport()
    camera = reshape([1 2 3],1,1,3);
    masks = goodMasks(size(camera));
    masks.observed_usable(:,:,1) = false;
    masks.reconstruction_valid(:,:,1) = false;
    matrix = [eps(0) 0 0;0 1 0;0 0 0];
    % The matrix product rounds to zero. Its exactly nonzero coefficient
    % still carries support, including when M*diag(g) would underflow.
    result = alev4.cameraToAWG4(camera,fixtureProfile(matrix,[.5 1 1]),masks);
    assert(result.rgb(1,1,1)==0 && result.rgb(1,1,2)==2 && result.rgb(1,1,3)==0);
    assert(~result.masks.observed_usable(1,1,1) && ...
        result.masks.reconstruction_known(1,1,1) && ~result.masks.reconstruction_valid(1,1,1));
    assert(result.masks.observed_usable(1,1,3) && ...
        result.masks.reconstruction_known(1,1,3) && result.masks.reconstruction_valid(1,1,3));
    matrix(1,1) = 0;
    zero = alev4.cameraToAWG4(camera,fixtureProfile(matrix,[.5 1 1]),masks);
    assert(isequal(zero.rgb,result.rgb) && zero.masks.reconstruction_valid(1,1,1));
    matrix(1,1) = -eps(0);
    negative = alev4.cameraToAWG4(camera,fixtureProfile(matrix,[.5 1 1]),masks);
    assert(~negative.masks.reconstruction_valid(1,1,1));
end

function maximum_error = xyzAnchors()
    % Rows are published XYZ columns, because each input row is one basis.
    expected_basis = xyzBasis();
    basis = alev4.awg4ToXYZ(eye(3));
    assert(isequal(basis,expected_basis));
    input = [1 1 1;.18 .18 .18;-1 .5 2];
    expected = [ ...
        .950455927051671604 1.000000000000000035 1.089057750759878429; ...
        .17108206686930088872 .18000000000000000630 .19603039513677811722; ...
        -.4083035498740474885 .0642108717199159215 2.178115501519756858];
    actual = alev4.awg4ToXYZ(input);
    maximum_error = max(abs(actual(:)-expected(:)));
    assert(maximum_error < 3e-15);
    assert(basis(3,2)<0 && basis(1,3)==0 && basis(2,3)==0);
    d65 = [.3127/.3290 1 (1-.3127-.3290)/.3290];
    assert(max(abs(actual(1,:)-d65)) < 3e-15);
end

function maximum_error = primaryDerivedXYZ()
    % No published matrix coefficient enters this primary-coordinate solve.
    x = [.7347 .1424 .0991]; y = [.2653 .8576 -.0308];
    primaries = [x./y;ones(1,3);(1-x-y)./y];
    white = [.3127/.3290;1;(1-.3127-.3290)/.3290];
    scale = primaries\white;
    derived = primaries*diag(scale);
    actual = alev4.awg4ToXYZ(eye(3)).';
    maximum_error = max(abs(derived(:)-actual(:)));
    assert(maximum_error < 3e-15 && scale(3)<0);
end

function maximum_error = ap0Anchors()
    expected_basis = ap0Basis();
    basis = alev4.awg4ToACES(eye(3));
    assert(isequal(basis,expected_basis));
    input = [1 1 1;.18 .18 .18;-1 .5 2];
    expected = [ ...
        1.000000000000000180 .999999999999999818 .999999999999999928; ...
        .18000000000000003240 .17999999999999996724 .17999999999999998704; ...
        -.469506268538837659 .486438111434354224 2.0027811222777557255];
    actual = alev4.awg4ToACES(input);
    maximum_error = max(abs(actual(:)-expected(:)));
    assert(maximum_error < 3e-15);
    assert(basis(1,3)<0 && basis(2,3)<0 && basis(3,2)<0);
    % These exact basis/neutral anchors already include the specified CAT02.
    % An additional white adaptation cannot be hidden by a round trip.
    assert(max(abs(actual(1,:)-[1 1 1])) < 3e-15);
end

function controls = publishedControls()
    input = [-1 .5 2];
    xyz = [-.4083035498740474885 .0642108717199159215 2.178115501519756858];
    ap0 = [-.469506268538837659 .486438111434354224 2.0027811222777557255];
    assert(max(abs(input*xyzBasis().'-xyz)) > .1);
    assert(max(abs(input(:,[3 2 1])*xyzBasis()-xyz)) > .1);
    assert(max(abs(input*ap0Basis().'-ap0)) > .1);
    assert(max(abs(input(:,[3 2 1])*ap0Basis()-ap0)) > .1);
    controls = {'xyz_wrong_transpose','xyz_wrong_rgb_order', ...
        'ap0_wrong_transpose','ap0_wrong_rgb_order'};
end

function count = shapesAndTypes()
    inputs = {single([.5 -2 3;4 1 -.25]),int16([1 -2 3;4 5 -6]), ...
        sparse([1 0 -2;0 3 0]),reshape(-11:12,2,4,3), ...
        reshape(-17:18,2,3,2,3),zeros(0,3),zeros(2,0,3),[1 2 3]};
    calls = {@alev4.awg4ToXYZ,@alev4.awg4ToACES};
    bases = {xyzBasis(),ap0Basis()};
    count = 0;
    for transform = 1:2
        for index = 1:numel(inputs)
            input = inputs{index};
            actual = calls{transform}(input);
            expected = scalarOracle(input,bases{transform}.');
            assert(isequal(size(actual),size(input)) && isa(actual,'double') && ~issparse(actual));
            assert(isequal(actual,expected));
            count = count+1;
        end
    end
    for input = {reshape(single(-5:6),2,2,3),reshape(int16(-5:6),2,2,3),zeros(0,2,3)}
        camera = input{1};
        result = alev4.cameraToAWG4(camera,fixtureProfile(eye(3),[1 1 1]),goodMasks(size(camera)));
        assert(isequal(result.rgb,double(camera)) && isa(result.rgb,'double') && ~issparse(result.rgb));
        assert(isequal(size(result.rgb),size(camera)));
        count = count+1;
    end
end

function count = invalidInputs()
    count = 0;
    invalid = {[],[1;2;3],zeros(2,2),zeros(2,3,2),true(1,3), ...
        'RGB',{1,2,3},struct(),[1 Inf 3],[NaN 2 3],[1 -Inf 3],complex([1 2 3],[0 1 0])};
    for call = {@alev4.awg4ToXYZ,@alev4.awg4ToACES}
        for value = invalid
            reject(@()call{1}(value{1}),'ALEV4:InvalidColorInput'); count = count+1;
        end
    end
    reject(@()alev4.awg4ToXYZ(),'ALEV4:InvalidColorInput');
    reject(@()alev4.awg4ToACES(),'ALEV4:InvalidColorInput');
    count = count+2;
    camera = reshape([1 2 3],1,1,3);
    profile = fixtureProfile(eye(3),[1 1 1]); masks = goodMasks(size(camera));
    invalid_camera = {[1 2 3],zeros(2,2),zeros(2,2,4),true(size(camera)), ...
        complex(camera,ones(size(camera))),reshape([1 Inf 3],1,1,3), ...
        reshape([1 NaN 3],1,1,3),{1,2,3}};
    for value = invalid_camera
        reject(@()alev4.cameraToAWG4(value{1},profile,masks),'ALEV4:InvalidColorInput'); count = count+1;
    end
    reject(@()alev4.cameraToAWG4(camera,profile),'ALEV4:InvalidColorInput'); count = count+1;
    invalid_masks = {[],repmat(masks,1,2),rmfield(masks,'observed_usable')};
    extra = masks; extra.extra = true; invalid_masks{end+1} = extra;
    bad = masks; bad.observed_usable = double(bad.observed_usable); invalid_masks{end+1} = bad;
    bad = masks; bad.reconstruction_known = true(1,3); invalid_masks{end+1} = bad;
    bad = masks; bad.reconstruction_valid = true(1,2,3); invalid_masks{end+1} = bad;
    bad = masks; bad.reconstruction_known(1,1,2) = false; invalid_masks{end+1} = bad;
    bad = masks; bad.observed_usable(1,1,3) = false; invalid_masks{end+1} = bad;
    for value = invalid_masks
        reject(@()alev4.cameraToAWG4(camera,profile,value{1}),'ALEV4:InvalidColorMasks'); count = count+1;
    end
    no_mapping = alev4.createColorProfile(struct('reference_e',1));
    bad_order = profile; bad_order.mapping.channel_order = 'BGR';
    bad_convention = profile; bad_convention.mapping.matrix_convention = 'row_vector';
    no_gains = profile; no_gains.mapping = rmfield(no_gains.mapping,'white_balance_gains');
    no_reference = rmfield(profile,'reference_e');
    bad_gain = profile; bad_gain.mapping.white_balance_gains(2) = 0;
    bad_matrix = profile; bad_matrix.mapping.matrix_camera_to_awg4(2,3) = NaN;
    for value = {no_mapping,bad_order,bad_convention,no_gains,no_reference,bad_gain,bad_matrix}
        reject(@()alev4.cameraToAWG4(camera,value{1},masks),'ALEV4:InvalidColorProfile'); count = count+1;
    end
end

function count = numericBoundaries()
    count = 0;
    masks = goodMasks([1 1 3]);
    camera = reshape([realmax 0 0],1,1,3);
    reject(@()alev4.cameraToAWG4(camera,fixtureProfile(eye(3),[2 1 1]),masks), ...
        'ALEV4:ColorOverflow'); count = count+1;
    % The explicit white-balance stage is still evaluated for a zero matrix.
    reject(@()alev4.cameraToAWG4(camera,fixtureProfile(zeros(3),[2 1 1]),masks), ...
        'ALEV4:ColorOverflow'); count = count+1;
    for input = [eps(0) -eps(0)]
        camera = reshape([input 0 0],1,1,3);
        reject(@()alev4.cameraToAWG4(camera,fixtureProfile(eye(3),[.5 1 1]),masks), ...
            'ALEV4:ColorUnderflow'); count = count+1;
    end
    camera = reshape([realmin 0 0],1,1,3);
    small = alev4.cameraToAWG4(camera,fixtureProfile(eye(3),[.5 1 1]),masks);
    assert(small.rgb(1,1,1)==realmin/2 && small.rgb(1,1,1)>0);
    camera = reshape([1 0 0],1,1,3);
    smallest = alev4.cameraToAWG4(camera,fixtureProfile(eye(3),[eps(0) 1 1]),masks);
    assert(smallest.rgb(1,1,1)==eps(0));
    camera = reshape([.5 0 0],1,1,3);
    reject(@()alev4.cameraToAWG4(camera,fixtureProfile(zeros(3),[eps(0) 1 1]),masks), ...
        'ALEV4:ColorUnderflow'); count = count+1;
    camera = reshape([2 0 0],1,1,3);
    reject(@()alev4.cameraToAWG4(camera,fixtureProfile(diag([realmax 1 1]),[1 1 1]),masks), ...
        'ALEV4:ColorOverflow'); count = count+1;
    camera = reshape([realmax realmax realmax],1,1,3);
    % The exact result of the first row is realmax, but the represented
    % first two contributions overflow before the final cancellation.
    reject(@()alev4.cameraToAWG4(camera,fixtureProfile([1 1 -1;0 0 0;0 0 0],[1 1 1]),masks), ...
        'ALEV4:ColorOverflow'); count = count+1;
    cancelled = alev4.cameraToAWG4(camera,fixtureProfile([1 -1 0;0 0 0;0 0 0],[1 1 1]),masks);
    assert(isequal(cancelled.rgb,zeros(size(camera))));
    for call = {@alev4.awg4ToXYZ,@alev4.awg4ToACES}
        reject(@()call{1}([realmax realmax realmax]),'ALEV4:ColorOverflow'); count = count+1;
        reject(@()call{1}([-realmax -realmax -realmax]),'ALEV4:ColorOverflow'); count = count+1;
        finite = call{1}([realmax/4 -realmax/4 realmax/4]);
        assert(all(isfinite(finite)));
    end
end

function count = allocationPreflight()
    large = sparse([],[],[],3333334,3);
    description = whos('large');
    assert(numel(large)==10000002 && description.bytes<1e6);
    camera = reshape([1 2 3],1,1,3);
    profile = fixtureProfile(eye(3),[1 1 1]); masks = goodMasks(size(camera));
    masks.reconstruction_known = sparse(false(0));
    masks.reconstruction_known(10000001,1) = false;
    withAllocationSentinel(@()rejectLarge(large,camera,profile,masks));
    count = 3;
end

function rejectLarge(large,camera,profile,masks)
    reject(@()alev4.awg4ToXYZ(large),'ALEV4:ColorSize');
    reject(@()alev4.awg4ToACES(large),'ALEV4:ColorSize');
    reject(@()alev4.cameraToAWG4(camera,profile,masks),'ALEV4:ColorSize');
end

function rngIsolation()
    rng(508008,'twister');
    camera = reshape(randn(18,1),2,3,3);
    profile = fixtureProfile([1 .2 -.3;0 .7 .2;-.1 0 1],[2 .5 1.5]);
    masks = goodMasks(size(camera));
    saved = {camera,profile,masks}; before = rng;
    first = alev4.cameraToAWG4(camera,profile,masks);
    xyz = alev4.awg4ToXYZ(first.rgb);
    ap0 = alev4.awg4ToACES(first.rgb);
    assert(isequal(before,rng) && isequal(saved,{camera,profile,masks}));
    assert(isequal(first,alev4.cameraToAWG4(camera,profile,masks)));
    assert(isequal(xyz,alev4.awg4ToXYZ(first.rgb)) && isequal(ap0,alev4.awg4ToACES(first.rgb)));
    bad = masks; bad.reconstruction_known(:) = false;
    reject(@()alev4.cameraToAWG4(camera,profile,bad),'ALEV4:InvalidColorMasks');
    reject(@()alev4.awg4ToXYZ([1 NaN 2]),'ALEV4:InvalidColorInput');
    reject(@()alev4.awg4ToACES([0 realmax 0]),'ALEV4:ColorOverflow');
    assert(isequal(before,rng));
end

function profile = fixtureProfile(matrix,gains)
    mapping = struct('matrix_camera_to_awg4',matrix,'white_balance_gains',gains, ...
        'input_domain','camera_rgb_linear','output_domain','awg4_linear', ...
        'channel_order','RGB','matrix_convention','column_vector', ...
        'illuminant_assumption','Synthetic fixture illuminant; no measured calibration', ...
        'reference_white_assumption','Synthetic fixture reference white', ...
        'source_ids',{{'a008:synthetic-test-fixture'}},'parameter_classification','assumed');
    profile = alev4.createColorProfile(struct('reference_e',16,'mapping',mapping));
end

function masks = goodMasks(dimensions)
    masks = struct('observed_usable',true(dimensions), ...
        'reconstruction_known',true(dimensions),'reconstruction_valid',true(dimensions));
end

function basis = xyzBasis()
    basis = [ ...
        .704858320407232064 .254524176404027025 0; ...
        .129760295170463003 .781477732712002049 0; ...
        .115837311473976537 -.036001909116029039 1.089057750759878429];
end

function basis = ap0Basis()
    basis = [ ...
        .750957362824734131 .000821837079380207 -.000499952143533471; ...
        .144422786709757084 1.007397584885003194 -.000854177231436971; ...
        .104619850465508965 -.008219421964383583 1.001354129374970370];
end

function output = scalarOracle(input,matrix)
    dimensions = size(input); rows = reshape(full(double(input)),[],3);
    expected = zeros(size(rows));
    for pixel = 1:size(rows,1)
        for channel = 1:3
            value = 0;
            for contributor = 1:3
                value = value+matrix(channel,contributor)*rows(pixel,contributor);
            end
            expected(pixel,channel) = value;
        end
    end
    output = reshape(expected,dimensions);
end

function withAllocationSentinel(action)
    root = tempname(); mkdir(root); old_path = path; old_warning = warning;
    cleanup = onCleanup(@()removeSentinel(root,old_path,old_warning)); %#ok<NASGU>
    for name = {'full','isfinite'}
        destination = fullfile(root,[name{1} '.m']);
        code = sprintf(['function value=%s(input)\n' ...
            'if issparse(input) && numel(input)>100000\n' ...
            'error(''ALEV4Test:DenseAllocationReached'',''Sparse expansion or scan reached.'');\nend\n' ...
            'value=builtin(''%s'',input);\nend\n'],name{1},name{1});
        fid = fopen(destination,'wb'); assert(fid>=0);
        fwrite(fid,code,'char'); assert(fclose(fid)==0);
    end
    warning('off','Octave:shadowed-function'); warning('off','MATLAB:dispatcher:nameConflict');
    addpath(root,'-begin'); rehash; clear('full','isfinite');
    probe = sparse([],[],[],200000,1);
    reject(@()full(probe),'ALEV4Test:DenseAllocationReached');
    reject(@()isfinite(probe),'ALEV4Test:DenseAllocationReached');
    action();
end

function removeSentinel(root,old_path,old_warning)
    path(old_path); clear('full','isfinite'); rehash; warning(old_warning);
    if isfolder(root), rmdir(root,'s'); end
end

function reject(action,identifier)
    before = rng; caught = false;
    try
        action();
    catch err
        caught = true;
        assert(strcmp(err.identifier,identifier),'Expected %s, received %s: %s', ...
            identifier,err.identifier,err.message);
    end
    assert(caught,'Expected rejection %s.',identifier);
    assert(isequal(before,rng),'A rejected matrix call changed the caller RNG.');
end
