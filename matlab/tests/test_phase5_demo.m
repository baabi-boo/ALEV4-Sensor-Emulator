function report = test_phase5_demo(retained_demo)
%TEST_PHASE5_DEMO Fixed inventory, one real demo and isolated failure controls.
%   The optional fresh RETAINED_DEMO path preserves the one real demo for
%   external independent verification. With no argument, all test artifacts
%   are temporary. Fault tests use cached colors and artificial I/O; they
%   establish orchestration behavior, never additional real bundle passes.
    if nargin > 1, error('ALEV4:Phase5DemoTestArguments','At most one retained demo path is accepted.'); end
    state = rng; rng_guard = onCleanup(@() rng(state)); %#ok<NASGU>
    folder = tempname(); assert(mkdir(folder));
    marker = fullfile(folder,'owned-test-root'); writeBytes(marker,uint8('phase5-demo-test'));
    folder_guard = onCleanup(@() removeFolder(folder,marker)); %#ok<NASGU>
    if nargin < 1, retained_demo = fullfile(folder,'real'); end
    names = {'fixed_inventory_and_seeded_same_runtime_repeatability', ...
        'signed_domains_four_cfas_and_explicit_mapping_assumptions', ...
        'source_selection_ignores_hidden_maps_and_spatial_baseline', ...
        'rails_unknown_diagnostics_and_separate_display_policy', ...
        'fourteen_real_native_readbacks_previews_and_actual_file_hashes', ...
        'existing_destinations_unsafe_paths_and_symlink_ancestors_reject', ...
        'missing_dependency_fails_before_generation_or_creation', ...
        'failure_cleanup_completion_order_and_foreign_stage_preservation', ...
        'publication_failure_nested_destination_and_summary_integrity'};
    rng(513701,'twister'); rand(1,3); randn(1,4); before = rng;
    fixtures = alev4.phase5Fixtures(); assert(isequal(before,rng));
    repeated = alev4.phase5Fixtures(); assert(isequal(before,rng) && isequal(fixtures,repeated));
    checkInventory(fixtures);
    [colors,previews] = developFixtures(fixtures);
    checkDomains(fixtures,colors);
    checkSourceSelection(fixtures,colors);
    checkMasksAndPreviews(fixtures,colors,previews);
    summary = realDemo(retained_demo,fixtures,colors,previews);
    destination_cases = existingAndInvalid(folder,retained_demo,summary);
    [scope,scope_guard] = faultScope(folder,fixtures,colors,previews); %#ok<NASGU>
    missing_cases = missingDependencies(scope);
    failure_cases = workFailures(scope);
    source_cases = sourceFailures(scope);
    publication_cases = publicationFailures(scope);
    clear scope_guard;
    tests = repmat(struct('name','','status','passed','passed',true),1,numel(names));
    for k = 1:numel(names), tests(k).name = names{k}; end
    report = struct('suite','phase5_demo','status','passed','passed',true, ...
        'test_count',numel(names),'tests',tests,'metrics',struct( ...
        'fixture_count',14,'real_demo_runs',1,'real_exact_readbacks',14, ...
        'manifest_bound_files',58,'total_demo_files',59, ...
        'source_bound_frames',1,'retained_original_files',2, ...
        'destination_rejections',destination_cases,'missing_dependency_cases',missing_cases, ...
        'injected_work_cases',failure_cases,'injected_publication_cases',publication_cases, ...
        'injected_source_cases',source_cases, ...
        'fault_controls_use_cached_colors_and_artificial_io',true, ...
        'same_runtime_and_version_only',true,'synthetic',true,'calibrated_alev4',false));
    fprintf('PASS: Phase 5 demo contract, %d groups, one real fourteen-frame demo.\n',numel(names));
end

function names = frozenNames()
    names = {'single_dark','single_flat_rggb','single_flat_bggr','single_flat_grbg', ...
        'single_flat_gbrg','single_ramp_signed','single_edge','color_patches', ...
        'dual_handoff','dual_rails','structured_crop_single','structured_crop_dual', ...
        'unmapped_camera','unknown_physical'};
end

function checkInventory(fixtures)
    assert(isequal(size(fixtures),[1 14]) && isequal({fixtures.name},frozenNames()));
    assert(isequal(fieldnames(fixtures), ...
        {'name';'result';'configuration';'profile';'preview_options';'description'}));
    for k = 1:14
        assert(ischar(fixtures(k).description) && ~isempty(fixtures(k).description));
        assert(fixtures(k).profile.reference_e==512);
        assert(strcmp(fixtures(k).profile.parameter_classification,'assumed'));
        assert(isequal(fixtures(k).preview_options.invalid_rgb,[1 0 1]));
    end
    assert(fixtures(1).result.seed==95001 && fixtures(9).result.seed==95009);
    assert(fixtures(11).result.seeds.frame==95011 && fixtures(12).result.seeds.frame==95012);
    assert(fixtures(13).result.seed==95013);
    reject(@() alev4.phase5Fixtures(1),'');
end

function [colors,previews] = developFixtures(fixtures)
    colors = cell(1,14); previews = cell(1,14); before = rng;
    for k = 1:14
        colors{k} = alev4.developSyntheticRaw(fixtures(k).result,fixtures(k).profile,fixtures(k).configuration);
        previews{k} = alev4.renderColorPreview(colors{k},fixtures(k).preview_options);
    end
    assert(isequal(before,rng));
end

