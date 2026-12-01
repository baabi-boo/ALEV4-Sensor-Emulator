function linear = logC4Decode(encoded)
%LOGC4DECODE Invert the signed ARRI LogC4 Section 4 component curve.
%   The 2025-01-23 specification defines relative scene-linear components,
%   not sensor electrons or a camera calibration. No clamp, EI adjustment,
%   white balance or color-domain conversion is performed here.
%
%   Real finite numeric arrays, including empty and sparse arrays, become
%   dense doubles with their original shape. At most 10 million represented
%   values are accepted; this bound is checked before numeric conversion.
%   The selected branch's intermediates and output must all remain finite.
%   Direct binary64 exponentiation can overflow near encoded=66.0546 even
%   when the mathematical result after division by a would be finite. That
%   estimate is not an inclusive endpoint; the actual operations determine
%   support. All finite negative encoded values have finite direct results.
%   Rounding can merge distinct inputs, especially around zero and black.
%
%   Sources: docs/PHASE5_SOURCES.md, S5-01/S5-03, Section 4 Eqs. 2-4.
    if nargin ~= 1 || ~isnumeric(encoded) || ~isreal(encoded)
        error('ALEV4:InvalidLogC4Input', 'LogC4 input must be a real numeric array.');
    end
    if numel(encoded) > 1e7
        error('ALEV4:ColorSize', 'A standalone color transform is limited to 10 million values.');
    end
    encoded = full(double(encoded));
    if any(~isfinite(encoded(:)))
        error('ALEV4:InvalidLogC4Input', 'LogC4 input must contain only finite values.');
    end

    a = (2^18 - 16) / 117.45;
    b = (1023 - 95) / 1023;
    c = 95 / 1023;
    s = 7 * log(2) * 2^(7 - 14*c/b) / (a*b);
    t = (2^(6 - 14*c/b) - 64) / a;

    linear = zeros(size(encoded));
    below = encoded < 0;
    scaled = encoded(below) .* s;
    requireFinite(scaled);
    linear(below) = scaled + t;

    % Check each potentially overflowing stage before feeding the next.
    % In particular, do not accept an overflowing power merely because the
    % real-arithmetic final value would be reduced by division by a.
    shifted = encoded(~below) - c;
    requireFinite(shifted);
    scaled = 14 .* shifted;
    requireFinite(scaled);
    exponent = scaled ./ b;
    requireFinite(exponent);
    exponent = exponent + 6;
    requireFinite(exponent);
    power = 2 .^ exponent;
    requireFinite(power);
    numerator = power - 64;
    requireFinite(numerator);
    linear(~below) = numerator ./ a;
    requireFinite(linear);
end

function requireFinite(value)
    if any(~isfinite(value(:)))
        error('ALEV4:LogC4Overflow', ...
            'LogC4 decoding exceeded the finite range of its direct binary64 operations.');
    end
end
