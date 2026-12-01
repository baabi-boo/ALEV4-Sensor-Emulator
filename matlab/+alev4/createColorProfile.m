function profile = createColorProfile(overrides)
%CREATECOLORPROFILE Validate an explicit synthetic RAW development profile.
%   PROFILE = alev4.createColorProfile(OVERRIDES) requires a positive finite
%   reference_e: electrons per relative camera-linear unit. No sensor gain,
%   full-well, exposure, EI, or image statistic supplies that reference.
%   Other top-level fields have fixed version 1.0 defaults; unknown fields
%   reject. Passing a complete PROFILE revalidates the same contract.
%
%   mapping is [] unless a complete explicit camera-RGB-to-AWG4 descriptor
%   is supplied. Its operation is M * diag(white_balance_gains) * x for RGB
%   column vectors. No matrix, white balance, illuminant, reference white,
%   or calibration is inferred. Forward matrices may be singular or zero.
%   Both profile and mapping are classified as assumed synthetic settings.
%
%   Numeric inputs become dense binary64 after their exact shapes are
%   checked. Text is retained verbatim, with bounded lengths and no NULs.
%   This constructor consumes no random samples and does not mutate inputs.

    if nargin ~= 1
        error('ALEV4:ColorProfileArguments', ...
            'One color-profile overrides struct with explicit reference_e is required.');
    end
    requireStruct(overrides, 'Color-profile overrides');
    profile = struct('schema_version', '1.0', 'reference_e', [], ...
        'mapping', [], 'demosaic_method', 'bilinear', ...
        'boundary_policy', 'reflect_about_sample_centers', ...
        'parameter_classification', 'assumed');
    names = fieldnames(overrides);
    for k = 1:numel(names)
        name = names{k};
        if ~isfield(profile, name)
            error('ALEV4:UnknownColorProfileField', ...
                'Unknown color-profile field: %s.', name);
        end
        profile.(name) = overrides.(name);
    end
    if ~isfield(overrides, 'reference_e')
        error('ALEV4:InvalidColorProfile', ...
            'reference_e must be explicitly supplied in electrons per relative unit.');
    end

    requireToken(profile.schema_version, '1.0', 'schema_version');
    requireToken(profile.demosaic_method, 'bilinear', 'demosaic_method');
    requireToken(profile.boundary_policy, 'reflect_about_sample_centers', ...
        'boundary_policy');
    requireToken(profile.parameter_classification, 'assumed', ...
        'parameter_classification');
    requireNumericShape(profile.reference_e, [1 1], 'reference_e');

    if isnumeric(profile.mapping) && isreal(profile.mapping) && ...
            isequal(size(profile.mapping), [0 0])
        profile.mapping = [];
    else
        profile.mapping = validateMapping(profile.mapping);
    end
    profile.reference_e = denseFinite(profile.reference_e, 'reference_e');
    if profile.reference_e <= 0
        error('ALEV4:InvalidColorProfile', 'reference_e must be positive.');
    end
end

function mapping = validateMapping(value)
    requireStruct(value, 'mapping');
    required = {'matrix_camera_to_awg4', 'white_balance_gains', ...
        'input_domain', 'output_domain', 'channel_order', 'matrix_convention', ...
        'illuminant_assumption', 'reference_white_assumption', 'source_ids', ...
        'parameter_classification'};
    names = fieldnames(value);
    for k = 1:numel(names)
        if ~any(strcmp(names{k}, required))
            error('ALEV4:UnknownColorProfileField', ...
                'Unknown color-profile field: mapping.%s.', names{k});
        end
    end
    for k = 1:numel(required)
        if ~isfield(value, required{k})
            error('ALEV4:InvalidColorProfile', ...
                'A nonempty mapping requires explicit mapping.%s.', required{k});
        end
    end

    % Validate both represented sizes before either sparse input can expand.
    % The complete valid mapping has exactly twelve numeric values.
    requireNumericShape(value.matrix_camera_to_awg4, [3 3], ...
        'mapping.matrix_camera_to_awg4');
    requireNumericShape(value.white_balance_gains, [1 3], ...
        'mapping.white_balance_gains');
    requireToken(value.input_domain, 'camera_rgb_linear', 'mapping.input_domain');
    requireToken(value.output_domain, 'awg4_linear', 'mapping.output_domain');
    requireToken(value.channel_order, 'RGB', 'mapping.channel_order');
    requireToken(value.matrix_convention, 'column_vector', 'mapping.matrix_convention');
    requireToken(value.parameter_classification, 'assumed', ...
        'mapping.parameter_classification');
    requireText(value.illuminant_assumption, 1024, 'mapping.illuminant_assumption');
    requireText(value.reference_white_assumption, 1024, 'mapping.reference_white_assumption');

    sources = value.source_ids;
    if ~iscell(sources) || ~isrow(sources) || isempty(sources) || numel(sources) > 32
        error('ALEV4:InvalidColorProfile', ...
            'mapping.source_ids must be a nonempty cell row of at most 32 source IDs.');
    end
    for k = 1:numel(sources)
        requireText(sources{k}, 128, 'mapping.source_ids entry');
    end
    if numel(unique(sources)) ~= numel(sources)
        error('ALEV4:InvalidColorProfile', 'mapping.source_ids must be unique.');
    end

    matrix = denseFinite(value.matrix_camera_to_awg4, 'mapping.matrix_camera_to_awg4');
    gains = denseFinite(value.white_balance_gains, 'mapping.white_balance_gains');
    if any(gains <= 0)
        error('ALEV4:InvalidColorProfile', 'mapping.white_balance_gains must be positive.');
    end
    mapping = struct('matrix_camera_to_awg4', matrix, 'white_balance_gains', gains, ...
        'input_domain', value.input_domain, 'output_domain', value.output_domain, ...
        'channel_order', value.channel_order, 'matrix_convention', value.matrix_convention, ...
        'illuminant_assumption', value.illuminant_assumption, ...
        'reference_white_assumption', value.reference_white_assumption, ...
        'source_ids', {sources}, 'parameter_classification', value.parameter_classification);
end

function requireStruct(value, name)
    if ~isstruct(value) || ~isscalar(value)
        error('ALEV4:InvalidColorProfile', '%s must be a scalar struct.', name);
    end
end

function requireNumericShape(value, shape, name)
    if ~isnumeric(value) || ~isreal(value) || ~isequal(size(value), shape)
        error('ALEV4:InvalidColorProfile', ...
            '%s must be a real numeric array of exactly %d by %d values.', ...
            name, shape(1), shape(2));
    end
end

function value = denseFinite(value, name)
    % Every call follows an exact shape check: at most nine values expand.
    value = full(double(value));
    if any(~isfinite(value(:)))
        error('ALEV4:InvalidColorProfile', '%s must contain only finite values.', name);
    end
end

function requireToken(value, token, name)
    if ~ischar(value) || ~isrow(value) || ~strcmp(value, token)
        error('ALEV4:InvalidColorProfile', ...
            '%s must be the character row vector ''%s''.', name, token);
    end
end

function requireText(value, limit, name)
    if ~ischar(value) || ~isrow(value) || isempty(value) || ...
            numel(value) > limit || any(value == char(0))
        error('ALEV4:InvalidColorProfile', ...
            '%s must be a nonempty character row of at most %d characters without NULs.', ...
            name, limit);
    end
end
