function aces = awg4ToACES(rgb)
%AWG4TOACES Convert linear AWG4 RGB to ACES AP0 with published adaptation.
%   Real finite numeric arrays must have a last dimension of three. Nx3,
%   HxWx3 and higher-dimensional arrays retain their shape and become dense
%   binary64. At most 10 million represented values are accepted before
%   conversion or allocation. Signed/out-of-gamut values are not clipped.
%
%   The full published ARRI matrix uses column RGB vectors and already
%   includes the CAT02 adaptation from D65 to the ACES white point. Applying
%   another adaptation would change the specified transform. This helper
%   supplies neither camera calibration nor inferred white balance.
%   Sources: PHASE5_SOURCES.md S5-02, 2025-01-23 specification, Eq. 6a.
    if nargin ~= 1
        error('ALEV4:InvalidColorInput','Exactly one linear AWG4 RGB array is required.');
    end
    matrix = [ ...
         0.750957362824734131  0.144422786709757084  0.104619850465508965; ...
         0.000821837079380207  1.007397584885003194 -0.008219421964383583; ...
        -0.000499952143533471 -0.000854177231436971  1.001354129374970370];
    aces = applyMatrix(rgb,matrix);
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