function checkDomains(fixtures,colors)
    patterns = {'RGGB','BGGR','GRBG','GBRG'};
    for k = 1:4
        color = colors{k+1};
        assert(strcmp(color.normalized.cfa_pattern,patterns{k}));
        values = [128 192 256]/512;
        for channel = 1:3
            assert(isequal(color.demosaic.rgb(:,:,channel),values(channel)*ones(6,8)));
        end
        assert(isequal(color.awg4.rgb,color.demosaic.rgb));
    end
    assert(any(colors{1}.normalized.electrons(:)<0));
    assert(isequal(colors{6}.normalized.electrons,repmat([-64 -32 0 32 160 416 672 1056],6,1)));
    assert(any(colors{6}.awg4.rgb(:)<0));
    for k = [1:12 14]
        assert(strcmp(colors{k}.awg4.domain,'awg4_linear') && strcmp(colors{k}.logc4.domain,'awg4_logc4'));
        assert(strcmp(colors{k}.profile.mapping.parameter_classification,'assumed'));
    end
    mapping = fixtures(8).profile.mapping;
    assert(~isequal(mapping.matrix_camera_to_awg4,eye(3)) && any(mapping.white_balance_gains~=1));
    input = reshape(colors{8}.demosaic.rgb(2,2,:),3,1);
    expected = mapping.matrix_camera_to_awg4*(mapping.white_balance_gains(:).*input);
    assert(max(abs(reshape(colors{8}.awg4.rgb(2,2,:),3,1)-expected))<1e-14);
    assert(isempty(colors{13}.awg4) && isempty(colors{13}.logc4));
    assert(strcmp(colors{13}.demosaic.domain,'camera_rgb_linear'));
    assert(numel(colors{13}.operation_order)==3 && numel(colors{8}.operation_order)==6);
end

function checkSourceSelection(fixtures,colors)
    assert(strcmp(colors{6}.normalized.source_kind,'structured'));
    assert(strcmp(colors{7}.normalized.source_kind,'spatial'));
    for k = [6 7 11 12]
        assert(strcmp(colors{k}.normalized.source_stage,'readout'));
        source = fixtures(k).result;
        direct = alev4.developSyntheticRaw(source.readout,fixtures(k).profile,fixtures(k).configuration);
        assert(isequal(colors{k}.normalized.electrons,direct.normalized.electrons));
        assert(isequal(colors{k}.demosaic,direct.demosaic));
    end
    altered = fixtures(6).result;
    altered.noise_model.prnu = 500;
    altered.noise_model.shared.fixed_offset_e = 900;
    altered.readout.expected_electrons = 999*ones(6,8);
    assert(isequal(colors{6},alev4.developSyntheticRaw(altered,fixtures(6).profile,fixtures(6).configuration)));
    for k = [11 12]
        assert(strcmp(colors{k}.normalized.source_kind,'structured_spatial'));
        assert(isequal(colors{k}.normalized.image_size,[4 5]));
        assert(isequal(colors{k}.normalized.geometry.active_roi,[2 2 4 5]));
        assert(strcmp(colors{k}.normalized.cfa_pattern,'BGGR'));
        source = fixtures(k).result;
        baseline = alev4.developSyntheticRaw(source.spatial_baseline.readout,fixtures(k).profile,fixtures(k).configuration);
        assert(any(colors{k}.normalized.electrons(:)~=baseline.normalized.electrons(:)));
        source.spatial_baseline = struct('readout','ignored original simulation history');
        source.noise_model.prnu = 777;
        assert(isequal(colors{k},alev4.developSyntheticRaw(source,fixtures(k).profile,fixtures(k).configuration)));
    end
end

function checkMasksAndPreviews(fixtures,colors,previews)
    rails = colors{10}.normalized; paths = rails.masks.paths;
    assert(all(~rails.masks.observed_usable(:,1)) && all(rails.masks.reconstruction_known(:,1)));
    assert(all(~rails.masks.reconstruction_valid(:,1)) && all(isfinite(rails.electrons(:))));
    assert(all(rails.masks.physical_saturated(:,2)) && all(rails.masks.physical_saturation_known(:)));
    assert(all(paths.low_gain.rail_low(:,3)) && ~any(paths.low_gain.adc_low_clipped(:,3)));
    assert(all(paths.low_gain.adc_clipping_known(:)));
    assert(previews{10}.invalid_pixel_count>0);
    unknown = colors{14}.normalized;
    assert(~isfield(fixtures(14).result,'full_well_saturated'));
    assert(~any(unknown.masks.physical_saturation_known(:)) && ~any(unknown.masks.physical_saturated(:)));
    assert(isequal(unknown.masks.reconstruction_known,~unknown.masks.observed_usable));
    assert(~any(unknown.masks.reconstruction_valid(:)));
    assert(~any(unknown.masks.paths.single.adc_clipping_known(:)));
    assert(previews{14}.invalid_pixel_count==8 && previews{14}.unknown_reconstruction_pixel_count==40);
    assert(isequal(reshape(previews{14}.rgb(1,1,:),1,3),uint8([255 0 255])));
    assert(strcmp(previews{13}.source_domain,'camera_rgb_as_linear_srgb'));
    assert(strcmp(previews{13}.conversion,'assumed_camera_rgb_as_linear_srgb'));
    for k = 1:14
        preview = previews{k};
        assert(isa(preview.rgb,'uint8') && preview.display_only && preview.synthetic && ~preview.calibrated_alev4);
        assert(strcmp(preview.target_domain,'srgb_display_encoded'));
        assert(strcmp(preview.clip_policy,'linear_clamp_0_1') && strcmp(preview.quantization,'round_half_up_8bit'));
        assert(strcmp(preview.mask_policy,'usable_and_not_known_invalid'));
        if k~=13, assert(strcmp(preview.source_domain,'awg4_linear')); end
    end
    reject(@() alev4.renderColorPreview(colors{13}),'ALEV4:PreviewNeedsColorDomain');
