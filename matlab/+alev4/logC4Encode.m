function encoded = logC4Encode(linear)
%LOGC4ENCODE Apply the signed ARRI LogC4 Section 4 component curve.
%   The 2025-01-23 specification defines relative scene-linear components,
%   not sensor electrons or a camera calibration. No clamp, EI adjustment,
%   white balance or color-domain conversion is performed here.
%
%   Real finite numeric arrays, including empty and sparse arrays, become
%   dense doubles with their original shape. At most 10 million represented
%   values are accepted; this bound is checked before numeric conversion.
%   The selected branch's intermediates and output must all remain finite.
%   Direct binary64 evaluation therefore does not support every finite real
%   input: the negative result can overflow near -2.04e307, and a*linear can
%   overflow near +8.05e304. Those estimates are not inclusive endpoints;
%   acceptance is determined by the actual represented operations below.
%   Tiny differences may round away, including at the branch join.
%
%   Sources: docs/PHASE5_SOURCES.md, S5-01/S5-03, Section 4 Eqs. 2-4.
    if nargin ~= 1 || ~isnumeric(linear) || ~isreal(linear)
        error('ALEV4:InvalidLogC4Input', 'LogC4 input must be a real numeric array.');
    end
    if numel(linear) > 1e7
        error('ALEV4:ColorSize', 'A standalone color transform is limited to 10 million values.');
    end
    linear = full(double(linear));
    if any(~isfinite(linear(:)))
        error('ALEV4:InvalidLogC4Input', 'LogC4 input must contain only finite values.');
    end

    a = (2^18 - 16) / 117.45;
    b = (1023 - 95) / 1023;
    c = 95 / 1023;
    s = 7 * log(2) * 2^(7 - 14*c/b) / (a*b);
    t = (2^(6 - 14*c/b) - 64) / a;

    encoded = zeros(size(linear));
    below = linear < t;
    difference = linear(below) - t;
    requireFinite(difference);
    encoded(below) = difference ./ s;

    % Evaluate only the selected branch: valid negative values below t can
    % be outside the logarithm's domain, and must not enter it eagerly.
    scaled = a .* linear(~below);
    requireFinite(scaled);
    argument = scaled + 64;
    requireFinite(argument);
    if any(argument(:) <= 0)
        error('ALEV4:LogC4Overflow', 'The represented LogC4 logarithm argument is unsupported.');
    end
    encoded(~below) = (log2(argument) - 6) .* b ./ 14 + c;
    requireFinite(encoded);
end

function requireFinite(value)
    if any(~isfinite(value(:)))
        error('ALEV4:LogC4Overflow', ...
            'LogC4 encoding exceeded the finite range of its direct binary64 operations.');
    end
end
