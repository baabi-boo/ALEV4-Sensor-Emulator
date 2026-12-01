function result = colorValidateResult(result)
%COLORVALIDATERESULT Strictly validate and replay a retained color result.
%   RESULT = alev4.colorValidateResult(RESULT) returns the supplied canonical
%   result unchanged. Every native class, field set, shape, value, domain,
%   unit, source descriptor and operation-order entry is checked. Finite
%   binary64 leaves compare exactly, including the sign of zero.
%
%   Replay starts with the retained uint16 observations, configuration,
%   geometry, explicit profile and physical/ADC diagnostic knownness. A
%   minimal recognized envelope preserves the original source_kind and
%   source_stage. Electrons, interpolation, contributor masks, white balance,
%   mapping and LogC4 are all recomputed; retained stage arrays are never
%   inputs to their own validation. This validates mathematical consistency,
%   not stochastic camera provenance or the truth of supplied diagnostics.
%
%   Complete retained contents plus 128 values per observed photosite are
%   bounded before replay allocation. No random samples are consumed. The
%   producer is not called, avoiding a producer/validator recursion cycle.
    if nargin ~= 1
        error('ALEV4:ColorValidationArguments', ...
            'Exactly one complete retained color result is required.');
    end
    represented = alev4.colorNumericSamples(result);
    requireFields(result, {'format', 'schema_version', 'result_kind', ...
        'profile', 'normalized', 'demosaic', 'awg4', 'logc4', ...
        'operation_order', 'parameter_classification', 'synthetic', ...
        'calibrated_alev4', 'authentic_arriraw'}, 'result');
    exact(result.format, 'ALEV4-SYNTHETIC-COLOR', 'result.format');
    exact(result.schema_version, '1.0', 'result.schema_version');
    exact(result.result_kind, 'sensor_development', 'result.result_kind');
    exact(result.parameter_classification, 'assumed', 'result.parameter_classification');
    exact(result.synthetic, true, 'result.synthetic');
    exact(result.calibrated_alev4, false, 'result.calibrated_alev4');
    exact(result.authentic_arriraw, false, 'result.authentic_arriraw');

    normalized = result.normalized;
    requireFields(normalized, {'schema_version', 'stage', 'domain', 'units', ...
        'electrons', 'mosaic', 'reference_e', 'image_size', 'cfa_pattern', ...
        'configuration', 'readout_mode', 'geometry', 'source_kind', ...
        'source_stage', 'observed', 'masks', 'synthetic', 'calibrated_alev4'}, ...
        'result.normalized');
    [readout, dimensions] = replayReadout(normalized);
    pixels = prod(dimensions);
    if represented > 1e8 || pixels > (1e8 - represented) / 128
        error('ALEV4:ColorSize', ...
            'Retained color input plus its 128-value-per-photosite replay reservation exceeds 100 million values.');
    end
    source = replayEnvelope(normalized, readout);
    profile = alev4.createColorProfile(result.profile);
    exact(result.profile, profile, 'result.profile');

    % Only the minimal observation is passed to the adapter. Recomputed
    % normalized arrays, never their retained counterparts, feed demosaicing.
    replayed = alev4.normalizeSyntheticRaw(source, profile);
    exact(normalized, replayed, 'result.normalized');
    descriptor = struct('cfa_pattern', replayed.cfa_pattern, ...
        'observed_usable', replayed.masks.observed_usable, ...
        'reconstruction_known', replayed.masks.reconstruction_known, ...
        'reconstruction_valid', replayed.masks.reconstruction_valid);
    demosaic = alev4.demosaicBayerLinear(replayed.mosaic, descriptor);
    exact(result.demosaic, demosaic, 'result.demosaic');
    order = {'observed_raw_reconstruction', 'explicit_reference_normalization', ...
        'bilinear_demosaic'};
    if isempty(profile.mapping)
        exact(result.awg4, [], 'result.awg4');
        exact(result.logc4, [], 'result.logc4');
    else
        awg4 = alev4.cameraToAWG4(demosaic.rgb, profile, demosaic.masks);
        exact(result.awg4, awg4, 'result.awg4');
        logc4 = struct('schema_version', '1.0', 'stage', 'logc4_encode', ...
            'domain', 'awg4_logc4', 'units', 'LogC4', 'channel_order', 'RGB', ...
            'rgb', alev4.logC4Encode(awg4.rgb), 'masks', awg4.masks, ...
            'source_ids', {{'S5-01', 'S5-03'}});
        exact(result.logc4, logc4, 'result.logc4');
        order = [order {'explicit_white_balance', 'assumed_camera_to_awg4', ...
            'logc4_encode'}];
    end
    exact(result.operation_order, order, 'result.operation_order');
end