end

function summary = realDemo(directory,fixtures,colors,previews)
    before = rng; handles = fopen('all'); summary = phase5_demo(directory);
    assert(isequal(before,rng) && isequal(handles,fopen('all')));
    parsed = jsondecode(fileread(fullfile(directory,'phase5-demo-summary.json')));
    assert(summary.frame_count==14 && parsed.frame_count==14 && parsed.phase==5);
    assert(strcmp(parsed.status,'complete') && parsed.demo_complete && parsed.export_readback_complete);
    assert(parsed.exported_frame_count==14 && parsed.verified_frame_count==14);
    assert(~parsed.release_accepted && ~parsed.calibrated_alev4 && ~parsed.authentic_arriraw && parsed.synthetic);
    assert(strcmp(parsed.fixture_set_id,'ASSUMED-P5-DEMO-v1'));
    assert(strcmp(parsed.reproducibility,'same_runtime_and_version_only'));
    assert(isequal({summary.frames.name},frozenNames()));
    top_names = {'phase5-demo-summary.json'}; bound_file_count = 0;
    for k = 1:14
        frame = summary.frames(k); wire = parsed.frames(k);
        assert(strcmp(frame.name,fixtures(k).name) && strcmp(frame.bundle_dir,frame.name));
        assert(frame.export_complete && frame.readback_verified && wire.export_complete && wire.readback_verified);
        assert(isequal(frame.image_size,colors{k}.normalized.image_size));
        assert(strcmp(frame.readout_mode,colors{k}.normalized.readout_mode));
        assert(strcmp(frame.source_kind,colors{k}.normalized.source_kind));
        assert(strcmp(frame.source_stage,colors{k}.normalized.source_stage));
        expected_domain = 'awg4_logc4'; if k==13, expected_domain='camera_rgb_linear'; end
        assert(strcmp(frame.output_domain,expected_domain));
        files = frame.files; expected = sort({[frame.name '/color.json'],[frame.name '/data.bin'], ...
            [frame.name '.ppm'],[frame.name '-preview.json']});
        if k==12
            expected = sort([expected {[frame.name '/source/data.bin'], ...
                [frame.name '/source/structured.json']}]);
        end
        assert(numel(files)==numel(expected) && isequal({files.path},expected));
        assert(isequal({wire.files.path},expected));
        bound_file_count = bound_file_count+numel(files);
        for j = 1:numel(files)
            [digest,count] = alev4.spatialBundleUtil('hash',fullfile(directory,files(j).path),2000000);
            assert(strcmp(files(j).sha256,digest) && files(j).byte_count==count);
            assert(strcmp(wire.files(j).sha256,digest) && wire.files(j).byte_count==count);
        end
        [decoded,manifest] = alev4.readColorBundle(fullfile(directory,frame.bundle_dir));
        assert(exactlyEqual(decoded,colors{k}));
        assert(isequal(manifest.runtime,summary.runtime) && isequal(manifest.provenance,summary.provenance));
        if k==12
            binding = manifest.source_binding;
            assert(strcmp(binding.kind,'bundle_observation') && strcmp(binding.source_kind,'structured'));
            assert(strcmp(binding.format,'ALEV4-SYNTHETIC-STRUCTURED-NOISE') && strcmp(binding.schema_version,'1.0'));
            assert(strcmp(binding.configuration_policy,'exact_source_binary64') && strcmp(binding.entrypoint,'source'));
            assert(isequal(namesOf(fullfile(directory,frame.name)),{'color.json','data.bin','source'}));
            original_dir = fullfile(directory,frame.name,'source');
            assert(isequal(namesOf(original_dir),{'data.bin','structured.json'}));
            original = alev4.readStructuredBundle(original_dir);
            assert(exactlyEqual(original,fixtures(k).result));
            source_color = alev4.developSyntheticBundle( ...
                struct('kind','structured','path',original_dir),fixtures(k).profile);
            assert(exactlyEqual(source_color,colors{k}));
        else
            assert(isequal(manifest.source_binding,struct('kind','in_memory_observation')));
            assert(isequal(namesOf(fullfile(directory,frame.name)),{'color.json','data.bin'}));
        end
        metadata = jsondecode(fileread(fullfile(directory,frame.preview_metadata_file)));
        assert(~isfield(metadata,'rgb'));
        assert(isequal(sort(fieldnames(metadata)),sort(fieldnames(rmfield(previews{k},'rgb')))));
        assert(strcmp(metadata.source_domain,previews{k}.source_domain));
        assert(metadata.invalid_pixel_count==previews{k}.invalid_pixel_count);
        assert(metadata.unknown_reconstruction_pixel_count==previews{k}.unknown_reconstruction_pixel_count);
        verifyPPM(fullfile(directory,frame.preview_file),previews{k}.rgb);
        top_names = [top_names {frame.bundle_dir,frame.preview_file,frame.preview_metadata_file}]; %#ok<AGROW>
    end
    assert(bound_file_count==58 && isequal(namesOf(directory),sort(top_names)));
end

function verifyPPM(path,rgb)
    fid = fopen(path,'rb'); assert(fid>=0); guard=onCleanup(@()closeQuietly(fid)); %#ok<NASGU>
    assert(strcmp(fgets(fid),sprintf('P6\n')));
    assert(strcmp(fgets(fid),sprintf('%d %d\n',size(rgb,2),size(rgb,1))));
    assert(strcmp(fgets(fid),sprintf('255\n')));
    bytes = fread(fid,Inf,'*uint8'); assert(numel(bytes)==numel(rgb));
    index = 1;
    for row = 1:size(rgb,1)
        for column = 1:size(rgb,2)
            for channel = 1:3
                assert(bytes(index)==rgb(row,column,channel)); index=index+1;
            end
        end
    end
