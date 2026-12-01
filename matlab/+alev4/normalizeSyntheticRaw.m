function normalized = normalizeSyntheticRaw(result, profile, configuration)
%NORMALIZESYNTHETICRAW Reconstruct observed synthetic RAW in relative units.
%   NORMALIZED = alev4.normalizeSyntheticRaw(RESULT, PROFILE, CONFIGURATION)
%   accepts a legacy direct single/dual readout or its spatial/structured
%   envelope. A complete existing CONFIGURATION is required when RESULT has
%   none. When both are present, their validated canonical values must agree.
%   No gain, black level, CFA, exposure or reference is inferred from codes.
%
%   Only observed RAW and configuration determine electrons. The dual path
%   calls the existing mergeDualGain again; retained merges, expectations,
%   fixed maps and component draws never correct those observations. A
%   structured spatial envelope selects .readout, never .spatial_baseline.
%   PROFILE.reference_e explicitly converts electrons to relative units.
%
%   Optional full_well_saturated and paired adc_low_clipped/adc_high_clipped
%   masks are exact-shape logical diagnostics. Their presence normally means
%   all values are known. Optional physical_saturation_known and per-path
%   adc_clipping_known masks permit decoded partial-known observations. They
%   require the corresponding values, and unknown value bits must be false.
%   A true clipping bit requires its matching observed ADC rail. Missing
%   diagnostics are unknown; rail usability is derived independently.
%
%   source_kind is direct, spatial, structured, or structured_spatial;
%   source_stage is direct for a direct observation and readout otherwise.
%   Geometry remains [] when absent. Supplied geometry must retain every
%   existing schema field before its values and readout binding are validated.
%   Whole represented inputs plus 128 values/photosite are bounded before
%   sparse expansion. This pure adapter consumes no random samples.

    if nargin < 2 || nargin > 3
        error('ALEV4:RawNormalizationArguments', ...
            'An observed result, explicit color profile, and any required configuration are needed.');
    end
    supplied_configuration = nargin == 3;
    if ~supplied_configuration, configuration = []; end

    % Count the complete source, including ignored retained simulation data.
    % Repeated inputs count separately, regardless of copy-on-write storage.
    represented = alev4.colorNumericSamples({result, profile, configuration});
    [readout, retained, geometry, source_kind, source_stage, declared_mode] = ...
        selectObservation(result);
    [mode, dimensions] = observationShape(readout);
    pixels = prod(dimensions);
    if represented > 1e8 || pixels > (1e8 - represented) / 128
        error('ALEV4:ColorSize', ...
            'Color input plus its 128-value-per-photosite reservation exceeds 100 million values.');
    end
    if ~isempty(declared_mode) && ~isequal(declared_mode, mode)
        error('ALEV4:InvalidRawObservation', ...
            'The retained readout_mode conflicts with the observed RAW layout.');
    end

    % Constructors can densify spectral/configuration arrays, so they follow
    % both the whole-source count and the active-photosite reservation.
    profile = alev4.createColorProfile(profile);
    if isempty(retained) && ~supplied_configuration
        error('ALEV4:MissingRawConfiguration', ...
            'Direct observations without retained configuration require the third argument.');
    end
    if ~isempty(retained)
        retained = validateConfiguration(retained, mode);
        if supplied_configuration
            configuration = validateConfiguration(configuration, mode);
            if ~isequal(configuration, retained)
                error('ALEV4:RawConfigurationConflict', ...
                    'Supplied and retained configurations must agree after normal validation.');
            end
        else
            configuration = retained;
        end
    else
        configuration = validateConfiguration(configuration, mode);
    end
    sensor = configuration;
    if strcmp(mode, 'dual'), sensor = configuration.sensor; end
    if ~isequal(sensor.image_size, dimensions)
        error('ALEV4:InvalidRawObservation', ...
            'Observed RAW must have exactly the configured image_size.');
    end
    if ~isempty(geometry)
        if ~isequal(sort(fieldnames(geometry)), ...
                sort(fieldnames(alev4.createSensorGeometry())))
            error('ALEV4:InvalidRawObservation', ...
                'Retained geometry must contain exactly the complete existing geometry schema.');
        end
        geometry = alev4.createSensorGeometry(geometry);
        configuration = alev4.bindSensorGeometry(configuration, geometry, 'validate');
    end

    if strcmp(mode, 'single')
        raw = canonicalRaw(readout.raw_dn, dimensions, configuration.adc_bits, 'single');
        electrons = reconstructPath(raw, configuration, 'single gain');
        observed = struct('raw_dn', raw);
        single = pathMasks(readout, raw, configuration.adc_bits, dimensions, 'single');
        paths = struct('single', single);
        usable = single.usable;
    else
        high = canonicalRaw(readout.high_gain.raw_dn, dimensions, ...
            configuration.high_gain.adc_bits, 'high_gain');
        low = canonicalRaw(readout.low_gain.raw_dn, dimensions, ...
            configuration.low_gain.adc_bits, 'low_gain');
        % Preserve the existing merge exactly, while rejecting a scalar
        % gain division that silently erases a nonzero observed residual.
        reconstructPath(high, configuration.high_gain, 'high gain');
        reconstructPath(low, configuration.low_gain, 'low gain');
        merged = alev4.mergeDualGain(high, low, configuration);
        electrons = merged.electrons;
        observed = struct('high_gain', struct('raw_dn', high), ...
            'low_gain', struct('raw_dn', low));
        high_masks = pathMasks(readout.high_gain, high, ...
            configuration.high_gain.adc_bits, dimensions, 'high_gain');
        low_masks = pathMasks(readout.low_gain, low, ...
            configuration.low_gain.adc_bits, dimensions, 'low_gain');
        paths = struct('high_gain', high_masks, 'low_gain', low_masks);
        usable = high_masks.usable | low_masks.usable;
    end
    mosaic = checkedDivide(electrons, profile.reference_e, 'reference_e normalization');
    [physical_known, saturated] = physicalMasks(readout, dimensions);
    masks = struct('observed_usable', usable, ...
        'physical_saturation_known', physical_known, ...
        'physical_saturated', saturated, ...
        'reconstruction_known', (~usable) | physical_known, ...
        'reconstruction_valid', usable & physical_known & ~saturated, ...
        'paths', paths);
    normalized = struct('schema_version', '1.0', 'stage', 'raw_normalized', ...
        'domain', 'camera_linear_bayer', 'units', 'relative', ...
        'electrons', electrons, 'mosaic', mosaic, ...
        'reference_e', profile.reference_e, 'image_size', sensor.image_size, ...
        'cfa_pattern', sensor.cfa_pattern, 'configuration', configuration, ...
        'readout_mode', mode, 'geometry', geometry, 'source_kind', source_kind, ...
        'source_stage', source_stage, 'observed', observed, 'masks', masks, ...
        'synthetic', true, 'calibrated_alev4', false);
