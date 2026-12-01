function result = cameraToAWG4(camera_rgb, profile, masks)
%CAMERATOAWG4 Apply an explicit assumed camera-RGB-to-AWG4 mapping.
%   RESULT = alev4.cameraToAWG4(CAMERA_RGB, PROFILE, MASKS) requires a
%   nonempty mapping in a valid color profile. CAMERA_RGB and each of the
%   three logical masks have exactly the same H-by-W-by-3 shape. The masks
%   are observed_usable, reconstruction_known, and reconstruction_valid;
%   valid reconstruction implies both known reconstruction and usability.
%
%   The operation is M * diag(white_balance_gains) * x for column RGB
%   vectors: white balance occurs before the matrix. Signed/out-of-gamut
%   values are retained. No calibration, illuminant, white balance, or
%   identity mapping is inferred. Forward singular matrices are supported.
%
%   Mask support comprises precisely the nonzero coefficients of each
%   matrix row. An all-zero row produces a known, usable, valid zero.
%   White-balance overflow and nonzero-to-zero underflow reject; matrix
%   cancellation and matrix-product underflow are permitted. Each input
%   and output array is limited to 10 million represented values before
%   conversion or allocation. This function consumes no random samples.
    if nargin ~= 3
        error('ALEV4:InvalidColorInput', ...
            'Camera RGB, an explicit color profile, and three masks are required.');
    end
    if ~isnumeric(camera_rgb) || ~isreal(camera_rgb) || ...
            ndims(camera_rgb) ~= 3 || size(camera_rgb,3) ~= 3
        error('ALEV4:InvalidColorInput', ...
            'Camera RGB must be a real numeric H-by-W-by-3 array.');
    end
    dimensions = size(camera_rgb);
    if numel(camera_rgb) > 1e7
        error('ALEV4:ColorSize', ...
            'Each standalone color input and output is limited to 10 million values.');
    end
    required = {'observed_usable','reconstruction_known','reconstruction_valid'};
    if ~isstruct(masks) || ~isscalar(masks) || ...
            numel(fieldnames(masks)) ~= numel(required) || ...
            ~all(isfield(masks,required))
        error('ALEV4:InvalidColorMasks', ...
            'Color masks must contain exactly the three required mask fields.');
    end
    % Check every represented mask shape and bound before any conversion.
    for k = 1:numel(required)
        value = masks.(required{k});
        if numel(value) > 1e7
            error('ALEV4:ColorSize', ...
                'Each standalone color mask is limited to 10 million values.');
        end
        if ~islogical(value) || ~isequal(size(value),dimensions)
            error('ALEV4:InvalidColorMasks', ...
                '%s must be logical with the exact camera RGB shape.',required{k});
        end
    end
    profile = alev4.createColorProfile(profile);
    if isempty(profile.mapping)
        error('ALEV4:InvalidColorProfile', ...
            'Camera-to-AWG4 conversion requires a complete explicit mapping.');
    end

    camera_rgb = full(double(camera_rgb));
    if any(~isfinite(camera_rgb(:)))
        error('ALEV4:InvalidColorInput','Camera RGB values must be finite.');
    end
    usable = full(masks.observed_usable);
    known = full(masks.reconstruction_known);
    valid = full(masks.reconstruction_valid);
    if any(valid(:) & (~known(:) | ~usable(:)))
        error('ALEV4:InvalidColorMasks', ...
            'A valid reconstruction must be known and observed usable.');
    end

    values = reshape(camera_rgb,[],3);
    gains = profile.mapping.white_balance_gains;
    balanced = zeros(size(values));
    for channel = 1:3
        balanced(:,channel) = values(:,channel).*gains(channel);
        if any(~isfinite(balanced(:,channel)))
            error('ALEV4:ColorOverflow','White balance produced a nonfinite value.');
        end
        if any(values(:,channel) ~= 0 & balanced(:,channel) == 0)
            error('ALEV4:ColorUnderflow', ...
                'White balance erased a nonzero camera component through underflow.');
        end
    end
    matrix = profile.mapping.matrix_camera_to_awg4;
    rgb = reshape(applyMatrix(balanced,matrix),dimensions);

    output_usable = true(dimensions);
    output_known = true(dimensions);
    output_valid = true(dimensions);
    for output_channel = 1:3
        support = find(matrix(output_channel,:) ~= 0);
        all_known = true(dimensions(1:2));
        any_known_invalid = false(dimensions(1:2));
        for input_channel = support
            contributor_known = known(:,:,input_channel);
            contributor_valid = valid(:,:,input_channel);
            output_usable(:,:,output_channel) = ...
                output_usable(:,:,output_channel) & usable(:,:,input_channel);
            output_valid(:,:,output_channel) = ...
                output_valid(:,:,output_channel) & contributor_valid;
            all_known = all_known & contributor_known;
            any_known_invalid = any_known_invalid | ...
                (contributor_known & ~contributor_valid);
        end
        output_known(:,:,output_channel) = any_known_invalid | all_known;
    end
    output_masks = struct('observed_usable',output_usable, ...
        'reconstruction_known',output_known,'reconstruction_valid',output_valid);
    result = struct('schema_version','1.0','stage','camera_to_awg4', ...
        'domain','awg4_linear','units','relative','channel_order','RGB', ...
        'rgb',rgb,'masks',output_masks);
end

function output = applyMatrix(input,matrix)
    % Fixed scalar-channel order makes overflow in any product or partial
    % sum observable, even if a later cancellation would restore finiteness.
    output = zeros(size(input));
    for output_channel = 1:3
        for input_channel = 1:3
            coefficient = matrix(output_channel,input_channel);
            if coefficient == 0, continue; end
            term = input(:,input_channel).*coefficient;
            if any(~isfinite(term))
                error('ALEV4:ColorOverflow','A color-matrix product is nonfinite.');
            end
            output(:,output_channel) = output(:,output_channel)+term;
            if any(~isfinite(output(:,output_channel)))
                error('ALEV4:ColorOverflow','A color-matrix partial sum is nonfinite.');
            end
        end
    end
end