end

function count = existingAndInvalid(folder,directory,summary)
    receipt = readBytes(fullfile(directory,'phase5-demo-summary.json'));
    reject(@() phase5_demo(directory),'ALEV4:OutputExists');
    assert(isequal(readBytes(fullfile(directory,'phase5-demo-summary.json')),receipt));
    for k = 1:14
        for j = 1:numel(summary.frames(k).files)
            file = summary.frames(k).files(j);
            [digest,byte_count] = alev4.spatialBundleUtil('hash',fullfile(directory,file.path),2000000);
            assert(strcmp(digest,file.sha256) && byte_count==file.byte_count);
        end
    end
    sentinel = fullfile(folder,'existing-file'); writeBytes(sentinel,uint8('preserve existing output'));
    reject(@() phase5_demo(sentinel),'ALEV4:OutputExists');
    assert(strcmp(fileread(sentinel),'preserve existing output'));
    invalid = {'',[],42,fullfile(folder,'..','alias'), ...
        [fullfile(folder,'new') filesep],[folder filesep filesep 'alias'],['bad' char(0)]};
    for k = 1:numel(invalid), reject(@() phase5_demo(invalid{k}),'ALEV4:'); end
    reject(@() phase5_demo('one','two'),'');
    link = fullfile(folder,'linked-parent'); makeSymlink(folder,link);
    reject(@() phase5_demo(fullfile(link,'not-created')),'ALEV4:');
    reject(@() phase5_demo(link),'ALEV4:OutputExists');
    assert(~alev4.bundlePathExists(fullfile(folder,'not-created')));
    count = numel(invalid)+5;
end

function [scope,guard] = faultScope(folder,fixtures,colors,previews)
    global alev4_phase5_demo_fault;
    parent = fullfile(folder,'faults'); assert(mkdir(parent));
    shadow = fullfile(parent,'shadow'); assert(mkdir(shadow)); assert(mkdir(fullfile(shadow,'+alev4')));
    sentinel = fullfile(parent,'sentinel'); writeBytes(sentinel,uint8('preserve parent sentinel'));
    old_path=path; old_warning=warning('query','all');
    alev4_phase5_demo_fault = struct('inventory',fixtures,'colors',{colors},'previews',{previews}, ...
        'mkdir',@mkdir,'movefile',@movefile,'which',@which);
    scope = struct('parent',parent,'base',fullfile(parent,'controlled'), ...
        'stage',fullfile(parent,'controlled.phase5-demo-stage'), ...
        'original',fullfile(parent,'controlled.phase5-demo-source'),'sentinel',sentinel);
    sources = faultSources(); fields=fieldnames(sources);
    for k=1:numel(fields), writeBytes(fullfile(shadow,[fields{k} '.m']),uint8(sprintf(sources.(fields{k})))); end
    sources = packageSources(); fields=fieldnames(sources);
    for k=1:numel(fields), writeBytes(fullfile(shadow,'+alev4',[fields{k} '.m']),uint8(sprintf(sources.(fields{k})))); end
    guard=onCleanup(@()restoreFaultScope(old_path,old_warning));
    warning('off','Octave:shadowed-function'); addpath(shadow,'-begin'); clearFaultFunctions();
    assert(strcmp(which('alev4.phase5Fixtures'),fullfile(shadow,'+alev4','phase5Fixtures.m')));
end

function count = missingDependencies(scope)
    global alev4_phase5_demo_fault;
    dependencies = {'alev4.exportColorBundle','alev4.readColorBundle','alev4.renderColorPreview', ...
        'alev4.exportStructuredBundle','alev4.developSyntheticBundle', ...
        'alev4.readStructuredBundle','alev4.colorSourceBinding','alev4.structuredBundleUtil'};
    for k=1:numel(dependencies)
        resetFault(scope,['missing_' num2str(k)],'complete');
        alev4_phase5_demo_fault.missing=dependencies{k};
        reject(@()phase5_demo(alev4_phase5_demo_fault.destination),'ALEV4:Phase5ColorDependencyMissing');
        assert(alev4_phase5_demo_fault.generations==0 && alev4_phase5_demo_fault.exports==0);
        assertNoOwnedOutput(scope);
    end
    count=numel(dependencies);
end

function count = workFailures(scope)
    global alev4_phase5_demo_fault;
    modes={'export_fail','reader_fail','reader_mismatch'};
    for k=1:numel(modes)
        resetFault(scope,modes{k},modes{k});
        reject(@()phase5_demo(alev4_phase5_demo_fault.destination),'ALEV4:');
        assert(alev4_phase5_demo_fault.exports==1 && alev4_phase5_demo_fault.publications==0);
        assertNoOwnedOutput(scope);
    end
    resetFault(scope,'collision','complete'); assert(mkdir(scope.stage));
    writeBytes(fullfile(scope.stage,'foreign'),uint8('preserve foreign stage'));
    reject(@()phase5_demo(alev4_phase5_demo_fault.destination),'ALEV4:OutputExists');
    assert(strcmp(fileread(fullfile(scope.stage,'foreign')),'preserve foreign stage'));
    assert(alev4_phase5_demo_fault.exports==0); assert(rmdir(scope.stage,'s'));
    resetFault(scope,'stage_replaced','stage_replaced');
    reject(@()phase5_demo(alev4_phase5_demo_fault.destination),'ALEV4:');
    assert(isequal(namesOf(scope.stage),{'foreign'}));
    assert(strcmp(fileread(fullfile(scope.stage,'foreign')),'foreign stage sentinel'));
    assert(rmdir(scope.stage,'s')); assert(rmdir(alev4_phase5_demo_fault.relocated,'s'));
    resetFault(scope,'complete','complete');
    summary=phase5_demo(alev4_phase5_demo_fault.destination);
    assert(summary.demo_complete && summary.export_readback_complete);
    assert(alev4_phase5_demo_fault.exports==14 && alev4_phase5_demo_fault.reads==14);
    assert(alev4_phase5_demo_fault.source_exports==1 && alev4_phase5_demo_fault.source_developments==1);
    assert(alev4_phase5_demo_fault.bound_exports==1 && alev4_phase5_demo_fault.copied_source_files==2);
    assert(alev4_phase5_demo_fault.incomplete_checks==30 && alev4_phase5_demo_fault.complete_checks==1);
    assert(rmdir(alev4_phase5_demo_fault.destination,'s'));
    assertNoOwnedOutput(scope); count=numel(modes)+3;