end

function [readout, retained, geometry, kind, stage, declared] = selectObservation(result)
    requireObservationStruct(result, 'result');
    retained = [];
    geometry = [];
    declared = '';
    if isfield(result, 'readout')
        requireTokenField(result, 'schema_version', {'1.0'});
        requireTokenField(result, 'readout_mode', {'single', 'dual'});
        if ~isfield(result, 'configuration') || ~isfield(result, 'geometry')
            error('ALEV4:InvalidRawObservation', ...
                'An observed envelope must retain configuration and geometry.');
        end
        requireObservationStruct(result.configuration, 'retained configuration');
        requireObservationStruct(result.geometry, 'retained geometry');
        if isfield(result, 'format')
            requireTokenField(result, 'format', {'ALEV4-SYNTHETIC-STRUCTURED-NOISE'});
            requireTokenField(result, 'result_kind', {'exposure', 'spatial_exposure'});
            kind = 'structured';
            if strcmp(result.result_kind, 'spatial_exposure'), kind = 'structured_spatial'; end
        else
            if isfield(result, 'result_kind') || isfield(result, 'spatial_baseline')
                error('ALEV4:InvalidRawObservation', ...
                    'A structured envelope must retain its recognized format identity.');
            end
            kind = 'spatial';
        end
        readout = result.readout;
        stage = 'readout';
    else
        if isfield(result, 'format') || isfield(result, 'result_kind') || ...
                isfield(result, 'spatial_baseline')
            error('ALEV4:InvalidRawObservation', ...
                'The recognized envelope must supply its selected .readout observation.');
        end
        readout = result;
        kind = 'direct';
        stage = 'direct';
    end
    if isfield(result, 'configuration')
        requireObservationStruct(result.configuration, 'retained configuration');
        retained = result.configuration;
    end
    if isfield(result, 'geometry')
        if ~(isnumeric(result.geometry) && isreal(result.geometry) && ...
                isequal(size(result.geometry), [0 0]))
            requireObservationStruct(result.geometry, 'geometry');
            geometry = result.geometry;
        end
    end
    if isfield(result, 'readout_mode')
        requireTokenField(result, 'readout_mode', {'single', 'dual'});
        declared = result.readout_mode;
    end
    requireObservationStruct(readout, 'selected readout');
