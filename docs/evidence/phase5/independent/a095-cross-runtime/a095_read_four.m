function report = a095_read_four(demo_root, producer_version, reader_version)
%A095_READ_FOUR Limited native wire-read compatibility for four real bundles.
%   Add the exact f58 candidate's matlab directory and this directory to the
%   path before calling. This does not generate demos or alter their files.
%   A returned passed record covers these four native reads only.
    expected = 'f58da7608961410763f1d3dcc2f1302aba7a4968';
    assert(nargin == 3 && strcmp(version, reader_version));
    provenance = alev4.sourceProvenance();
    assert(strcmp(provenance.repository_head, expected));
    summary = jsondecode(fileread(fullfile(demo_root, 'phase5-demo-summary.json')));
    assert(strcmp(summary.status, 'complete') && summary.demo_complete);
    assert(summary.frame_count == 14 && summary.export_readback_complete);
    assert(strcmp(summary.provenance.repository_head, expected));
    assert(strcmp(summary.runtime.name, 'GNU Octave'));
    assert(strcmp(summary.runtime.version, producer_version));
    names = {'color_patches', 'unmapped_camera', 'dual_rails', 'structured_crop_dual'};
    sizes = {[6 8], [6 8], [6 8], [4 5]};
    modes = {'single', 'single', 'dual', 'dual'};
    kinds = {'direct', 'direct', 'direct', 'structured_spatial'};
    patterns = {'RGGB', 'RGGB', 'RGGB', 'BGGR'};
    records = cell(1, numel(names));
    caller_rng = rng; caller_handles = fopen('all');
    for k = 1:numel(names)
        name = names{k}; bundle = fullfile(demo_root, name);
        paths = {[name '/color.json'], [name '/data.bin']};
        if k == 4
            paths = [paths {[name '/source/data.bin'], [name '/source/structured.json']}];
        end
        before = hashes(demo_root, paths);
        [result, metadata] = alev4.readColorBundle(bundle);
        assert(strcmp(metadata.runtime.name, 'GNU Octave'));
        assert(strcmp(metadata.runtime.version, producer_version));
        assert(strcmp(metadata.provenance.repository_head, expected));
        assert(result.synthetic && ~result.calibrated_alev4 && ~result.authentic_arriraw);
        assert(strcmp(result.format, 'ALEV4-SYNTHETIC-COLOR'));
        assert(isequal(result.normalized.image_size, sizes{k}));
        assert(strcmp(result.normalized.readout_mode, modes{k}));
        assert(strcmp(result.normalized.source_kind, kinds{k}));
        assert(strcmp(result.normalized.cfa_pattern, patterns{k}));
        assert(isa(result.demosaic.rgb, 'double'));
        assert(isequal(size(result.demosaic.rgb), [sizes{k} 3]));
        assert(strcmp(result.demosaic.domain, 'camera_rgb_linear'));
        if k == 2
            assert(isempty(result.profile.mapping));
            assert(isequal(result.awg4, []) && isequal(result.logc4, []));
            output_domain = result.demosaic.domain;
        else
            assert(~isempty(result.profile.mapping));
            assert(strcmp(result.awg4.domain, 'awg4_linear'));
            assert(strcmp(result.logc4.domain, 'awg4_logc4'));
            assert(isa(result.awg4.rgb, 'double') && isa(result.logc4.rgb, 'double'));
            assert(isequal(size(result.awg4.rgb), [sizes{k} 3]));
            assert(isequal(size(result.logc4.rgb), [sizes{k} 3]));
            output_domain = result.logc4.domain;
        end
        if k == 4
            assert(strcmp(metadata.source_binding.kind, 'bundle_observation'));
            assert(strcmp(metadata.source_binding.source_kind, 'structured'));
            assert(strcmp(metadata.source_binding.configuration_policy, 'exact_source_binary64'));
            assert(numel(fieldnames(metadata.source_binding.files)) == 2);
            assert(isequal(result.normalized.geometry.active_roi, [2 2 4 5]));
        else
            assert(strcmp(metadata.source_binding.kind, 'in_memory_observation'));
        end
        after = hashes(demo_root, paths);
        assert(isequal(before, after));
        records{k} = struct('name', name, 'image_size', result.normalized.image_size, ...
            'rgb_shape', size(result.demosaic.rgb), 'rgb_class', class(result.demosaic.rgb), ...
            'readout_mode', result.normalized.readout_mode, 'source_kind', result.normalized.source_kind, ...
            'cfa_pattern', result.normalized.cfa_pattern, 'output_domain', output_domain, ...
            'source_binding', metadata.source_binding, 'producer_runtime', metadata.runtime, ...
            'files', {before}, 'native_read_and_validation_passed', true);
        assert(isscalar(records{k}));
    end
    assert(isequal(rng, caller_rng) && isequal(fopen('all'), caller_handles));
    report = struct('status', 'passed', 'scope', 'limited_four_color_bundle_native_reads', ...
        'candidate_revision', expected, 'reader_provenance', provenance, ...
        'reader_function', which('alev4.readColorBundle'), ...
        'reader_runtime', alev4.spatialBundleUtil('runtime'), ...
        'producer_runtime', summary.runtime, 'bundle_count', numel(names), ...
        'bundles', {records}, 'files_unchanged', true, 'caller_rng_preserved', true, ...
        'file_handles_preserved', true, 'cross_runtime_generation_identity_established', false, ...
        'hosted_ci_executed', false, 'native_matlab_executed', false, ...
        'complete_phase_acceptance', false, 'release_accepted', false);
end

function records = hashes(root, names)
    records = cell(1, numel(names));
    for k = 1:numel(names)
        [digest, count] = alev4.spatialBundleUtil('hash', fullfile(root, names{k}), 800000000);
        records{k} = struct('path', names{k}, 'bytes', count, 'sha256', digest);
    end
end