end

function count = sourceFailures(scope)
% These source bytes are artificial controls; the retained demo above is real.
    global alev4_phase5_demo_fault;
    modes={'source_export_fail','source_develop_fail','source_mismatch', ...
        'bound_export_fail','bound_reader_fail'};
    for k=1:numel(modes)
        resetFault(scope,modes{k},modes{k});
        reject(@()phase5_demo(alev4_phase5_demo_fault.destination),'ALEV4:');
        assert(alev4_phase5_demo_fault.source_exports==1 && alev4_phase5_demo_fault.publications==0);
        assert(alev4_phase5_demo_fault.exports==11+(k>=4));
        assertNoOwnedOutput(scope);
    end
    for mode={'original_foreign','original_replaced'}
        resetFault(scope,mode{1},mode{1});
        reject(@()phase5_demo(alev4_phase5_demo_fault.destination),'ALEV4:');
        assert(~alev4.bundlePathExists(scope.stage) && ~alev4.bundlePathExists(alev4_phase5_demo_fault.destination));
        expected={'foreign'};
        if strcmp(mode{1},'original_replaced')
            expected={'data.bin','foreign','structured.json'};
            assert(strcmp(fileread(fullfile(scope.original,'data.bin')),'artificial source payload'));
            assert(strcmp(fileread(fullfile(scope.original,'structured.json')),'{"artificial_control":true}'));
            assert(isempty(namesOf(alev4_phase5_demo_fault.original_relocated)));
            assert(rmdir(alev4_phase5_demo_fault.original_relocated));
        end
        assert(isequal(namesOf(scope.original),expected));
        assert(strcmp(fileread(fullfile(scope.original,'foreign')),'foreign original sentinel'));
        assert(rmdir(scope.original,'s')); assertNoOwnedOutput(scope);
    end
    for mode={'copied_source_foreign','copied_source_replaced'}
        resetFault(scope,mode{1},mode{1});
        reject(@()phase5_demo(alev4_phase5_demo_fault.destination),'ALEV4:');
        assert(~alev4.bundlePathExists(scope.original) && ~alev4.bundlePathExists(alev4_phase5_demo_fault.destination));
        assert(isequal(namesOf(scope.stage),{'structured_crop_dual'}));
        assert(isequal(namesOf(fullfile(scope.stage,'structured_crop_dual')),{'source'}));
        source_dir=fullfile(scope.stage,'structured_crop_dual','source'); expected={'foreign'};
        if strcmp(mode{1},'copied_source_replaced')
            expected={'data.bin','foreign','structured.json'};
            assert(strcmp(fileread(fullfile(source_dir,'data.bin')),'artificial source payload'));
            assert(strcmp(fileread(fullfile(source_dir,'structured.json')),'{"artificial_control":true}'));
            assert(isempty(namesOf(alev4_phase5_demo_fault.copied_relocated)));
            assert(rmdir(alev4_phase5_demo_fault.copied_relocated));
        end
        assert(isequal(namesOf(source_dir),expected));
        assert(strcmp(fileread(fullfile(source_dir,'foreign')),'foreign copied source sentinel'));
        assert(rmdir(scope.stage,'s')); assertNoOwnedOutput(scope);
    end
    count=numel(modes)+4;
end

function count = publicationFailures(scope)
    global alev4_phase5_demo_fault;
    modes={'publish_fail','publish_nested','publish_corrupt_summary'};
    for k=1:numel(modes)
        resetFault(scope,modes{k},modes{k});
        reject(@()phase5_demo(alev4_phase5_demo_fault.destination),'ALEV4:');
        assert(alev4_phase5_demo_fault.publications==1 && alev4_phase5_demo_fault.complete_checks==1);
        assert(~alev4.bundlePathExists(scope.stage));
        if strcmp(modes{k},'publish_nested')
            assert(isequal(namesOf(alev4_phase5_demo_fault.destination),{'foreign'}));
            assert(strcmp(fileread(fullfile(alev4_phase5_demo_fault.destination,'foreign')),'foreign destination sentinel'));
        else
            assert(~alev4.bundlePathExists(alev4_phase5_demo_fault.destination));
        end
        assert(strcmp(fileread(scope.sentinel),'preserve parent sentinel'));
    end
    count=numel(modes);
end