end

function [mode, dimensions] = observationShape(readout)
    has_single = isfield(readout, 'raw_dn');
    has_high = isfield(readout, 'high_gain');
    has_low = isfield(readout, 'low_gain');
    if has_single && ~(has_high || has_low)
        mode = 'single';
        dimensions = rawShape(readout.raw_dn, 'single');
    elseif ~has_single && has_high && has_low
        mode = 'dual';
        requireObservationStruct(readout.high_gain, 'high_gain');
        requireObservationStruct(readout.low_gain, 'low_gain');
        if ~isfield(readout.high_gain, 'raw_dn') || ~isfield(readout.low_gain, 'raw_dn')
            error('ALEV4:InvalidRawObservation', 'Each dual path requires observed raw_dn.');
        end
        dimensions = rawShape(readout.high_gain.raw_dn, 'high_gain');
        if ~isequal(dimensions, rawShape(readout.low_gain.raw_dn, 'low_gain'))
            error('ALEV4:InvalidRawObservation', 'Both observed RAW paths must have the same shape.');
        end
    else
        error('ALEV4:InvalidRawObservation', ...
            'Provide exactly a single raw_dn or both high_gain.raw_dn and low_gain.raw_dn.');
    end
end

function dimensions = rawShape(raw, label)
    if ~isnumeric(raw) || ~isreal(raw) || ~ismatrix(raw) || isempty(raw)
        error('ALEV4:InvalidRawObservation', '%s RAW must be a nonempty real numeric matrix.', label);
    end
    dimensions = size(raw);
end

function configuration = validateConfiguration(configuration, mode)
    if strcmp(mode, 'single')
        reference = alev4.createBaselineSensor();
        requireComplete(configuration, reference);
        configuration = alev4.createBaselineSensor(configuration);
    else
        reference = alev4.createDualGainSensor();
        requireComplete(configuration, reference);
        configuration = alev4.createDualGainSensor(configuration);
    end
end

function requireComplete(actual, reference)
    if ~isstruct(actual) || ~isscalar(actual) || ...
            ~isequal(sort(fieldnames(actual)), sort(fieldnames(reference)))
        error('ALEV4:InvalidRawConfiguration', ...
            'Normalization requires a complete existing single/dual configuration.');
    end
    names = fieldnames(reference);
    for k = 1:numel(names)
        if isstruct(reference.(names{k}))
            requireComplete(actual.(names{k}), reference.(names{k}));
        end
    end
end

function raw = canonicalRaw(raw, dimensions, bits, label)
    if ~isequal(size(raw), dimensions)
        error('ALEV4:InvalidRawObservation', '%s RAW has an inconsistent shape.', label);
    end
    raw = full(double(raw));
    maximum = 2 ^ bits - 1;
    if any(~isfinite(raw(:))) || any(raw(:) < 0) || ...
            any(raw(:) > maximum) || any(raw(:) ~= fix(raw(:)))
        error('ALEV4:InvalidRawObservation', ...
            '%s RAW must contain finite integer codes in the configured ADC range.', label);
    end
    raw = uint16(raw);
