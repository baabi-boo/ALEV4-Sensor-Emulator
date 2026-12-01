function result = demosaicBayerLinear(mosaic, descriptor)
%DEMOSAICBAYERLINEAR Fixed-support bilinear Bayer interpolation in linear RGB.
%   DESCRIPTOR has exactly cfa_pattern, observed_usable,
%   reconstruction_known, and reconstruction_valid. Masks must be logical
%   arrays with the mosaic's exact size. An unknown reconstruction has a
%   false validity bit; a valid reconstruction must also be usable.
%
%   The first CFA character is (1,1), followed by (1,2), (2,1), (2,2).
%   Reflection is about the edge sample centres: 0 -> 2, N+1 -> N-1.
%   Repeated reflected contributors keep their fixed weights. No samples
%   are omitted because of their masks, and signed values are not clipped.
%   Both input dimensions must be at least two. The numeric input and RGB
%   output each contain at most 10 million values, checked before expansion.
    if nargin ~= 2
        error('ALEV4:InvalidDemosaicInput', ...
            'A Bayer mosaic and an explicit descriptor are required.');
    end
    if ~isnumeric(mosaic) || ~isreal(mosaic) || ~ismatrix(mosaic) || ...
            size(mosaic,1) < 2 || size(mosaic,2) < 2
        error('ALEV4:InvalidDemosaicInput', ...
            'mosaic must be a real numeric matrix with at least two rows and columns.');
    end
    maximum_values = 1e7;
    sample_count = numel(mosaic);
    if sample_count > maximum_values || sample_count > floor(maximum_values/3)
        error('ALEV4:DemosaicSize', ...
            'The input mosaic and RGB output may each contain at most 10 million values.');
    end
    required = {'cfa_pattern','observed_usable', ...
        'reconstruction_known','reconstruction_valid'};
    if ~isstruct(descriptor) || ~isscalar(descriptor) || ...
            numel(fieldnames(descriptor)) ~= numel(required) || ...
            ~all(isfield(descriptor,required))
        error('ALEV4:InvalidDemosaicDescriptor', ...
            'descriptor must contain exactly the CFA pattern and three required masks.');
    end
    pattern = descriptor.cfa_pattern;
    if ~ischar(pattern) || ~isrow(pattern) || ...
            ~any(strcmp(upper(pattern),{'RGGB','GRBG','GBRG','BGGR'}))
        error('ALEV4:InvalidDemosaicDescriptor', ...
            'cfa_pattern must be RGGB, GRBG, GBRG, or BGGR.');
    end
    dimensions = size(mosaic);
    mask_names = required(2:4);
    for k = 1:numel(mask_names)
        value = descriptor.(mask_names{k});
        if ~islogical(value) || ~isequal(size(value),dimensions)
            error('ALEV4:InvalidDemosaicMask', ...
                '%s must be a logical array with the exact mosaic shape.',mask_names{k});
        end
    end

    % Shape and represented-value limits above precede all densification.
    mosaic = full(double(mosaic));
    if any(~isfinite(mosaic(:)))
        error('ALEV4:InvalidDemosaicInput','mosaic values must be finite.');
    end
    usable = full(descriptor.observed_usable);
    known = full(descriptor.reconstruction_known);
    valid = full(descriptor.reconstruction_valid);
    if any(valid(:) & (~known(:) | ~usable(:)))
        error('ALEV4:InvalidDemosaicMask', ...
            'A valid reconstruction must be known and observed usable.');
    end

    height = dimensions(1); width = dimensions(2);
    tile = reshape(upper(pattern),2,2).';
    colors = 'RGB';
    rgb = zeros(height,width,3);
    output_usable = false(height,width,3);
    output_known = false(height,width,3);
    output_valid = false(height,width,3);
    for first_row = 1:2
        rows = first_row:2:height;
        for first_column = 1:2
            columns = first_column:2:width;
            own_color = tile(first_row,first_column);
            for channel = 1:3
                if colors(channel) == own_color
                    % Direct assignment also preserves subnormals and -0.
                    rgb(rows,columns,channel) = mosaic(rows,columns);
                    output_usable(rows,columns,channel) = usable(rows,columns);
                    output_known(rows,columns,channel) = known(rows,columns);
                    output_valid(rows,columns,channel) = valid(rows,columns);
                    continue;
                elseif own_color == 'G'
                    if tile(first_row,3-first_column) == colors(channel)
                        offsets = [0 -1;0 1];
                    else
                        offsets = [-1 0;1 0];
                    end
                elseif colors(channel) == 'G'
                    offsets = [-1 0;1 0;0 -1;0 1];
                else
                    offsets = [-1 -1;-1 1;1 -1;1 1];
                end
                [values,u,k,v] = interpolateSupport(mosaic,usable,known,valid, ...
                    rows,columns,offsets,height,width);
                rgb(rows,columns,channel) = values;
                output_usable(rows,columns,channel) = u;
                output_known(rows,columns,channel) = k;
                output_valid(rows,columns,channel) = v;
            end
        end
    end
    if any(~isfinite(rgb(:)))
        error('ALEV4:DemosaicOverflow','Bilinear interpolation produced a nonfinite value.');
    end
    masks = struct('observed_usable',output_usable, ...
        'reconstruction_known',output_known,'reconstruction_valid',output_valid);
    result = struct('schema_version','1.0','stage','demosaic', ...
        'domain','camera_rgb_linear','units','relative','channel_order','RGB', ...
        'method','bilinear','boundary_policy','reflect_about_sample_centers', ...
        'support_radius_pixels',1,'rgb',rgb,'masks',masks);
end

function [values,usable,known,valid] = interpolateSupport(input,input_usable, ...
        input_known,input_valid,rows,columns,offsets,height,width)
    block_size = [numel(rows) numel(columns)];
    values = zeros(block_size);
    usable = true(block_size); valid = true(block_size);
    all_known = true(block_size); any_known_invalid = false(block_size);
    weight = 1/size(offsets,1);
    for contributor = 1:size(offsets,1)
        reflected_rows = rows+offsets(contributor,1);
        reflected_columns = columns+offsets(contributor,2);
        reflected_rows(reflected_rows == 0) = 2;
        reflected_rows(reflected_rows == height+1) = height-1;
        reflected_columns(reflected_columns == 0) = 2;
        reflected_columns(reflected_columns == width+1) = width-1;
        % Weight before addition prevents an overflowing unweighted sum of
        % finite samples. The two/four contributor weights are exact powers
        % of two. Interpolation cancellation/underflow is permitted.
        values = values+input(reflected_rows,reflected_columns)*weight;
        contributor_known = input_known(reflected_rows,reflected_columns);
        contributor_valid = input_valid(reflected_rows,reflected_columns);
        usable = usable & input_usable(reflected_rows,reflected_columns);
        valid = valid & contributor_valid;
        all_known = all_known & contributor_known;
        any_known_invalid = any_known_invalid | ...
            (contributor_known & ~contributor_valid);
    end
    known = any_known_invalid | all_known;
end