function [readout, dimensions] = replayReadout(normalized)
    requireToken(normalized.readout_mode, {'single', 'dual'}, 'readout_mode');
    requireFields(normalized.masks, {'observed_usable', ...
        'physical_saturation_known', 'physical_saturated', ...
        'reconstruction_known', 'reconstruction_valid', 'paths'}, 'normalized.masks');
    if strcmp(normalized.readout_mode, 'single')
        requireFields(normalized.observed, {'raw_dn'}, 'normalized.observed');
        dimensions = rawShape(normalized.observed.raw_dn, 'observed.raw_dn');
        requireFields(normalized.masks.paths, {'single'}, 'normalized.masks.paths');
        readout = addPathDiagnostics(normalized.observed, ...
            normalized.masks.paths.single, dimensions, 'single');
    else
        requireFields(normalized.observed, {'high_gain', 'low_gain'}, 'normalized.observed');
        requireFields(normalized.observed.high_gain, {'raw_dn'}, 'observed.high_gain');
        requireFields(normalized.observed.low_gain, {'raw_dn'}, 'observed.low_gain');
        dimensions = rawShape(normalized.observed.high_gain.raw_dn, 'observed.high_gain.raw_dn');
        low_dimensions = rawShape(normalized.observed.low_gain.raw_dn, 'observed.low_gain.raw_dn');
        if ~isequal(dimensions, low_dimensions)
            error('ALEV4:InvalidColorResult', 'Both retained RAW paths must have the same shape.');
        end
        requireFields(normalized.masks.paths, {'high_gain', 'low_gain'}, 'normalized.masks.paths');
        readout = struct('high_gain', addPathDiagnostics(normalized.observed.high_gain, ...
            normalized.masks.paths.high_gain, dimensions, 'high_gain'), ...
            'low_gain', addPathDiagnostics(normalized.observed.low_gain, ...
            normalized.masks.paths.low_gain, dimensions, 'low_gain'));
    end
    mask_fields = {'observed_usable', 'physical_saturation_known', ...
        'physical_saturated', 'reconstruction_known', 'reconstruction_valid'};
    for k = 1:numel(mask_fields)
        logicalMask(normalized.masks.(mask_fields{k}), dimensions, ...
            ['normalized.masks.' mask_fields{k}]);
    end
    readout.physical_saturation_known = normalized.masks.physical_saturation_known;
    readout.full_well_saturated = normalized.masks.physical_saturated;
end

function path = addPathDiagnostics(path, masks, dimensions, label)
    names = {'rail_low', 'rail_high', 'usable', 'adc_clipping_known', ...
        'adc_low_clipped', 'adc_high_clipped'};
    requireFields(masks, names, ['normalized.masks.paths.' label]);
    for k = 1:numel(names)
        logicalMask(masks.(names{k}), dimensions, [label '.' names{k}]);
    end
    path.adc_clipping_known = masks.adc_clipping_known;
    path.adc_low_clipped = masks.adc_low_clipped;
    path.adc_high_clipped = masks.adc_high_clipped;
end

function source = replayEnvelope(normalized, readout)
    requireToken(normalized.source_kind, ...
        {'direct', 'spatial', 'structured', 'structured_spatial'}, 'source_kind');
    if strcmp(normalized.source_kind, 'direct')
        exact(normalized.source_stage, 'direct', 'normalized.source_stage');
        source = readout;
        source.configuration = normalized.configuration;
        source.geometry = normalized.geometry;
        source.readout_mode = normalized.readout_mode;
    else
        exact(normalized.source_stage, 'readout', 'normalized.source_stage');
        source = struct('schema_version', '1.0', ...
            'readout_mode', normalized.readout_mode, ...
            'configuration', normalized.configuration, ...
            'geometry', normalized.geometry, 'readout', readout);
        if ~strcmp(normalized.source_kind, 'spatial')
            source.format = 'ALEV4-SYNTHETIC-STRUCTURED-NOISE';
            source.result_kind = 'exposure';
            if strcmp(normalized.source_kind, 'structured_spatial')
                source.result_kind = 'spatial_exposure';
            end
        end
    end
end

function dimensions = rawShape(raw, label)
    if ~isa(raw, 'uint16') || ~isreal(raw) || issparse(raw) || ...
            ~ismatrix(raw) || size(raw, 1) < 2 || size(raw, 2) < 2
        error('ALEV4:InvalidColorResult', ...
            '%s must be a dense uint16 image with at least two rows and columns.', label);
    end
    dimensions = size(raw);
end

function logicalMask(value, dimensions, label)
    if ~islogical(value) || issparse(value) || ~isequal(size(value), dimensions)
        error('ALEV4:InvalidColorResult', ...
            '%s must be a dense logical mask with the exact observed RAW shape.', label);
    end
end

function requireFields(value, names, label)
    if ~isstruct(value) || ~isscalar(value) || ...
            ~isequal(sort(fieldnames(value)), sort(names(:)))
        error('ALEV4:InvalidColorResult', '%s has an incorrect complete field inventory.', label);
    end
end

function requireToken(value, tokens, label)
    if ~ischar(value) || ~isrow(value) || ~any(strcmp(value, tokens))
        error('ALEV4:InvalidColorResult', '%s has an unsupported label.', label);
    end
end

function exact(actual, expected, label)
    if ~strcmp(class(actual), class(expected)) || ...
            ~isequal(size(actual), size(expected)) || ...
            issparse(actual) ~= issparse(expected)
        error('ALEV4:InvalidColorResult', '%s has an incorrect native class or shape.', label);
    end
    if isstruct(expected)
        requireFields(actual, fieldnames(expected), label);
        names = fieldnames(expected);
        for k = 1:numel(names)
            name = names{k};
            exact(actual.(name), expected.(name), [label '.' name]);
        end
    elseif iscell(expected)
        for k = 1:numel(expected)
            exact(actual{k}, expected{k}, sprintf('%s{%d}', label, k));
        end
    elseif isnumeric(expected)
        if ~isreal(actual) || any(~isfinite(actual(:))) || ~isequal(actual, expected)
            error('ALEV4:InvalidColorResult', '%s differs from deterministic replay.', label);
        end
        if isa(expected, 'double') && ...
                ~isequal(typecast(actual(:), 'uint64'), typecast(expected(:), 'uint64'))
            error('ALEV4:InvalidColorResult', '%s differs in its retained binary64 representation.', label);
        end
    elseif ~isequal(actual, expected)
        error('ALEV4:InvalidColorResult', '%s differs from its required retained value.', label);
    end
end