end

function electrons = reconstructPath(raw, path, label)
    residual = double(raw) - path.black_level_dn;
    if any(~isfinite(residual(:)))
        error('ALEV4:ColorNumericRange', 'Observed %s black subtraction overflowed.', label);
    end
    electrons = checkedDivide(residual, path.gain_dn_per_e, [label ' DN/e gain']);
end

function value = checkedDivide(input, scale, label)
    value = input ./ scale;
    if any(~isfinite(value(:))) || any(input(:) ~= 0 & value(:) == 0)
        error('ALEV4:ColorNumericRange', ...
            '%s exceeds finite binary64 range or erases a nonzero value through underflow.', label);
    end
end

function masks = pathMasks(path, raw, bits, dimensions, label)
    low_rail = raw == 0;
    high_rail = raw == 2 ^ bits - 1;
    has_low = isfield(path, 'adc_low_clipped');
    has_high = isfield(path, 'adc_high_clipped');
    has_known = isfield(path, 'adc_clipping_known');
    if has_low ~= has_high || (has_known && ~has_low)
        error('ALEV4:InvalidRawDiagnostic', ...
            '%s clipping diagnostics require both low/high values, including when knownness is supplied.', label);
    end
    if has_low
        low = logicalMask(path.adc_low_clipped, dimensions, [label '.adc_low_clipped']);
        high = logicalMask(path.adc_high_clipped, dimensions, [label '.adc_high_clipped']);
        known = true(dimensions);
        if has_known
            known = logicalMask(path.adc_clipping_known, dimensions, [label '.adc_clipping_known']);
        end
        if any((low(:) | high(:)) & ~known(:)) || ...
                any(low(:) & ~low_rail(:)) || any(high(:) & ~high_rail(:))
            error('ALEV4:InvalidRawDiagnostic', ...
                '%s clipping values must be known and agree with their observed ADC rail.', label);
        end
    else
        low = false(dimensions);
        high = false(dimensions);
        known = false(dimensions);
    end
    masks = struct('rail_low', low_rail, 'rail_high', high_rail, ...
        'usable', ~low_rail & ~high_rail, 'adc_clipping_known', known, ...
        'adc_low_clipped', low, 'adc_high_clipped', high);
end

function [known, saturated] = physicalMasks(readout, dimensions)
    has_value = isfield(readout, 'full_well_saturated');
    has_known = isfield(readout, 'physical_saturation_known');
    if has_known && ~has_value
        error('ALEV4:InvalidRawDiagnostic', ...
            'physical_saturation_known requires full_well_saturated values.');
    end
    if has_value
        saturated = logicalMask(readout.full_well_saturated, dimensions, 'full_well_saturated');
        known = true(dimensions);
        if has_known
            known = logicalMask(readout.physical_saturation_known, dimensions, 'physical_saturation_known');
        end
        if any(saturated(:) & ~known(:))
            error('ALEV4:InvalidRawDiagnostic', ...
                'An unknown physical-saturation value must have a false value bit.');
        end
    else
        saturated = false(dimensions);
        known = false(dimensions);
    end
end

function mask = logicalMask(mask, dimensions, label)
    if ~islogical(mask) || ~isequal(size(mask), dimensions)
        error('ALEV4:InvalidRawDiagnostic', ...
            '%s must be logical with the exact observed RAW shape.', label);
    end
    mask = full(mask);
end

function requireObservationStruct(value, label)
    if ~isstruct(value) || ~isscalar(value)
        error('ALEV4:InvalidRawObservation', '%s must be a scalar struct.', label);
    end
end

function requireTokenField(value, field, allowed)
    if ~isfield(value, field) || ~ischar(value.(field)) || ...
            ~isrow(value.(field)) || ~any(strcmp(value.(field), allowed))
        error('ALEV4:InvalidRawObservation', 'Unrecognized observation descriptor %s.', field);
    end
end