function resetFault(scope,label,mode)
    global alev4_phase5_demo_fault;
    assert(~alev4.bundlePathExists(scope.stage));
    assert(~alev4.bundlePathExists(scope.original));
    alev4_phase5_demo_fault.parent=scope.parent;
    alev4_phase5_demo_fault.base=scope.base;
    alev4_phase5_demo_fault.stage=scope.stage;
    alev4_phase5_demo_fault.original=scope.original;
    alev4_phase5_demo_fault.destination=fullfile(scope.parent,['output_' label]);
    alev4_phase5_demo_fault.relocated=fullfile(scope.parent,['relocated_' label]);
    alev4_phase5_demo_fault.original_relocated=fullfile(scope.parent,['original_relocated_' label]);
    alev4_phase5_demo_fault.copied_relocated=fullfile(scope.parent,['copied_relocated_' label]);
    alev4_phase5_demo_fault.mode=mode; alev4_phase5_demo_fault.missing='';
    for field={'generations','developments','previews_made','exports','reads','publications', ...
            'source_exports','source_developments','bound_exports','copied_source_files', ...
            'incomplete_checks','complete_checks'}
        alev4_phase5_demo_fault.(field{1})=0;
    end
end

function assertNoOwnedOutput(scope)
    global alev4_phase5_demo_fault;
    assert(~alev4.bundlePathExists(scope.stage));
    assert(~alev4.bundlePathExists(scope.original));
    assert(~alev4.bundlePathExists(alev4_phase5_demo_fault.destination));
    assert(strcmp(fileread(scope.sentinel),'preserve parent sentinel'));
end

function sources = packageSources()
    sources=struct();
    sources.phase5Fixtures=['function value=phase5Fixtures()\n' ...
        'global alev4_phase5_demo_fault; alev4_phase5_demo_fault.generations=alev4_phase5_demo_fault.generations+1; value=alev4_phase5_demo_fault.inventory;\nend\n'];
    sources.developSyntheticRaw=['function value=developSyntheticRaw(result,profile,configuration)\n' ...
        'global alev4_phase5_demo_fault; alev4_phase5_demo_fault.developments=alev4_phase5_demo_fault.developments+1; k=alev4_phase5_demo_fault.developments; fixture=alev4_phase5_demo_fault.inventory(k);\n' ...
        'assert(isequal(result,fixture.result) && isequal(profile,fixture.profile) && isequal(configuration,fixture.configuration)); value=alev4_phase5_demo_fault.colors{k};\nend\n'];
    sources.renderColorPreview=['function value=renderColorPreview(result,options)\n' ...
        'global alev4_phase5_demo_fault; alev4_phase5_demo_fault.previews_made=alev4_phase5_demo_fault.previews_made+1; k=alev4_phase5_demo_fault.previews_made;\n' ...
        'assert(isequal(result,alev4_phase5_demo_fault.colors{k}) && isequal(options,alev4_phase5_demo_fault.inventory(k).preview_options)); value=alev4_phase5_demo_fault.previews{k};\nend\n'];
    sources.exportStructuredBundle=['function files=exportStructuredBundle(result,directory)\n' ...
        'global alev4_phase5_demo_fault; alev4_phase5_demo_fault.source_exports=alev4_phase5_demo_fault.source_exports+1; phase5FaultCheck();\n' ...
        'assert(isequal(result,alev4_phase5_demo_fault.inventory(12).result) && strcmp(directory,alev4_phase5_demo_fault.original));\n' ...
        'if strcmp(alev4_phase5_demo_fault.mode,''source_export_fail''), error(''ALEV4:InjectedP5SourceExporter'',''Artificial source exporter failure.''); end\n' ...
        'assert(alev4_phase5_demo_fault.mkdir(directory)); phase5FaultBytes(fullfile(directory,''structured.json''),''{"artificial_control":true}''); phase5FaultBytes(fullfile(directory,''data.bin''),''artificial source payload''); files=struct(''directory'',directory);\nend\n'];
    sources.developSyntheticBundle=['function value=developSyntheticBundle(source,profile)\n' ...
        'global alev4_phase5_demo_fault; alev4_phase5_demo_fault.source_developments=alev4_phase5_demo_fault.source_developments+1; phase5FaultCheck(); phase5FaultSource(source);\n' ...
        'assert(isequal(profile,alev4_phase5_demo_fault.inventory(12).profile)); mode=alev4_phase5_demo_fault.mode; value=alev4_phase5_demo_fault.colors{12};\n' ...
        'if strcmp(mode,''source_develop_fail''), error(''ALEV4:InjectedP5SourceDevelopment'',''Artificial source development failure.''); end\n' ...
        'if strcmp(mode,''source_mismatch''), value.normalized.electrons(1)=value.normalized.electrons(1)+1; end\n' ...
        'if strcmp(mode,''original_foreign''), phase5FaultBytes(fullfile(source.path,''foreign''),''foreign original sentinel''); end\n' ...
        'if strcmp(mode,''original_replaced''), phase5FaultReplace(source.path,alev4_phase5_demo_fault.original_relocated,''foreign original sentinel''); end\nend\n'];
    sources.exportColorBundle=['function files=exportColorBundle(result,directory,source)\n' ...
        'global alev4_phase5_demo_fault; alev4_phase5_demo_fault.exports=alev4_phase5_demo_fault.exports+1; k=alev4_phase5_demo_fault.exports; phase5FaultCheck();\n' ...
        'assert(isequal(result,alev4_phase5_demo_fault.colors{k})); mode=alev4_phase5_demo_fault.mode;\n' ...
        'if k==12, assert(nargin==3); phase5FaultSource(source); alev4_phase5_demo_fault.bound_exports=alev4_phase5_demo_fault.bound_exports+1; else, assert(nargin==2); end\n' ...
        'if strcmp(mode,''export_fail''), error(''ALEV4:InjectedP5Exporter'',''Artificial exporter failure.''); end\n' ...
        'if k==12 && strcmp(mode,''bound_export_fail''), error(''ALEV4:InjectedP5BoundExporter'',''Artificial bound exporter failure.''); end\n' ...
        'if strcmp(mode,''stage_replaced''), assert(alev4_phase5_demo_fault.movefile(alev4_phase5_demo_fault.stage,alev4_phase5_demo_fault.relocated)); assert(alev4_phase5_demo_fault.mkdir(alev4_phase5_demo_fault.stage)); phase5FaultBytes(fullfile(alev4_phase5_demo_fault.stage,''foreign''),''foreign stage sentinel''); error(''ALEV4:InjectedP5Replacement'',''Artificial stage replacement.''); end\n' ...
        'assert(alev4_phase5_demo_fault.mkdir(directory)); phase5FaultBytes(fullfile(directory,''color.json''),''{}''); phase5FaultBytes(fullfile(directory,''data.bin''),''artificial orchestration fixture'');\n' ...
        'if k==12\n' ...
        'assert(alev4_phase5_demo_fault.mkdir(fullfile(directory,''source'')));\n' ...
        'for leaf={''data.bin'',''structured.json''}, input=fullfile(source.path,leaf{1}); output=fullfile(directory,''source'',leaf{1}); phase5FaultBytes(output,fileread(input)); assert(~isequal(alev4.colorBundleUtil(''identity'',input,''regular''),alev4.colorBundleUtil(''identity'',output,''regular''))); alev4_phase5_demo_fault.copied_source_files=alev4_phase5_demo_fault.copied_source_files+1; end\n' ...
        'end\nfiles=struct(''directory'',directory);\nend\n'];
    sources.readColorBundle=['function value=readColorBundle(directory)\n' ...
        'global alev4_phase5_demo_fault; alev4_phase5_demo_fault.reads=alev4_phase5_demo_fault.reads+1; k=alev4_phase5_demo_fault.reads; phase5FaultCheck();\n' ...
        'assert(exist(fullfile(directory,''color.json''),''file'')==2); value=alev4_phase5_demo_fault.colors{k};\n' ...
        'if strcmp(alev4_phase5_demo_fault.mode,''reader_fail''), error(''ALEV4:InjectedP5Reader'',''Artificial reader failure.''); end\n' ...
        'if strcmp(alev4_phase5_demo_fault.mode,''reader_mismatch''), value.normalized.electrons(1)=value.normalized.electrons(1)+1; end\n' ...
        'if k==12\n' ...
        'assert(~alev4.bundlePathExists(alev4_phase5_demo_fault.original)); mode=alev4_phase5_demo_fault.mode; source_dir=fullfile(directory,''source'');\n' ...
        'if strcmp(mode,''bound_reader_fail''), error(''ALEV4:InjectedP5BoundReader'',''Artificial bound reader failure.''); end\n' ...
        'if strcmp(mode,''copied_source_foreign''), phase5FaultBytes(fullfile(source_dir,''foreign''),''foreign copied source sentinel''); error(''ALEV4:InjectedP5CopiedForeign'',''Artificial copied-source foreign entry.''); end\n' ...
        'if strcmp(mode,''copied_source_replaced''), phase5FaultReplace(source_dir,alev4_phase5_demo_fault.copied_relocated,''foreign copied source sentinel''); error(''ALEV4:InjectedP5CopiedReplacement'',''Artificial copied-source replacement.''); end\n' ...
        'end\nend\n'];
