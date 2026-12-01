function developed = developSyntheticRaw(result, profile, configuration)
%DEVELOPSYNTHETICRAW Develop observed synthetic RAW through explicit color.
%   DEVELOPED = alev4.developSyntheticRaw(RESULT, PROFILE, CONFIGURATION)
%   composes observed RAW reconstruction, explicit reference_e normalization,
%   and fixed bilinear Bayer demosaicing. Configuration resolution and source
%   selection are exactly those of normalizeSyntheticRaw. In particular,
%   a direct observation without retained configuration needs argument three.
%
%   A profile without an explicit mapping stops at camera_rgb_linear; awg4
%   and logc4 are canonical empty doubles. A mapped profile applies white
%   balance, its assumed camera-to-AWG4 matrix, then the component LogC4 curve.
%   Each stage retains its domain, units, support masks and exact metadata.
%   No input, hidden simulation expectation, random state or sensor physics
%   is modified. The result is synthetic and is not calibrated ARRIRAW.
%
%   normalizeSyntheticRaw counts the complete represented source, profile
%   and supplied configuration and reserves 128 values per photosite before
%   any densification or RGB allocation. Before RGB allocation, development
%   also checks the exact projected retained inventory plus the validator's
%   128-values/photosite replay reservation. Thus every successful result
%   fits that validator bound. This pure composition never calls the semantic
%   validator; colorValidateResult independently replays it.
    if nargin < 2 || nargin > 3
        error('ALEV4:ColorDevelopmentArguments', ...
            'An observed result, explicit color profile, and any required configuration are needed.');
    end
    if nargin == 3
        normalized = alev4.normalizeSyntheticRaw(result, profile, configuration);
    else
        normalized = alev4.normalizeSyntheticRaw(result, profile);
    end
    % Normalization performs the whole-input preflight before this second,
    % small constructor call canonicalizes the profile retained by us.
    profile = alev4.createColorProfile(profile);
    pixels = prod(normalized.image_size);
    stage_values_per_pixel = 12; % Camera RGB and its three RGB masks.
    if ~isempty(profile.mapping), stage_values_per_pixel = 36; end
    % +4 counts support_radius_pixels and the three top-level logical flags.
    % All other not-yet-retained metadata are text or canonical empty arrays.
    projected_values = alev4.colorNumericSamples({profile, normalized}) + ...
        stage_values_per_pixel * pixels + 4;
    if projected_values > 1e8 || pixels > (1e8 - projected_values) / 128
        error('ALEV4:ColorSize', ...
            'Projected color result plus its 128-value-per-photosite replay reservation exceeds 100 million values.');
    end
    descriptor = struct('cfa_pattern', normalized.cfa_pattern, ...
        'observed_usable', normalized.masks.observed_usable, ...
        'reconstruction_known', normalized.masks.reconstruction_known, ...
        'reconstruction_valid', normalized.masks.reconstruction_valid);
    demosaic = alev4.demosaicBayerLinear(normalized.mosaic, descriptor);
    awg4 = [];
    logc4 = [];
    order = {'observed_raw_reconstruction', 'explicit_reference_normalization', ...
        'bilinear_demosaic'};
    if ~isempty(profile.mapping)
        awg4 = alev4.cameraToAWG4(demosaic.rgb, profile, demosaic.masks);
        logc4 = struct('schema_version', '1.0', 'stage', 'logc4_encode', ...
            'domain', 'awg4_logc4', 'units', 'LogC4', 'channel_order', 'RGB', ...
            'rgb', alev4.logC4Encode(awg4.rgb), 'masks', awg4.masks, ...
            'source_ids', {{'S5-01', 'S5-03'}});
        order = [order {'explicit_white_balance', 'assumed_camera_to_awg4', ...
            'logc4_encode'}];
    end
    developed = struct('format', 'ALEV4-SYNTHETIC-COLOR', ...
        'schema_version', '1.0', 'result_kind', 'sensor_development', ...
        'profile', profile, 'normalized', normalized, 'demosaic', demosaic, ...
        'awg4', awg4, 'logc4', logc4, 'operation_order', {order}, ...
        'parameter_classification', 'assumed', 'synthetic', true, ...
        'calibrated_alev4', false, 'authentic_arriraw', false);
end
