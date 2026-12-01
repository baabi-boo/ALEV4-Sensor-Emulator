function xyz = awg4ToXYZ(rgb)
%AWG4TOXYZ Convert linear AWG4 RGB to CIE XYZ referenced to D65.
%   Real finite numeric arrays must have a last dimension of three. Nx3,
%   HxWx3 and higher-dimensional arrays retain their shape and become dense
%   binary64. At most 10 million represented values are accepted before
%   conversion or allocation. Signed/out-of-gamut values are not clipped.
%
%   The full published ARRI matrix uses column RGB vectors. It contains no
%   camera calibration or white balance and leaves the white point at D65.
%   Sources: PHASE5_SOURCES.md S5-02, 2025-01-23 specification, Eq. 5a.
    if nargin ~= 1
        error('ALEV4:InvalidColorInput','Exactly one linear AWG4 RGB array is required.');
    end
    matrix = [ ...
        0.704858320407232064 0.129760295170463003  0.115837311473976537; ...
        0.254524176404027025 0.781477732712002049 -0.036001909116029039; ...
        0.000000000000000000 0.000000000000000000  1.089057750759878429];
    xyz = applyMatrix(rgb,matrix);
end

function output = applyMatrix(input,matrix)
    dimensions = size(input);
    if ~isnumeric(input) || ~isreal(input) || dimensions(end) ~= 3
        error('ALEV4:InvalidColorInput', ...
            'Linear RGB must be a real numeric array with a last dimension of three.');
    end
    if numel(input) > 1e7
        error('ALEV4:ColorSize', ...
            'Each standalone color input and output is limited to 10 million values.');
    end
    input = full(double(input));
    if any(~isfinite(input(:)))
        error('ALEV4:InvalidColorInput','Linear RGB values must be finite.');
    end
    rows = reshape(input,[],3);
    transformed = zeros(size(rows));
    for output_channel = 1:3
        for input_channel = 1:3
            coefficient = matrix(output_channel,input_channel);
            if coefficient == 0, continue; end
            term = rows(:,input_channel).*coefficient;
            if any(~isfinite(term))
                error('ALEV4:ColorOverflow','A color-matrix product is nonfinite.');
            end
            transformed(:,output_channel) = transformed(:,output_channel)+term;
            if any(~isfinite(transformed(:,output_channel)))
                error('ALEV4:ColorOverflow','A color-matrix partial sum is nonfinite.');
            end
        end
    end
    output = reshape(transformed,dimensions);
end