end

function sources = faultSources()
    sources=struct();
    sources.phase5FaultCheck=['function phase5FaultCheck()\n' ...
        'global alev4_phase5_demo_fault; s=jsondecode(fileread(fullfile(alev4_phase5_demo_fault.stage,''phase5-demo-summary.json'')));\n' ...
        'assert(strcmp(s.status,''in_progress'') && ~s.demo_complete && ~s.export_readback_complete && ~s.release_accepted && ~s.calibrated_alev4);\n' ...
        'assert(s.exported_frame_count==0 && s.verified_frame_count==0 && ~any([s.frames.export_complete]) && ~any([s.frames.readback_verified]));\n' ...
        'alev4_phase5_demo_fault.incomplete_checks=alev4_phase5_demo_fault.incomplete_checks+1;\nend\n'];
    sources.phase5FaultBytes=['function phase5FaultBytes(path,value)\n' ...
        'fid=fopen(path,''wb''); assert(fid>=0); assert(fwrite(fid,uint8(value),''uint8'')==numel(value)); assert(fclose(fid)==0);\nend\n'];
    sources.phase5FaultSource=['function phase5FaultSource(source)\n' ...
        'global alev4_phase5_demo_fault; assert(isequal(source,struct(''kind'',''structured'',''path'',alev4_phase5_demo_fault.original)));\n' ...
        'assert(strcmp(fileread(fullfile(source.path,''data.bin'')),''artificial source payload'')); assert(strcmp(fileread(fullfile(source.path,''structured.json'')),''{"artificial_control":true}''));\nend\n'];
    sources.phase5FaultReplace=['function phase5FaultReplace(directory,relocated,sentinel)\n' ...
        'global alev4_phase5_demo_fault; assert(alev4_phase5_demo_fault.movefile(directory,relocated)); assert(alev4_phase5_demo_fault.mkdir(directory));\n' ...
        'for leaf={''data.bin'',''structured.json''}, assert(alev4_phase5_demo_fault.movefile(fullfile(relocated,leaf{1}),fullfile(directory,leaf{1}))); end\n' ...
        'phase5FaultBytes(fullfile(directory,''foreign''),sentinel);\nend\n'];
    sources.which=['function varargout=which(varargin)\n' ...
        'global alev4_phase5_demo_fault; if nargin==1 && isfield(alev4_phase5_demo_fault,''missing'') && strcmp(varargin{1},alev4_phase5_demo_fault.missing), varargout={''''}; return; end\n' ...
        '[varargout{1:nargout}]=alev4_phase5_demo_fault.which(varargin{:});\nend\n'];
    sources.tempname=['function name=tempname(varargin)\n' ...
        'global alev4_phase5_demo_fault; assert(nargin==1 && strcmp(varargin{1},alev4_phase5_demo_fault.parent)); name=alev4_phase5_demo_fault.base;\nend\n'];
    sources.movefile=['function [ok,message]=movefile(source,destination,varargin)\n' ...
        'global alev4_phase5_demo_fault; assert(strcmp(source,alev4_phase5_demo_fault.stage)); alev4_phase5_demo_fault.publications=alev4_phase5_demo_fault.publications+1;\n' ...
        's=jsondecode(fileread(fullfile(source,''phase5-demo-summary.json''))); assert(s.demo_complete && s.export_readback_complete && strcmp(s.status,''complete'') && s.exported_frame_count==14 && s.verified_frame_count==14);\n' ...
        'assert(all([s.frames.export_complete]) && all([s.frames.readback_verified]) && alev4_phase5_demo_fault.exports==14 && alev4_phase5_demo_fault.reads==14); alev4_phase5_demo_fault.complete_checks=alev4_phase5_demo_fault.complete_checks+1;\n' ...
        'assert(~alev4.bundlePathExists(alev4_phase5_demo_fault.original) && alev4_phase5_demo_fault.source_exports==1 && alev4_phase5_demo_fault.source_developments==1 && alev4_phase5_demo_fault.bound_exports==1 && alev4_phase5_demo_fault.copied_source_files==2);\n' ...
        'mode=alev4_phase5_demo_fault.mode; if strcmp(mode,''publish_fail''), ok=false; message=''artificial publication failure''; return; end\n' ...
        'if strcmp(mode,''publish_nested''), assert(alev4_phase5_demo_fault.mkdir(destination)); phase5FaultBytes(fullfile(destination,''foreign''),''foreign destination sentinel''); end\n' ...
        '[ok,message]=alev4_phase5_demo_fault.movefile(source,destination,varargin{:});\n' ...
        'if strcmp(mode,''publish_corrupt_summary''), phase5FaultBytes(fullfile(destination,''phase5-demo-summary.json''),''forged completion summary''); end\nend\n'];
end

function clearFaultFunctions()
    clear which tempname movefile phase5FaultCheck phase5FaultBytes phase5FaultSource phase5FaultReplace;
    clear('alev4.phase5Fixtures','alev4.developSyntheticRaw','alev4.renderColorPreview', ...
        'alev4.exportStructuredBundle','alev4.developSyntheticBundle', ...
        'alev4.exportColorBundle','alev4.readColorBundle');
    rehash;
end

function restoreFaultScope(old_path,old_warning)
    path(old_path); clearFaultFunctions(); warning(old_warning); clear global alev4_phase5_demo_fault;
end

function reject(action,identifier)
    before=rng; handles=fopen('all'); caught=false;
    try, action(); catch observed
        caught=true;
        if ~isempty(identifier)
            assert(strncmp(observed.identifier,identifier,numel(identifier)),[observed.identifier ': ' observed.message]);
        end
    end
    assert(caught,'Expected rejection.');
    assert(isequal(before,rng) && isequal(handles,fopen('all')));
end

function equal = exactlyEqual(actual,expected)
    equal=strcmp(class(actual),class(expected)) && isequal(size(actual),size(expected)) && isequal(actual,expected);
    if ~equal, return; end
    if isa(expected,'double')
        equal=isequal(typecast(actual(:),'uint64'),typecast(expected(:),'uint64'));
    elseif isstruct(expected)
        fields=fieldnames(expected);
        for k=1:numel(fields)
            if ~exactlyEqual(actual.(fields{k}),expected.(fields{k})), equal=false; return; end
        end
    elseif iscell(expected)
        for k=1:numel(expected)
            if ~exactlyEqual(actual{k},expected{k}), equal=false; return; end
        end
    end
end

function names = namesOf(directory)
    entries=dir(directory); names={entries.name}; names=sort(names(~ismember(names,{'.','..'})));
end

function bytes = readBytes(path)
    fid=fopen(path,'rb'); assert(fid>=0); guard=onCleanup(@()closeQuietly(fid)); %#ok<NASGU>
    bytes=fread(fid,Inf,'*uint8');
end

function writeBytes(path,bytes)
    fid=fopen(path,'wb'); assert(fid>=0); guard=onCleanup(@()closeQuietly(fid)); %#ok<NASGU>
    assert(fwrite(fid,bytes,'uint8')==numel(bytes)); assert(fclose(fid)==0);
end

function closeQuietly(fid)
    try, fclose(fid); catch, end
end

function removeFolder(folder,marker)
    if exist(marker,'file')==2 && strcmp(fileread(marker),'phase5-demo-test'), assert(rmdir(folder,'s')); end
end

function makeSymlink(source,destination)
    if exist('symlink','builtin') || exist('symlink','file')
        [status,message]=symlink(source,destination); assert(status==0,message);
    elseif (exist('usejava','builtin') || exist('usejava','file')) && usejava('jvm')
        from=javaObject('java.io.File',source); to=javaObject('java.io.File',destination);
        javaMethod('createSymbolicLink','java.nio.file.Files',to.toPath(),from.toPath(),javaArray('java.nio.file.attribute.FileAttribute',0));
    else
        error('ALEV4:TestFilesystemCapability','Demo tests require symbolic-link support.');
    end
end
