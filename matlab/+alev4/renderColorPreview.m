function preview = renderColorPreview(result, options)
%RENDERCOLORPREVIEW Make an explicitly assumed, display-only sRGB preview.
%   PREVIEW = alev4.renderColorPreview(RESULT, OPTIONS) validates a complete
%   color result and returns uint8 RGB separately from its scientific stages.
%   OPTIONS fields: exposure_stops (default 0, bounded to [-24,24]),
%   input_domain ('awg4_linear' by default, requiring an explicit mapping),
%   and invalid_rgb (encoded sRGB row in [0,1], default magenta [1 0 1]).
%   The explicit alternative 'camera_rgb_as_linear_srgb' interprets camera
%   RGB as display primaries solely as a visualization assumption.
%
%   AWG4 -> XYZ D65 uses ARRI Eq.5a; XYZ D65 -> linear sRGB and the sRGB
%   transfer use W3C CSS Color 4 section 19 (2026-11-23), source S5-06.
%   Exposure, hard clipping, half-up 8-bit quantization and mask visualization
%   are project assumptions. This is not an ARRI display look or measurement.
%   Unusable or known-invalid contributor pixels are colored explicitly;
%   unknown physical reconstruction remains separately counted in metadata.
    if nargin < 1 || nargin > 2
        error('ALEV4:PreviewArguments', 'A color result and optional explicit preview options are required.');
    end
    if nargin < 2, options = struct(); end
    if ~isstruct(options) || ~isscalar(options)
        error('ALEV4:InvalidPreviewOptions', 'Preview options must be a scalar struct.');
    end
    defaults = struct('exposure_stops', 0, 'input_domain', 'awg4_linear', ...
        'invalid_rgb', [1 0 1]);
    names = fieldnames(options);
    for k = 1:numel(names)
        if ~isfield(defaults, names{k})
            error('ALEV4:InvalidPreviewOptions', 'Unknown preview option: %s.', names{k});
        end
        defaults.(names{k}) = options.(names{k});
    end
    options = defaults;
    stops = options.exposure_stops;
    if ~isnumeric(stops) || ~isreal(stops) || ~isscalar(stops) || ...
            ~isfinite(stops) || stops < -24 || stops > 24
        error('ALEV4:InvalidPreviewOptions', 'Preview exposure_stops must be finite and within [-24,24].');
    end
    domain = options.input_domain;
    if ~ischar(domain) || ~isrow(domain) || ...
            ~any(strcmp(domain, {'awg4_linear','camera_rgb_as_linear_srgb'}))
        error('ALEV4:InvalidPreviewOptions', 'An explicit supported preview input domain is required.');
    end
    invalid_rgb = options.invalid_rgb;
    if ~isnumeric(invalid_rgb) || ~isreal(invalid_rgb) || ...
            ~isequal(size(invalid_rgb), [1 3]) || any(~isfinite(invalid_rgb(:))) || ...
            any(invalid_rgb(:) < 0 | invalid_rgb(:) > 1)
        error('ALEV4:InvalidPreviewOptions', 'invalid_rgb must be an encoded sRGB row in [0,1].');
    end
    stops = full(double(stops));
    invalid_rgb = full(double(invalid_rgb));
    result = alev4.colorValidateResult(result);
    if strcmp(domain, 'awg4_linear')
        if isempty(result.awg4)
            error('ALEV4:PreviewNeedsColorDomain', ...
                'AWG4 preview needs an explicit mapping; select the assumed camera preview explicitly otherwise.');
        end
        source = result.awg4.rgb;
        masks = result.awg4.masks;
    else
        source = result.demosaic.rgb;
        masks = result.demosaic.masks;
    end
    scaled = source .* 2^stops;
    if any(~isfinite(scaled(:)))
        error('ALEV4:PreviewOverflow', 'Preview exposure exceeds the finite supported range.');
    end
    if strcmp(domain, 'awg4_linear')
        xyz = alev4.awg4ToXYZ(scaled);
        matrix = [12831/3959, -329/214, -1974/3959; ...
            -851781/878810, 1648619/878810, 36519/878810; ...
            705/12673, -2585/12673, 705/667];
        linear = zeros(size(xyz));
        for channel = 1:3
            linear(:,:,channel) = xyz(:,:,1).*matrix(channel,1) + ...
                xyz(:,:,2).*matrix(channel,2) + xyz(:,:,3).*matrix(channel,3);
        end
        source_ids = {'S5-02','S5-06'};
        conversion = 'published_awg4_to_xyz_d65_then_linear_srgb';
    else
        linear = scaled;
        source_ids = {'ASSUMED-CAMERA-RGB-AS-SRGB','S5-06'};
        conversion = 'assumed_camera_rgb_as_linear_srgb';
    end
    if any(~isfinite(linear(:)))
        error('ALEV4:PreviewOverflow', 'Preview display conversion produced a nonfinite value.');
    end
    low_count = sum(linear(:) < 0);
    high_count = sum(linear(:) > 1);
    clipped = min(max(linear, 0), 1);
    encoded = 12.92 .* clipped;
    curved = clipped > 0.0031308;
    encoded(curved) = 1.055 .* clipped(curved).^(1/2.4) - 0.055;
    rgb = uint8(floor(255 .* encoded + 0.5));
    known_invalid = masks.reconstruction_known & ~masks.reconstruction_valid;
    invalid = ~all(masks.observed_usable & ~known_invalid, 3);
    unknown = ~invalid & any(~masks.reconstruction_known, 3);
    replacement = uint8(floor(255 .* invalid_rgb + 0.5));
    for channel = 1:3
        plane = rgb(:,:,channel);
        plane(invalid) = replacement(channel);
        rgb(:,:,channel) = plane;
    end
    preview = struct('format','ALEV4-SYNTHETIC-COLOR-PREVIEW', ...
        'schema_version','1.0','rgb',rgb,'source_domain',domain, ...
        'target_domain','srgb_display_encoded','exposure_stops',stops, ...
        'conversion',conversion,'source_ids',{source_ids}, ...
        'transfer','srgb_piecewise','clip_policy','linear_clamp_0_1', ...
        'quantization','round_half_up_8bit', ...
        'mask_policy','usable_and_not_known_invalid', ...
        'invalid_rgb',invalid_rgb,'invalid_pixel_count',sum(invalid(:)), ...
        'unknown_reconstruction_pixel_count',sum(unknown(:)), ...
        'low_clipped_component_count',low_count, ...
        'high_clipped_component_count',high_count, ...
        'parameter_classification','assumed','display_only',true, ...
        'synthetic',true,'calibrated_alev4',false);
end
