function report = test_phase5_artifacts()
%TEST_PHASE5_ARTIFACTS Native color wire, source binding and ownership gates.
%   Small fixtures come from the actual earlier simulators and exporters.
%   Corruptions operate on fresh byte copies, never the original artifacts.
%   Independent scalar encoders check C order and little-endian bytes.
    caller_rng=rng; caller_handles=fopen('all'); rng_guard=onCleanup(@()rng(caller_rng)); %#ok<NASGU>
    [folder,folder_guard]=ownFolder(); %#ok<NASGU>
    context=struct('folder',folder);
    names={'in_memory_mapped_and_unmapped_exact_native_roundtrips', ...
        'all_source_kinds_exact_binary64_and_unchanged_independent_copies', ...
        'independent_asymmetric_rgb_uint16_and_matrix_c_order_bytes', ...
        'strict_native_producer_rejection_before_staging', ...
        'rehashed_observations_stages_masks_domains_and_mapping_corruption', ...
        'strict_typed_fields_classes_shapes_and_role_units', ...
        'contiguous_offsets_lengths_totals_and_no_padding', ...
        'strict_json_wire_kinds_unicode_duplicates_and_byte_bound', ...
        'strict_manifest_identity_provenance_runtime_and_source_checksums', ...
        'payload_hash_truncation_nonfinite_and_canonical_logical_bytes', ...
        'original_source_hashes_repaired_hashes_and_projection_replay', ...
        'strict_source_binding_fields_names_inventory_and_bounds', ...
        'exact_inventory_and_no_symbolic_or_hard_links', ...
        'canonical_paths_no_overwrite_and_source_destination_disjointness', ...
        'typed_tree_node_depth_container_and_sample_bounds', ...
        'caller_rng_file_handles_and_independent_repeat_bytes', ...
        'preexisting_stages_and_ambiguous_creation_preserved', ...
        'injected_write_and_source_copy_failure_owned_cleanup', ...
        'injected_publication_failure_and_substituted_identity_cleanup', ...
        'injected_read_write_and_source_close_failures', ...
        'nested_source_owned_cleanup_preserves_foreign_content'};
    [metrics{1},context]=testRoundTrips(context);
    [metrics{2},context]=testSources(context);
    groups={@testBytes,@testProducer,@testSemantic,@testDescriptors, ...
        @testSegments,@testJson,@testMetadata,@testPayload, ...
        @testSourceCorruption,@testSourceDescriptors,@testInventory,@testPaths, ...
        @testBounds,@testRngRepeat,@testStageCollisions,@testMidwrite, ...
        @testPublication,@testCloseFailures,@testOwnedSources};
    failures={};
    for k=1:numel(groups)
        try
            metrics{k+2}=groups{k}(context); %#ok<AGROW>
            fprintf('Phase 5 artifacts: %s passed (%d cases).\n',names{k+2},metrics{k+2}.case_count);
        catch observed
            failures{end+1}=sprintf('%s: %s: %s',names{k+2},observed.identifier,observed.message); %#ok<AGROW>
            fprintf(2,'FAIL: Phase 5 artifacts: %s\n',failures{end});
        end
    end
    assertOriginals(context);
    assert(isequal(caller_handles,fopen('all')),'Native artifact suite leaked file handles.');
    if ~isempty(failures)
        error('ALEV4:Phase5ArtifactTestsFailed','%s',strjoin(failures,' | '));
    end
    tests=repmat(struct('name','','status','passed','passed',true),1,numel(names));
    counts=zeros(1,numel(names));
    for k=1:numel(names), tests(k).name=names{k}; counts(k)=metrics{k}.case_count; end
    report=struct('suite','phase5_artifacts','status','passed','passed',true, ...
        'test_count',numel(names),'tests',tests,'metrics',struct( ...
        'case_count',sum(counts),'group_case_counts',counts,'groups',{metrics}, ...
        'binary_order','C row-major, IEEE-754 little-endian', ...
        'fixtures_generated_in_owned_temporary_directories',true, ...
        'original_source_bytes_preserved',true,'required_gates_skipped',false, ...
        'synthetic',true,'calibrated_alev4',false,'authentic_arriraw',false));
    fprintf('PASS: Phase 5 native artifacts, %d groups, %d cases.\n',numel(names),sum(counts));
end

function [metrics,c]=testRoundTrips(c)
    c.single_cfg=alev4.createBaselineSensor(struct('image_size',[2 3], ...
        'wavelength_nm',550,'bin_width_nm',1,'qe',[.5 .25 .75], ...
        'pixel_pitch_m',1,'fill_factor',1,'full_well_e',3000, ...
        'shot_noise',false,'read_noise_e',0,'gain_dn_per_e',2, ...
        'black_level_dn',32,'adc_bits',12));
    c.dual_cfg=alev4.createDualGainSensor(struct('sensor',rmfield(c.single_cfg, ...
        {'read_noise_e','gain_dn_per_e','black_level_dn','adc_bits'}), ...
        'high_gain',struct('gain_dn_per_e',4,'black_level_dn',64,'adc_bits',12,'read_noise_e',0), ...
        'low_gain',struct('gain_dn_per_e',.5,'black_level_dn',64,'adc_bits',12,'read_noise_e',0), ...
        'merge',struct('start_e',600,'end_e',900)));
    c.input=[128 256 384;512 640 768];
    c.single_observation=alev4.simulateExposure(c.input,c.single_cfg,.25,22);
    c.dual_observation=alev4.simulateDualGainExposure( ...
        [128 4096 16384;1024 8192 65536],c.dual_cfg,.25,22);
    c.profile=alev4.createColorProfile(struct('reference_e',128));
    mapping=struct('matrix_camera_to_awg4',[.75 .125 -.0625;.03125 .875 .0625;-.125 .25 1], ...
        'white_balance_gains',[1.5 1 1.25],'input_domain','camera_rgb_linear', ...
        'output_domain','awg4_linear','channel_order','RGB','matrix_convention','column_vector', ...
        'illuminant_assumption','Assumed artifact test light', ...
        'reference_white_assumption','Assumed artifact test white', ...
        'source_ids',{{'PHASE5-ARTIFACT-ASSUMPTION'}},'parameter_classification','assumed');
    c.mapped_profile=alev4.createColorProfile(struct('reference_e',100,'mapping',mapping));
    values={alev4.developSyntheticRaw(c.single_observation,c.profile,c.single_cfg), ...
        alev4.developSyntheticRaw(c.dual_observation,c.mapped_profile,c.dual_cfg)};
    keys={'unmapped','mapped'}; c.base=struct(); leaves=0;
    for k=1:numel(keys)
        destination=fullfile(c.folder,keys{k}); before=rng; handles=fopen('all');
        files=alev4.exportColorBundle(values{k},destination);
        [actual,meta]=alev4.readColorBundle(destination);
        assertNativeSame(values{k},actual);
        assert(strcmp(files.directory,destination) && strcmp(files.metadata,fullfile(destination,'color.json')));
        assert(strcmp(files.payload,fullfile(destination,'data.bin')));
        assert(isequal(namesOf(destination),{'color.json','data.bin'}));
        assert(isequal(meta.source_binding,struct('kind','in_memory_observation')));
        bytes=readBytes(files.payload);
        [endpoint,samples,count]=auditTree(meta.result,values{k},'result',bytes,0);
        assert(endpoint==numel(bytes) && endpoint==meta.payload.byte_count && samples==meta.payload.sample_count);
        assert(strcmp(sha256(bytes),meta.payload.sha256)); leaves=leaves+count;
        assert(isequal(before,rng) && isequal(handles,fopen('all')));
        c.base.(keys{k})=retainBase(destination,values{k},meta);
    end
    assert(isa(values{1}.awg4,'double') && isequal(size(values{1}.awg4),[0 0]));
    assert(isa(values{1}.logc4,'double') && isequal(size(values{1}.logc4),[0 0]));
    assert(isequal(size(values{2}.awg4.rgb),[2 3 3]));
    metrics=struct('case_count',2,'exact_numeric_leaf_checks',leaves, ...
        'mapped_and_unmapped',true,'empty_stages_preserved',true);
end

function [metrics,c]=testSources(c)
    original=fullfile(c.folder,'originals'); assert(mkdir(original));
    writeBytes(fullfile(original,'unrelated.txt'),uint8('outside selected basename source'));
    single=alev4.createBaselineSensor(struct('image_size',[2 3],'shot_noise',false,'read_noise_e',0));
    dual=alev4.createDualGainSensor(struct('sensor',struct('image_size',[2 3],'shot_noise',false), ...
        'high_gain',struct('read_noise_e',0),'low_gain',struct('read_noise_e',0)));
    irradiance=repmat(1e12*[1 2 3;4 5 6],1,1,numel(single.wavelength_nm));
    single_result=alev4.simulateExposure(irradiance,single,.25,22);
    dual_result=alev4.simulateDualGainExposure(irradiance,dual,.25,22);
    single_path=fullfile(original,'default.single'); dual_path=fullfile(original,'default.dual');
    alev4.exportSyntheticRaw(single_result,single,single_path);
    alev4.exportDualGainBundle(dual_result,dual,dual_path);
    geometry=alev4.createSensorGeometry(struct('full_grid_size',[4 5], ...
        'active_roi',[2 2 2 3],'pixel_pitch_m',1));
    spatial_cfg=alev4.bindSensorGeometry(c.single_cfg,geometry,'derive');
    structured_cfg=alev4.bindSensorGeometry(c.dual_cfg,geometry,'derive');
    grid=alev4.createSpatialGrid(struct('x_edges_m',0:5,'y_edges_m',0:4));
    plane=128*[1 2 3 4 5;2 3 4 5 6;3 4 5 6 7;4 5 6 7 8];
    spatial=alev4.simulateSpatialExposure(plane,grid,geometry,spatial_cfg,.25,22, ...
        struct('input_stage','post_optics'));
    spatial_path=fullfile(original,'spatial'); alev4.exportSpatialBundle(spatial_path,spatial);
    model=alev4.createStructuredNoise([4 5],struct('prnu',1.25, ...
        'dark_current_e_per_s',2,'dark_shot_noise',false));
    structured=alev4.simulateStructuredExposure(c.input,structured_cfg,.25,22,model,geometry);
    structured_path=fullfile(original,'structured'); alev4.exportStructuredBundle(structured,structured_path);
    structured_spatial=alev4.simulateStructuredSpatialExposure(plane,grid,geometry,structured_cfg,.25,22,model, ...
        struct('input_stage','post_optics'));
    structured_spatial_path=fullfile(original,'structured_spatial');
    alev4.exportStructuredBundle(structured_spatial,structured_spatial_path);
    keys={'single','dual','spatial','structured','structured_spatial'};
    kinds={'single','dual','spatial','structured','structured'};
    paths={single_path,dual_path,spatial_path,structured_path,structured_spatial_path};
    expected_cfg={single,dual,spatial_cfg,structured_cfg,structured_cfg};
    observations={single_result,dual_result,spatial,structured,structured_spatial};
    c.sources=struct(); c.originals={}; original_files=0;
    for k=1:numel(keys)
        source=struct('kind',kinds{k},'path',paths{k}); before=rng; handles=fopen('all');
        [result,binding]=alev4.developSyntheticBundle(source,c.mapped_profile);
        assertNativeSame(expected_cfg{k},result.normalized.configuration);
        assert(strcmp(binding.configuration_policy,'exact_source_binary64'));
        destination=fullfile(c.folder,['source_' keys{k}]);
        alev4.exportColorBundle(result,destination,source);
        [actual,meta]=alev4.readColorBundle(destination);
        assertNativeSame(result,actual); assertNativeSame(binding,meta.source_binding);
        assert(isequal(namesOf(destination),{'color.json','data.bin','source'}));
        c.base.(['source_' keys{k}])=retainBase(destination,result,meta);
        c.sources.(keys{k})=struct('descriptor',source,'observation',observations{k}, ...
            'configuration',expected_cfg{k},'result',result,'binding',binding);
        names=fieldnames(binding.files); copied=cell(1,numel(names));
        root=paths{k}; if k<=2, root=fileparts(root); end
        for j=1:numel(names)
            entry=binding.files.(names{j}); copied{j}=entry.name(8:end);
            from=fullfile(root,copied{j}); to=fullfile(destination,strrep(entry.name,'/',filesep));
            bytes=readBytes(from); assert(isequal(bytes,readBytes(to)));
            assert(numel(bytes)==entry.byte_count && strcmp(sha256(bytes),entry.sha256));
            assertDistinct(from,to);
            c.originals{end+1}=struct('path',from,'bytes',bytes); %#ok<AGROW>
            original_files=original_files+1;
        end
        assert(isequal(namesOf(fullfile(destination,'source')),sort(copied)));
        assert(isequal(before,rng) && isequal(handles,fopen('all')));
    end
    [~,legacy_single]=alev4.readSyntheticRaw(single_path);
    [~,legacy_dual]=alev4.readDualGainBundle(dual_path);
    single_difference=sum(any(num2hex(single.qe(:))~=num2hex(legacy_single.sensor.qe(:)),2));
    dual_difference=sum(any(num2hex(dual.sensor.qe(:))~=num2hex(legacy_dual.configuration.sensor.qe(:)),2));
    assert(~any(c.sources.single.result.normalized.masks.physical_saturation_known(:)));
    assert(~any(c.sources.single.result.normalized.masks.paths.single.adc_clipping_known(:)));
    assert(isequal(size(c.base.unmapped.result.normalized.configuration.qe),[1 3]));
    assert(strcmp(c.sources.structured_spatial.result.normalized.source_kind,'structured_spatial'));
    metrics=struct('case_count',5,'source_kinds',{kinds},'copied_files_checked',original_files, ...
        'default_single_and_dual_qe_bits_exact',true, ...
        'observed_legacy_decoder_qe_bit_differences',[single_difference dual_difference], ...
        'single_raw_missing_diagnostics_remain_unknown',true,'structured_spatial_readout_selected',true);
end

function metrics=testBytes(c)
    base=c.base.unmapped;
    raw=getNode(base.meta,'normalized.observed.raw_dn');
    expected_raw=uint16([64 64 128;96 272 128]);
    assert(isequal(base.result.normalized.observed.raw_dn,expected_raw));
    assert(isequal(segment(base.bytes,raw),uint8([64;0;64;0;128;0;96;0;16;1;128;0])));
    rgb=getNode(base.meta,'demosaic.rgb'); assert(isequal(rgb.shape,[2 3 3]));
    expected=nativeBytes(base.result.demosaic.rgb);
    assert(isequal(segment(base.bytes,rgb),expected));
    first=[16/128;(16/128+32/128)/2;120/128];
    assert(isequal(expected(1:24),[scalarBytes(first(1),'double'); ...
        scalarBytes(first(2),'double');scalarBytes(first(3),'double')]));
    matrix=getNode(c.base.mapped.meta,'profile.mapping.matrix_camera_to_awg4');
    values=[.75 .125 -.0625 .03125 .875 .0625 -.125 .25 1]; bytes=zeros(0,1,'uint8');
    for k=1:numel(values), bytes=[bytes;scalarBytes(values(k),'double')]; end %#ok<AGROW>
    assert(isequal(segment(c.base.mapped.bytes,matrix),bytes));
    assert(isequal(scalarBytes(-1,'double'),uint8([0;0;0;0;0;0;240;191])));
    assert(isequal(scalarBytes(eps(0),'double'),uint8([1;0;0;0;0;0;0;0])));
    assert(isequal(scalarBytes(uint16(513),'uint16'),uint8([1;2])));
    assert(strcmp(sha256(uint8([0;1;127;128;255;0])), ...
        '39f8490195555de4f9ffa74f39874d7e5828c184e08bbde1d63a61545cf34b7b'));
    metrics=struct('case_count',4,'rgb_shape',[2 3 3], ...
        'independent_uint16_samples',6,'rgb_serialization_samples',18, ...
        'independent_rgb_numeric_anchors',3,'independent_matrix_samples',9);
end

function metrics=testProducer(c)
    r=c.base.mapped.result; bad={}; labels={};
    changes={'normalized.mosaic','demosaic.rgb','awg4.rgb','logc4.rgb'};
    for k=1:numel(changes)
        value=getNative(r,changes{k}); value(1)=value(1)+1;
        bad{end+1}=setNative(r,changes{k},value); labels{end+1}=changes{k}; %#ok<AGROW>
    end
    v=r; v.foreign=1; bad{end+1}=v; labels{end+1}='unknown result';
    v=rmfield(r,'normalized'); bad{end+1}=v; labels{end+1}='missing normalized';
    v=r; v.profile.foreign=1; bad{end+1}=v; labels{end+1}='unknown profile';
    v=r; v.synthetic=1; bad{end+1}=v; labels{end+1}='numeric logical';
    v=r; v.demosaic.rgb(1)=NaN; bad{end+1}=v; labels{end+1}='nonfinite retained';
    v=r; v.demosaic.rgb(1)=complex(1,1); bad{end+1}=v; labels{end+1}='complex retained';
    v=r; v.normalized.observed.high_gain.raw_dn=double(v.normalized.observed.high_gain.raw_dn);
    bad{end+1}=v; labels{end+1}='wrong native RAW class';
    v=r; v.normalized.mosaic=sparse(v.normalized.mosaic); bad{end+1}=v; labels{end+1}='sparse retained';
    v=c.base.unmapped.result; v.awg4=zeros(1,0); bad{end+1}=v; labels{end+1}='noncanonical empty stage';
    parent=fullfile(c.folder,'producer'); assert(mkdir(parent)); writeBytes(fullfile(parent,'sentinel'),uint8('keep'));
    for k=1:numel(bad)
        destination=fullfile(parent,sprintf('invalid_%d',k));
        reject(@()alev4.exportColorBundle(bad{k},destination),labels{k});
        assert(~alev4.bundlePathExists(destination) && isequal(namesOf(parent),{'sentinel'}));
    end
    metrics=struct('case_count',numel(bad),'rejected_before_stage_or_destination',true);
end

function metrics=testSemantic(c)
    paths={'normalized.electrons','normalized.mosaic','normalized.reference_e', ...
        'normalized.observed.high_gain.raw_dn','normalized.observed.low_gain.raw_dn', ...
        'normalized.masks.observed_usable','normalized.masks.reconstruction_valid', ...
        'normalized.masks.paths.high_gain.usable','demosaic.rgb', ...
        'demosaic.masks.observed_usable','awg4.rgb','awg4.masks.reconstruction_valid', ...
        'logc4.rgb','logc4.masks.reconstruction_known', ...
        'profile.mapping.matrix_camera_to_awg4','profile.mapping.white_balance_gains'};
    for k=1:numel(paths)
        value=getNative(c.base.mapped.result,paths{k});
        index=1;
        if strcmp(paths{k},'normalized.observed.low_gain.raw_dn')
            masks=c.base.mapped.result.normalized.masks.paths;
            index=find(~masks.high_gain.usable & masks.low_gain.usable,1);
            assert(~isempty(index),'The semantic fixture must exercise low-gain reconstruction.');
        end
        if islogical(value), value(index)=~value(index); else, value(index)=value(index)+1; end
        rejectPatched(c,'mapped',sprintf('semantic_%d',k),paths{k},value);
    end
    count=numel(paths);
    for path={'normalized.domain','demosaic.domain','awg4.domain','logc4.domain','profile.mapping.matrix_convention'}
        [directory,meta]=newCase(c,'mapped',['semantic_text_' path{1}]); node=getNode(meta,path{1});
        node.value='wrong'; node.shape=[1 5]; meta=setNode(meta,path{1},node); writeMeta(directory,meta);
        reject(@()alev4.readColorBundle(directory),['semantic ' path{1}]); count=count+1;
    end
    [directory,meta]=newCase(c,'mapped','semantic_operation_order'); node=getNode(meta,'operation_order');
    saved=node.items.i000004; node.items.i000004=node.items.i000005; node.items.i000005=saved;
    meta=setNode(meta,'operation_order',node); writeMeta(directory,meta);
    reject(@()alev4.readColorBundle(directory),'operation order'); count=count+1;
    r=c.base.mapped.result; r.profile.mapping.matrix_camera_to_awg4=r.profile.mapping.matrix_camera_to_awg4.';
    directory=writeNativeUnchecked(c,'mapped','semantic_transposed_matrix',r);
    reject(@()alev4.readColorBundle(directory),'transposed camera matrix with repaired payload hash'); count=count+1;
    r=c.base.unmapped.result; r.logc4=zeros(1,0);
    directory=writeNativeUnchecked(c,'unmapped','semantic_empty_orientation',r);
    reject(@()alev4.readColorBundle(directory),'empty stage orientation'); count=count+1;
    metrics=struct('case_count',count,'payload_hash_repaired_for_numeric_cases',true, ...
        'complete_deterministic_projection_replayed',true);
end

function metrics=testDescriptors(c)
    changes={{'kind','unknown'},{'class','single'},{'shape',[3 2 3]}, ...
        {'shape',[2 3 3 1]},{'shape',[2 3 1]},{'shape',[2 -3 3]}, ...
        {'shape',[2 3.5 3]},{'shape',[0 100000000 2]},{'units','electrons'},{'foreign',1}};
    count=0;
    for k=1:numel(changes)
        [directory,meta]=newCase(c,'mapped',sprintf('descriptor_%d',k));
        node=getNode(meta,'demosaic.rgb'); item=changes{k}; node.(item{1})=item{2};
        meta=setNode(meta,'demosaic.rgb',node); writeMeta(directory,meta);
        reject(@()alev4.readColorBundle(directory),sprintf('numeric descriptor %d',k)); count=count+1;
    end
    for field={'kind','class','shape','offset','byte_count','units'}
        [directory,meta]=newCase(c,'mapped',['missing_descriptor_' field{1}]);
        node=rmfield(getNode(meta,'demosaic.rgb'),field{1}); meta=setNode(meta,'demosaic.rgb',node); writeMeta(directory,meta);
        reject(@()alev4.readColorBundle(directory),['missing numeric descriptor ' field{1}]); count=count+1;
    end
    paths={'profile.reference_e','normalized.mosaic','normalized.electrons', ...
        'demosaic.rgb','awg4.rgb','logc4.rgb','demosaic.support_radius_pixels', ...
        'normalized.configuration.sensor.pixel_pitch_m','normalized.configuration.sensor.wavelength_nm', ...
        'normalized.configuration.high_gain.gain_dn_per_e','normalized.configuration.high_gain.black_level_dn', ...
        'normalized.configuration.high_gain.adc_bits','normalized.observed.high_gain.raw_dn', ...
        'normalized.masks.observed_usable'};
    units={'electrons relative^-1','relative','electrons','relative','relative','LogC4','index/count', ...
        'm','nm','DN electron^-1','DN','bits','DN','logical'};
    for k=1:numel(paths)
        [directory,meta]=newCase(c,'mapped',sprintf('units_%d',k)); node=getNode(meta,paths{k});
        assert(strcmp(node.units,units{k})); node.units=[node.units '_wrong'];
        meta=setNode(meta,paths{k},node); writeMeta(directory,meta);
        reject(@()alev4.readColorBundle(directory),['role units ' paths{k}]); count=count+1;
    end
    for path={'normalized.mosaic','normalized.observed.high_gain.raw_dn','demosaic.masks.observed_usable'}
        r=c.base.mapped.result; value=getNative(r,path{1});
        if isa(value,'double'), value=uint16(value); else, value=double(value); end
        r=setNative(r,path{1},value); directory=writeNativeUnchecked(c,'mapped',['native_class_' path{1}],r);
        reject(@()alev4.readColorBundle(directory),['wrong scientific class ' path{1}]); count=count+1;
    end
    [directory,meta]=newCase(c,'mapped','cell_key_order'); node=getNode(meta,'operation_order');
    node.items=orderfields(node.items,[2 1 3:6]); meta=setNode(meta,'operation_order',node); writeMeta(directory,meta);
    reject(@()alev4.readColorBundle(directory),'noncontiguous ordered cell keys'); count=count+1;
    for path={'','profile','normalized','demosaic','awg4','logc4'}
        [directory,meta]=newCase(c,'mapped',['unknown_native_' path{1}]); node=getNode(meta,path{1});
        node.fields.foreign=struct('kind','char','shape',[1 4],'value','info');
        meta=setNode(meta,path{1},node); writeMeta(directory,meta);
        reject(@()alev4.readColorBundle(directory),['unknown scientific field ' path{1}]); count=count+1;
    end
    metrics=struct('case_count',count,'explicit_unit_roles',numel(paths));
end

function metrics=testSegments(c)
    count=0; original=getNode(c.base.unmapped.meta,'demosaic.rgb');
    changes={{'offset',original.offset+1},{'offset',-1},{'offset',.5}, ...
        {'byte_count',0},{'byte_count',original.byte_count-1},{'byte_count',original.byte_count+1}};
    for k=1:numel(changes)
        [directory,meta]=newCase(c,'unmapped',sprintf('segment_%d',k)); node=getNode(meta,'demosaic.rgb');
        item=changes{k}; node.(item{1})=item{2}; meta=setNode(meta,'demosaic.rgb',node); writeMeta(directory,meta);
        reject(@()alev4.readColorBundle(directory),sprintf('segment %d',k)); count=count+1;
    end
    for field={'byte_count','sample_count'}
        for delta=[-1 1]
            [directory,meta]=newCase(c,'unmapped',sprintf('total_%s_%d',field{1},delta));
            meta.payload.(field{1})=meta.payload.(field{1})+delta; writeMeta(directory,meta);
            reject(@()alev4.readColorBundle(directory),'payload total'); count=count+1;
        end
    end
    [directory,meta,bytes]=newCase(c,'unmapped','rehashed_padding'); bytes=[bytes;uint8(0)];
    meta.payload.byte_count=numel(bytes); writePayload(directory,meta,bytes);
    reject(@()alev4.readColorBundle(directory),'rehashed trailing padding'); count=count+1;
    [directory,meta]=newCase(c,'unmapped','first_gap'); node=getNode(meta,'profile.reference_e');
    assert(node.offset==0); node.offset=1; meta=setNode(meta,'profile.reference_e',node); writeMeta(directory,meta);
    reject(@()alev4.readColorBundle(directory),'initial offset gap'); count=count+1;
    metrics=struct('case_count',count,'no_gaps_overlap_or_padding',true);
end

function metrics=testJson(c)
    original=char(c.base.unmapped.text(:).');
    bad={['{"format":"foreign",' original(2:end)], ...
        strrep(original,'"synthetic":true','"synthetic":1'), ...
        strrep(original,'"synthetic":true','"synthetic":[true]'), ...
        strrep(original,'"wire_version":"typed-tree-v1"','"wire_version":1'), ...
        strrep(original,'"kind":"numeric"','"kind":["numeric"]'), ...
        strrep(original,'"shape":[2,3,3]','"shape":[[2,3,3]]'), ...
        strrep(original,'"offset":0','"offset":[0]'), ...
        strrep(original,'"offset":0','"offset":false'), ...
        strrep(original,'"offset":0','"offset":null'), ...
        strrep(original,'"offset":0','"offset":01'), ...
        strrep(original,'"offset":0','"offset":1e999'), ...
        strrep(original,'"offset":0','"offset":1e-999'), ...
        [original '{}'],original(1:end-3), ...
        strrep(original,'typed-tree-v1','typed\u0000tree-v1'), ...
        strrep(original,'typed-tree-v1','\uD800'), ...
        strrep(original,'typed-tree-v1','\uDC00')};
    for k=1:numel(bad)
        assert(~strcmp(bad{k},original),sprintf('JSON case %d failed to mutate bytes.',k));
        directory=newCase(c,'unmapped',sprintf('json_%d',k));
        writeBytes(fullfile(directory,'color.json'),unicode2native(bad{k},'UTF-8'));
        reject(@()alev4.readColorBundle(directory),sprintf('JSON case %d',k));
    end
    directory=newCase(c,'unmapped','invalid_utf8'); bytes=c.base.unmapped.text; bytes(2)=uint8(255);
    writeBytes(fullfile(directory,'color.json'),bytes); reject(@()alev4.readColorBundle(directory),'invalid UTF-8');
    directory=newCase(c,'unmapped','metadata_too_large');
    writeBytes(fullfile(directory,'color.json'),repmat(uint8(32),2000001,1));
    reject(@()alev4.readColorBundle(directory),'manifest byte bound');
    metrics=struct('case_count',numel(bad)+2,'wire_kinds_and_duplicate_keys_checked',true);
end

function metrics=testMetadata(c)
    count=0; changes={{'format','ALEV4-SYNTHETIC-STRUCTURED-NOISE'},{'schema_version','2.0'}, ...
        {'wire_version','typed-tree-v2'},{'byte_order','big-endian'},{'array_order','column-major'}, ...
        {'synthetic',false},{'calibrated_alev4',true},{'authentic_arriraw',true}, ...
        {'parameter_classification','measured'},{'foreign',1}};
    for k=1:numel(changes)
        [directory,meta]=newCase(c,'unmapped',sprintf('manifest_%d',k)); item=changes{k}; meta.(item{1})=item{2};
        writeMeta(directory,meta); reject(@()alev4.readColorBundle(directory),['manifest ' item{1}]); count=count+1;
    end
    for field={'format','schema_version','wire_version','byte_order','array_order','synthetic', ...
            'calibrated_alev4','authentic_arriraw','parameter_classification','provenance','runtime', ...
            'transform_source','source_binding','payload','result'}
        [directory,meta]=newCase(c,'unmapped',['manifest_missing_' field{1}]); meta=rmfield(meta,field{1});
        writeMeta(directory,meta); reject(@()alev4.readColorBundle(directory),['missing manifest ' field{1}]); count=count+1;
    end
    changes={{'provenance.repository_head','INVALID'}, {'provenance.isetcam_head',repmat('A',1,40)}, ...
        {'provenance.isethdrsensor_head',true},{'provenance.meaning','unsupported claim'}, ...
        {'runtime.name','foreign'},{'runtime.version',''}, ...
        {'transform_source.specification_date','2025-01-24'}, ...
        {'transform_source.pdf_sha256',repmat('f',1,64)}, ...
        {'transform_source.transcription_sha256',repmat('f',1,64)}, ...
        {'source_binding.foreign',1},{'payload.foreign',1},{'runtime.foreign',1}};
    for k=1:numel(changes)
        [directory,meta]=newCase(c,'unmapped',sprintf('metadata_%d',k)); item=changes{k}; meta=setNative(meta,item{1},item{2});
        writeMeta(directory,meta); reject(@()alev4.readColorBundle(directory),item{1}); count=count+1;
    end
    metrics=struct('case_count',count,'relabeled_prior_phase_rejected',true);
end

function metrics=testPayload(c)
    [directory,~,bytes]=newCase(c,'unmapped','stale_hash'); bytes(end)=bitxor(bytes(end),uint8(1));
    writeBytes(fullfile(directory,'data.bin'),bytes); reject(@()alev4.readColorBundle(directory),'stale hash');
    directory=newCase(c,'unmapped','truncated_payload'); writeBytes(fullfile(directory,'data.bin'),bytes(1:end-1));
    reject(@()alev4.readColorBundle(directory),'truncated payload');
    count=2;
    for value=[2 255]
        [directory,meta,bytes]=newCase(c,'unmapped',sprintf('logical_%d',value)); node=getNode(meta,'synthetic');
        bytes(node.offset+1)=uint8(value); writePayload(directory,meta,bytes);
        reject(@()alev4.readColorBundle(directory),'noncanonical logical byte'); count=count+1;
    end
    words={'7ff8000000000000','7ff0000000000000','fff0000000000000'};
    for k=1:numel(words)
        [directory,meta,bytes]=newCase(c,'unmapped',sprintf('nonfinite_%d',k)); node=getNode(meta,'normalized.mosaic'); word=words{k};
        for j=1:8, start=17-2*j; bytes(node.offset+j)=uint8(hex2dec(word(start:start+1))); end
        writePayload(directory,meta,bytes); reject(@()alev4.readColorBundle(directory),'nonfinite binary64'); count=count+1;
    end
    for name={'../data.bin','alternate.bin','sub/data.bin'}
        [directory,meta]=newCase(c,'unmapped',['payload_name_' num2str(numel(name{1}))]);
        meta.payload.name=name{1}; writeMeta(directory,meta);
        reject(@()alev4.readColorBundle(directory),'payload name'); count=count+1;
    end
    [directory,meta]=newCase(c,'unmapped','uppercase_hash'); meta.payload.sha256=upper(meta.payload.sha256); writeMeta(directory,meta);
    reject(@()alev4.readColorBundle(directory),'uppercase payload hash'); count=count+1;
    metrics=struct('case_count',count,'rehash_does_not_bypass_logical_or_finite_checks',true);
end

function metrics=testSourceCorruption(c)
    count=0;
    for repair=[false true]
        [directory,meta]=newCase(c,'source_single',sprintf('source_raw_repair_%d',repair));
        relative=sourceFile(meta,'.raw'); path=fullfile(directory,strrep(relative,'/',filesep));
        bytes=readBytes(path); bytes(1)=bitxor(bytes(1),uint8(1)); writeBytes(path,bytes);
        if repair, meta=repairSource(meta,directory,relative); writeMeta(directory,meta); end
        reject(@()alev4.readColorBundle(directory),'changed original RAW'); count=count+1;
    end
    [directory,meta]=newCase(c,'source_single','source_config_repaired'); relative=sourceFile(meta,'.json');
    path=fullfile(directory,strrep(relative,'/',filesep)); original=alev4.spatialBundleUtil('readjson',path);
    original.sensor.black_level_dn=original.sensor.black_level_dn+1;
    writeBytes(path,unicode2native([alev4.encodeBundleJson(original) sprintf('\n')],'UTF-8'));
    meta=repairSource(meta,directory,relative); writeMeta(directory,meta);
    reject(@()alev4.readColorBundle(directory),'changed exact source configuration','ALEV4:ColorSourceMismatch'); count=count+1;
    [directory,meta]=newCase(c,'source_dual','source_dual_flag_repaired'); relative=sourceFile(meta,'.flags.u8');
    path=fullfile(directory,strrep(relative,'/',filesep)); bytes=readBytes(path);
    % Bits 0 and 7 are physical saturation and reconstruction validity.
    % Flipping both keeps the original dual reader's validity rule coherent.
    bytes(1)=bitxor(bytes(1),uint8(129)); writeBytes(path,bytes);
    meta=repairSource(meta,directory,relative); writeMeta(directory,meta);
    reject(@()alev4.readColorBundle(directory),'coherent original dual flags','ALEV4:ColorSourceMismatch'); count=count+1;
    [directory,meta]=newCase(c,'source_dual','source_duplicate_json_repaired'); relative=sourceFile(meta,'.json');
    path=fullfile(directory,strrep(relative,'/',filesep)); text=char(readBytes(path).');
    writeBytes(path,uint8(['{"synthetic":true,' text(2:end)])); meta=repairSource(meta,directory,relative); writeMeta(directory,meta);
    reject(@()alev4.readColorBundle(directory),'ambiguous original manifest despite repaired binding'); count=count+1;
    [directory,meta]=newCase(c,'source_spatial','source_spatial_coverage_repaired'); relative='source/spatial.json';
    path=fullfile(directory,strrep(relative,'/',filesep)); original=alev4.spatialBundleUtil('readjson',path);
    original.input_grid.x_edges_m(1)=original.input_grid.x_edges_m(1)+.25;
    writeBytes(path,unicode2native([alev4.encodeBundleJson(original) sprintf('\n')],'UTF-8'));
    meta=repairSource(meta,directory,relative); writeMeta(directory,meta);
    reject(@()alev4.readColorBundle(directory),'invalid original spatial coverage preserved'); count=count+1;
    [directory,meta]=newCase(c,'source_structured','source_structured_semantic_repaired');
    path=fullfile(directory,'source','data.bin'); bytes=readBytes(path);
    original=alev4.spatialBundleUtil('readjson',fullfile(directory,'source','structured.json'));
    node=getNode(original,'readout.high_gain.raw_dn'); bytes(node.offset+1)=bitxor(bytes(node.offset+1),uint8(1));
    writeBytes(path,bytes); original.payload.sha256=sha256(bytes);
    writeBytes(fullfile(directory,'source','structured.json'),unicode2native([jsonencode(original) sprintf('\n')],'UTF-8'));
    meta=repairSource(meta,directory,'source/data.bin'); meta=repairSource(meta,directory,'source/structured.json'); writeMeta(directory,meta);
    reject(@()alev4.readColorBundle(directory),'original structured semantics despite both repaired hashes'); count=count+1;
    parent=fullfile(c.folder,'source_rejects'); assert(mkdir(parent));
    for key={'single','dual','spatial','structured','structured_spatial'}
        source=c.sources.(key{1}); r=source.result;
        profile=r.profile; profile.reference_e=profile.reference_e+1;
        if any(strcmp(key{1},{'single','dual'}))
            if strcmp(key{1},'single'), observed=struct('raw_dn',source.observation.raw_dn); else, observed=source.observation; end
            r=alev4.developSyntheticRaw(observed,profile,source.configuration);
        else, r=alev4.developSyntheticRaw(source.observation,profile); end
        % The alternate profile is a legal source development; changing an
        % observed RAW code under the retained profile is the actual mismatch.
        observed=r.normalized.observed;
        if strcmp(r.normalized.readout_mode,'single'), observed.raw_dn(1)=observed.raw_dn(1)+1;
        else, observed.high_gain.raw_dn(1)=observed.high_gain.raw_dn(1)+1; end
        altered=alev4.developSyntheticRaw(observed,r.profile,r.normalized.configuration);
        destination=fullfile(parent,key{1});
        reject(@()alev4.exportColorBundle(altered,destination,source.descriptor),['source/result mismatch ' key{1}]);
        assert(~alev4.bundlePathExists(destination) && isempty(namesOf(parent))); count=count+1;
    end
    source=c.sources.single;
    rich=alev4.developSyntheticRaw(source.observation,c.mapped_profile,source.configuration);
    reject(@()alev4.exportColorBundle(rich,fullfile(parent,'rich_single'),source.descriptor), ...
        'single richer diagnostic attribution','ALEV4:ColorSourceMismatch'); count=count+1;
    assert(isempty(namesOf(parent)));
    metrics=struct('case_count',count,'repaired_hashes_still_require_original_and_projection_validation',true);
end

function metrics=testSourceDescriptors(c)
    count=0; changes={{'kind','in_memory_observation'},{'source_kind','unknown'}, ...
        {'format','ALEV4-SYNTHETIC-DUAL-GAIN'},{'schema_version','2.0'}, ...
        {'configuration_policy','decoded_native'},{'entrypoint','../outside'}, ...
        {'entrypoint','source/../default.single'},{'foreign',true}};
    for k=1:numel(changes)
        [directory,meta]=newCase(c,'source_single',sprintf('binding_%d',k)); item=changes{k}; meta.source_binding.(item{1})=item{2};
        writeMeta(directory,meta); reject(@()alev4.readColorBundle(directory),['source binding ' item{1}]); count=count+1;
    end
    for field={'kind','source_kind','format','schema_version','configuration_policy','entrypoint','files'}
        [directory,meta]=newCase(c,'source_single',['binding_missing_' field{1}]); meta.source_binding=rmfield(meta.source_binding,field{1});
        writeMeta(directory,meta); reject(@()alev4.readColorBundle(directory),['missing source ' field{1}]); count=count+1;
    end
    changes={{'name','source/../a.json'},{'name','source/a/b.json'},{'name','source/a\\b.json'}, ...
        {'name','source/a:b.json'},{'name',['source/' repmat('a',1,256)]}, ...
        {'name',['source/a' char(1) '.json']},{'byte_count',-1},{'byte_count',.5}, ...
        {'byte_count',true},{'byte_count',2000001},{'sha256',repmat('A',1,64)},{'sha256','bad'},{'foreign',1}};
    for k=1:numel(changes)
        [directory,meta]=newCase(c,'source_single',sprintf('binding_file_%d',k)); item=changes{k};
        meta.source_binding.files.i000001.(item{1})=item{2}; writeMeta(directory,meta);
        reject(@()alev4.readColorBundle(directory),['source file descriptor ' item{1}]); count=count+1;
    end
    for mode={'duplicate','gap','reverse','one','seventeen','oversize_total'}
        [directory,meta]=newCase(c,'source_dual',['source_inventory_' mode{1}]); files=meta.source_binding.files;
        switch mode{1}
            case 'duplicate', files.i000002.name=files.i000001.name;
            case 'gap', files.i000006=files.i000005; files=rmfield(files,'i000005');
            case 'reverse', files=orderfields(files,5:-1:1);
            case 'one', files=struct('i000001',files.i000001);
            case 'seventeen', for j=6:17, files.(sprintf('i%06d',j))=files.i000001; end
            case 'oversize_total'
                keys=fieldnames(files);
                for j=1:numel(keys)
                    if isempty(regexp(files.(keys{j}).name,'\.json$','once')), files.(keys{j}).byte_count=800000000; end
                end
        end
        meta.source_binding.files=files; writeMeta(directory,meta);
        reject(@()alev4.readColorBundle(directory),['source inventory ' mode{1}]); count=count+1;
    end
    source=c.sources.single.descriptor;
    invalid={rmfield(source,'kind'),rmfield(source,'path'),struct('kind','other','path',source.path), ...
        struct('kind',source.kind,'path',source.path,'foreign',true), ...
        struct('kind',{{source.kind}},'path',source.path)};
    for k=1:numel(invalid), reject(@()alev4.developSyntheticBundle(invalid{k},c.profile),'invalid public source descriptor'); count=count+1; end
    metrics=struct('case_count',count,'flat_bounded_exact_file_descriptors',true);
end

function metrics=testBounds(c)
    count=0; deepest=1;
    for k=1:30, deepest=struct('child',deepest); end
    alev4.colorBundleUtil('encode',deepest); count=count+1;
    reject(@()alev4.colorBundleUtil('encode',struct('child',deepest)),'typed tree depth bound'); count=count+1;
    tree=repmat({repmat({1},1,255)},1,40); tree{40}=repmat({1},1,14);
    [~,~,~,samples]=alev4.colorBundleUtil('encode',tree); assert(samples==9959); count=count+1;
    tree{40}{15}=1; reject(@()alev4.colorBundleUtil('encode',tree),'typed node 10001 bound'); count=count+1;
    fields=struct(); for k=1:256, fields.(sprintf('field_%03d',k))=1; end
    alev4.colorBundleUtil('encode',fields); fields.field_257=1;
    reject(@()alev4.colorBundleUtil('encode',fields),'struct 257-field bound'); count=count+2;
    alev4.colorBundleUtil('encode',repmat({1},1,256));
    reject(@()alev4.colorBundleUtil('encode',repmat({1},1,257)),'cell 257-item bound'); count=count+2;
    for shape={[100000001 0],[0 100000000 2]}
        [directory,meta]=newCase(c,'unmapped',sprintf('bounded_shape_%d',shape{1}(1)));
        node=getNode(meta,'normalized.mosaic'); node.shape=shape{1}; node.byte_count=0;
        meta=setNode(meta,'normalized.mosaic',node); writeMeta(directory,meta);
        reject(@()alev4.readColorBundle(directory),'bounded dimensions before allocation'); count=count+1;
    end
    [directory,meta]=newCase(c,'unmapped','sample_bound'); meta.payload.sample_count=100000001; writeMeta(directory,meta);
    reject(@()alev4.readColorBundle(directory),'aggregate sample bound'); count=count+1;
    metrics=struct('case_count',count,'exact_10000_node_boundary',true, ...
        'bounded_metadata_without_large_numeric_allocation',true);
end

function metrics=testOwnedSources(c)
    previous=warning('query','ALEV4:ColorCleanup'); cleanup=onCleanup(@()warning(previous)); %#ok<NASGU>
    warning('off','ALEV4:ColorCleanup');
    for scenario=1:3
        directory=fullfile(c.folder,sprintf('owned_source_%d',scenario)); assert(mkdir(directory));
        source=fullfile(directory,'source'); assert(mkdir(source)); names={'data.bin','source','source/a.json'};
        writeBytes(fullfile(directory,'data.bin'),uint8('owned')); writeBytes(fullfile(source,'a.json'),uint8('owned'));
        identity=alev4.colorBundleUtil('identity',directory,'directory');
        identities={alev4.colorBundleUtil('identity',fullfile(directory,'data.bin'),'regular'), ...
            alev4.colorBundleUtil('identity',source,'directory'), ...
            alev4.colorBundleUtil('identity',fullfile(source,'a.json'),'regular')};
        if scenario==1
            writeBytes(fullfile(source,'foreign'),uint8('nested foreign')); writeBytes(fullfile(directory,'foreign'),uint8('outer foreign'));
        elseif scenario==2
            relocated=fullfile(directory,'original_source'); assert(movefile(source,relocated)); assert(mkdir(source));
            writeBytes(fullfile(source,'a.json'),uint8('substituted'));
        end
        before=rng; handles=fopen('all'); alev4.colorBundleUtil('removeowned',directory,identity,names,identities);
        assert(isequal(before,rng) && isequal(handles,fopen('all')));
        if scenario==1
            assert(strcmp(fileread(fullfile(source,'foreign')),'nested foreign'));
            assert(strcmp(fileread(fullfile(directory,'foreign')),'outer foreign'));
            assert(~alev4.bundlePathExists(fullfile(source,'a.json')) && ~alev4.bundlePathExists(fullfile(directory,'data.bin')));
        elseif scenario==2
            assert(strcmp(fileread(fullfile(source,'a.json')),'substituted'));
            assert(strcmp(fileread(fullfile(relocated,'a.json')),'owned'));
            assert(~alev4.bundlePathExists(fullfile(directory,'data.bin')));
        else, assert(~alev4.bundlePathExists(directory)); end
    end
    metrics=struct('case_count',3,'nested_foreign_and_substituted_source_identity_preserved',true);
end

function base=retainBase(directory,result,meta)
    base=struct('directory',directory,'result',result,'meta',meta, ...
        'text',readBytes(fullfile(directory,'color.json')),'bytes',readBytes(fullfile(directory,'data.bin')),'source_files',{{}});
    if strcmp(meta.source_binding.kind,'bundle_observation')
        keys=fieldnames(meta.source_binding.files);
        for k=1:numel(keys)
            item=meta.source_binding.files.(keys{k});
            base.source_files{end+1}=struct('name',item.name, ...
                'bytes',readBytes(fullfile(directory,strrep(item.name,'/',filesep))));
        end
    end
end

function assertOriginals(c)
    for k=1:numel(c.originals)
        item=c.originals{k}; assert(isequal(item.bytes,readBytes(item.path)),'A source original was modified.');
    end
    keys=fieldnames(c.base);
    for k=1:numel(keys)
        base=c.base.(keys{k}); assert(isequal(base.text,readBytes(fullfile(base.directory,'color.json'))));
        assert(isequal(base.bytes,readBytes(fullfile(base.directory,'data.bin'))));
        for j=1:numel(base.source_files)
            item=base.source_files{j}; assert(isequal(item.bytes,readBytes(fullfile(base.directory,strrep(item.name,'/',filesep)))));
        end
    end
end

function name=sourceFile(meta,suffix)
    keys=fieldnames(meta.source_binding.files); matches={};
    for k=1:numel(keys)
        value=meta.source_binding.files.(keys{k}).name;
        if numel(value)>=numel(suffix) && strcmp(value(end-numel(suffix)+1:end),suffix), matches{end+1}=value; end %#ok<AGROW>
    end
    assert(numel(matches)==1); name=matches{1};
end

function meta=repairSource(meta,directory,name)
    keys=fieldnames(meta.source_binding.files); found=false;
    for k=1:numel(keys)
        if strcmp(meta.source_binding.files.(keys{k}).name,name)
            bytes=readBytes(fullfile(directory,strrep(name,'/',filesep)));
            meta.source_binding.files.(keys{k}).byte_count=numel(bytes);
            meta.source_binding.files.(keys{k}).sha256=sha256(bytes); found=true;
        end
    end
    assert(found);
end

function [directory,meta,bytes]=newCase(c,key,label)
    label=regexprep(label,'[^A-Za-z0-9_-]','_'); directory=fullfile(c.folder,['case_' label]);
    assert(~alev4.bundlePathExists(directory),['Duplicate generated case ' label]); assert(mkdir(directory));
    base=c.base.(key); meta=base.meta; bytes=base.bytes;
    writeBytes(fullfile(directory,'color.json'),base.text); writeBytes(fullfile(directory,'data.bin'),bytes);
    if ~isempty(base.source_files)
        assert(mkdir(fullfile(directory,'source')));
        for k=1:numel(base.source_files)
            item=base.source_files{k}; writeBytes(fullfile(directory,strrep(item.name,'/',filesep)),item.bytes);
        end
    end
end

function metrics = testInventory(c)
    count=0;
    for name={'data.bin','color.json'}
        directory=newCase(c,'unmapped',['missing_' name{1}]); delete(fullfile(directory,name{1}));
        reject(@()alev4.readColorBundle(directory),['missing ' name{1}]); count=count+1;
        directory=newCase(c,'unmapped',['directory_' name{1}]); delete(fullfile(directory,name{1})); assert(mkdir(fullfile(directory,name{1})));
        reject(@()alev4.readColorBundle(directory),['directory payload ' name{1}]); count=count+1;
        directory=newCase(c,'unmapped',['symlink_' name{1}]); path=fullfile(directory,name{1}); delete(path);
        makeSymlink(fullfile(c.base.unmapped.directory,name{1}),path);
        reject(@()alev4.readColorBundle(directory),['symlink payload ' name{1}]); removeLink(path); count=count+1;
        directory=newCase(c,'unmapped',['hardlink_' name{1}]); path=fullfile(directory,name{1});
        alias=fullfile(c.folder,['alias_' name{1}]); makeHardLink(path,alias);
        reject(@()alev4.readColorBundle(directory),['hardlink payload ' name{1}]); delete(alias); count=count+1;
    end
    for kind={'file','directory','dangling'}
        directory=newCase(c,'unmapped',['extra_' kind{1}]); extra=fullfile(directory,'foreign');
        switch kind{1}
            case 'file', writeBytes(extra,uint8('extra'));
            case 'directory', assert(mkdir(extra));
            case 'dangling', makeSymlink(fullfile(c.folder,'absent-target'),extra);
        end
        reject(@()alev4.readColorBundle(directory),['extra ' kind{1}]); count=count+1;
        if strcmp(kind{1},'dangling'), removeLink(extra); end
    end
    for kind={'missing','extra','nested','symlink','hardlink','source_symlink'}
        directory=newCase(c,'source_single',['source_entry_' kind{1}]);
        relative=sourceFile(c.base.source_single.meta,'.raw');
        selected=fullfile(directory,strrep(relative,'/',filesep));
        alias=fullfile(c.folder,['source_alias_' kind{1}]);
        switch kind{1}
            case 'missing', delete(selected);
            case 'extra', writeBytes(fullfile(directory,'source','foreign'),uint8('foreign'));
            case 'nested', assert(mkdir(fullfile(directory,'source','nested')));
            case 'symlink'
                delete(selected); makeSymlink(fullfile(c.base.source_single.directory,strrep(relative,'/',filesep)),selected);
            case 'hardlink', makeHardLink(selected,alias);
            case 'source_symlink'
                assert(rmdir(fullfile(directory,'source'),'s'));
                makeSymlink(fullfile(c.base.source_single.directory,'source'),fullfile(directory,'source'));
        end
        reject(@()alev4.readColorBundle(directory),['source entry ' kind{1}]); count=count+1;
        if strcmp(kind{1},'symlink'), removeLink(selected);
        elseif strcmp(kind{1},'source_symlink'), removeLink(fullfile(directory,'source'));
        elseif strcmp(kind{1},'hardlink'), delete(alias); end
    end
    directory=newCase(c,'unmapped','unexpected_source_binding'); assert(mkdir(fullfile(directory,'source')));
    reject(@()alev4.readColorBundle(directory),'source directory under in-memory binding'); count=count+1;
    metrics=struct('case_count',count,'single_link_ordinary_exact_inventory',true);
end

function metrics = testPaths(c)
    base=c.base.unmapped; parent=fullfile(c.folder,'path_checks'); assert(mkdir(parent)); count=0;
    for kind={'directory','file','symlink','dangling'}
        destination=fullfile(parent,kind{1});
        switch kind{1}
            case 'directory', assert(mkdir(destination)); writeBytes(fullfile(destination,'sentinel'),uint8('keep existing'));
            case 'file', writeBytes(destination,uint8('keep existing'));
            case 'symlink', makeSymlink(base.directory,destination);
            case 'dangling', makeSymlink(fullfile(parent,'absent'),destination);
        end
        reject(@()alev4.exportColorBundle(base.result,destination),['existing ' kind{1}]);
        assert(alev4.bundlePathExists(destination)); count=count+1;
        if strcmp(kind{1},'directory'), assert(strcmp(fileread(fullfile(destination,'sentinel')),'keep existing'));
        elseif strcmp(kind{1},'file'), assert(strcmp(fileread(destination),'keep existing'));
        else, assert(isSymlink(destination)); removeLink(destination); end
    end
    aliases={[base.directory filesep], [c.folder filesep '.' filesep 'unmapped'], ...
        [c.folder filesep 'absent' filesep '..' filesep 'unmapped'], [c.folder filesep filesep 'unmapped']};
    for k=1:numel(aliases)
        reject(@()alev4.readColorBundle(aliases{k}),'noncanonical read path');
        reject(@()alev4.exportColorBundle(base.result,aliases{k}),'noncanonical export path'); count=count+2;
    end
    link=fullfile(parent,'ancestor'); makeSymlink(c.folder,link);
    reject(@()alev4.readColorBundle(fullfile(link,'unmapped')),'symlink read ancestor');
    reject(@()alev4.exportColorBundle(base.result,fullfile(link,'future_bundle')),'symlink export ancestor'); removeLink(link);
    reject(@()alev4.exportColorBundle(base.result,fullfile(parent,'absent','child')),'missing parent');
    assert(isequal(readBytes(fullfile(base.directory,'data.bin')),base.bytes));
    count=count+3;
    for key={'single','dual'}
        source=c.sources.(key{1}); destination=source.descriptor.path;
        reject(@()alev4.exportColorBundle(source.result,destination,source.descriptor),'source basename alias');
        assert(~alev4.bundlePathExists(destination)); count=count+1;
    end
    for key={'spatial','structured','structured_spatial'}
        source=c.sources.(key{1}); destination=fullfile(source.descriptor.path,'nested_color');
        reject(@()alev4.exportColorBundle(source.result,destination,source.descriptor),'destination inside original directory');
        assert(~alev4.bundlePathExists(destination)); count=count+1;
    end
    metrics=struct('case_count',count,'existing_bytes_preserved',true,'source_alias_and_nested_destination_rejected',true);
end

function metrics = testRngRepeat(c)
    rng(6842,'twister'); before=rng; handles=fopen('all'); base=c.base.mapped;
    a=fullfile(c.folder,'repeat_a'); b=base.directory;
    alev4.exportColorBundle(base.result,a); assert(isequal(before,rng));
    rand(1,7); randn(1,11); changed=rng;
    for name={'data.bin','color.json'}
        left=fullfile(a,name{1}); right=fullfile(b,name{1});
        assert(isequal(readBytes(left),readBytes(right))); assertDistinct(left,right);
    end
    alev4.readColorBundle(a); assert(isequal(changed,rng));
    reject(@()alev4.exportColorBundle(base.result,a),'repeat refuses existing');
    reject(@()alev4.readColorBundle(fullfile(c.folder,'absent_bundle')),'RNG read failure');
    assert(isequal(changed,rng) && isequal(handles,fopen('all')));
    metrics=struct('case_count',4,'caller_uniform_normal_states_preserved',true,'repeat_bytes_equal_independent_identities',true);
end

function metrics = testStageCollisions(c)
    [scope,guard]=faultScope(c,'stage_collisions'); %#ok<NASGU>
    global alev4_p5_fault;
    base=c.base.unmapped.result; stage=[scope.base '.color-stage']; count=0;
    for kind={'directory','file','symlink','dangling'}
        switch kind{1}
            case 'directory', assert(mkdir(stage)); writeBytes(fullfile(stage,'sentinel'),uint8('preexisting stage'));
            case 'file', writeBytes(stage,uint8('preexisting stage'));
            case 'symlink', makeSymlink(c.base.unmapped.directory,stage);
            case 'dangling', makeSymlink(fullfile(scope.parent,'absent'),stage);
        end
        destination=fullfile(scope.parent,['target_' kind{1}]);
        reject(@()alev4.exportColorBundle(base,destination),['stage collision ' kind{1}]);
        assert(alev4.bundlePathExists(stage) && ~alev4.bundlePathExists(destination));
        switch kind{1}
            case 'directory', assert(strcmp(fileread(fullfile(stage,'sentinel')),'preexisting stage')); assert(rmdir(stage,'s'));
            case 'file', assert(strcmp(fileread(stage),'preexisting stage')); delete(stage);
            otherwise, assert(isSymlink(stage)); removeLink(stage);
        end
        count=count+1;
    end
    alev4_p5_fault.mode='ambiguous_mkdir'; destination=fullfile(scope.parent,'ambiguous');
    reject(@()alev4.exportColorBundle(base,destination),'ambiguous successful mkdir');
    assert(strcmp(fileread(fullfile(stage,'foreign')),'foreign creation'));
    assert(isequal(namesOf(stage),{'foreign'}) && ~alev4.bundlePathExists(destination));
    assert(rmdir(stage,'s')); count=count+1;
    alev4_p5_fault.mode='none'; destination=fullfile(scope.parent,'control');
    alev4.exportColorBundle(base,destination); assert(isequal(alev4.readColorBundle(destination),base));
    assert(~alev4.bundlePathExists(stage));
    metrics=struct('case_count',count+1,'preexisting_stages_and_ambiguous_creation_preserved',true);
end

function metrics = testMidwrite(c)
    [scope,guard]=faultScope(c,'midwrite'); %#ok<NASGU>
    global alev4_p5_fault;
    modes={'short_payload','throw_payload','short_manifest','throw_manifest', ...
        'payload_foreign','manifest_replaced'};
    for k=1:numel(modes)
        alev4_p5_fault.mode=modes{k}; alev4_p5_fault.hits=0;
        destination=fullfile(scope.parent,['target_' modes{k}]); stage=[scope.base '.color-stage'];
        if strncmp(modes{k},'short_',6), identifier='ALEV4:ColorWrite';
        else, identifier='ALEV4:InjectedArtifactWrite'; end
        reject(@()alev4.exportColorBundle(c.base.unmapped.result,destination),modes{k},identifier);
        assert(alev4_p5_fault.hits==1 && ~alev4.bundlePathExists(destination));
        assert(strcmp(fileread(fullfile(scope.parent,'sentinel')),'preserve parent'));
        if strcmp(modes{k},'payload_foreign')
            assert(isequal(namesOf(stage),{'foreign'})); assert(strcmp(fileread(fullfile(stage,'foreign')),'preserve foreign'));
            assert(rmdir(stage,'s'));
        elseif strcmp(modes{k},'manifest_replaced')
            assert(isequal(namesOf(stage),{'color.json'}));
            assert(strcmp(fileread(fullfile(stage,'color.json')),'preserve replacement'));
            assert(rmdir(stage,'s')); delete(alev4_p5_fault.relocated);
        else, assert(~alev4.bundlePathExists(stage),[modes{k} ' left an owned stage.']); end
    end
    source=c.sources.single;
    for mode={'payload_foreign','source_foreign'}
        alev4_p5_fault.mode=mode{1}; alev4_p5_fault.hits=0;
        warning('error','ALEV4:ColorCleanup');
        destination=fullfile(scope.parent,['cleanup_warning_as_error_' mode{1}]);
        if strcmp(mode{1},'source_foreign')
            action=@()alev4.exportColorBundle(source.result,destination,source.descriptor);
        else, action=@()alev4.exportColorBundle(c.base.unmapped.result,destination); end
        reject(action,['cleanup warning preserves original exception ' mode{1}], ...
            'ALEV4:InjectedArtifactWrite');
        warning('off','ALEV4:ColorCleanup');
        assert(alev4_p5_fault.hits==1 && ~alev4.bundlePathExists(destination));
        assert(strcmp(fileread(fullfile(scope.parent,'sentinel')),'preserve parent'));
        if strcmp(mode{1},'source_foreign')
            assert(isequal(namesOf(stage),{'source'}) && isequal(namesOf(fullfile(stage,'source')),{'foreign'}));
            assert(strcmp(fileread(fullfile(stage,'source','foreign')),'preserve nested foreign'));
        else
            assert(isequal(namesOf(stage),{'foreign'}));
            assert(strcmp(fileread(fullfile(stage,'foreign')),'preserve foreign'));
        end
        assert(rmdir(stage,'s'));
    end
    count=numel(modes)+2;
    for mode={'short_source','throw_source','source_foreign','manifest_source_foreign'}
        alev4_p5_fault.mode=mode{1}; alev4_p5_fault.hits=0;
        destination=fullfile(scope.parent,['target_' mode{1}]);
        if strcmp(mode{1},'short_source'), identifier='ALEV4:InvalidColorSource';
        else, identifier='ALEV4:InjectedArtifactWrite'; end
        reject(@()alev4.exportColorBundle(source.result,destination,source.descriptor),mode{1},identifier);
        assert(alev4_p5_fault.hits==1 && ~alev4.bundlePathExists(destination));
        if any(strcmp(mode{1},{'source_foreign','manifest_source_foreign'}))
            assert(isequal(namesOf(stage),{'source'}) && isequal(namesOf(fullfile(stage,'source')),{'foreign'}));
            assert(strcmp(fileread(fullfile(stage,'source','foreign')),'preserve nested foreign'));
            assert(rmdir(stage,'s'));
        else, assert(~alev4.bundlePathExists(stage)); end
        count=count+1;
    end
    metrics=struct('case_count',count,'injection_modes',{[modes {'short_source','throw_source','source_foreign','manifest_source_foreign'}]},'only_recorded_owned_files_removed',true, ...
        'cleanup_warning_cannot_hide_original_error',true);
end

function metrics = testPublication(c)
    [scope,guard]=faultScope(c,'publication'); %#ok<NASGU>
    global alev4_p5_fault;
    modes={'publish_fail','publish_foreign','publish_replace','publish_nested','publish_identity','publish_postrename'};
    for k=1:numel(modes)
        alev4_p5_fault.mode=modes{k}; alev4_p5_fault.hits=0;
        destination=fullfile(scope.parent,['target_' modes{k}]); stage=[scope.base '.color-stage'];
        if strcmp(modes{k},'publish_postrename'), identifier='ALEV4:InvalidColorBundle';
        else, identifier='ALEV4:ColorWrite'; end
        reject(@()alev4.exportColorBundle(c.base.unmapped.result,destination),modes{k},identifier);
        assert(alev4_p5_fault.hits==1 && strcmp(fileread(fullfile(scope.parent,'sentinel')),'preserve parent'));
        switch modes{k}
            case 'publish_fail'
                assert(~alev4.bundlePathExists(stage) && ~alev4.bundlePathExists(destination));
            case 'publish_foreign'
                assert(isequal(namesOf(stage),{'foreign'})); assert(strcmp(fileread(fullfile(stage,'foreign')),'preserve foreign'));
                assert(rmdir(stage,'s'));
            case 'publish_replace'
                assert(isequal(namesOf(stage),{'data.bin'})); assert(strcmp(fileread(fullfile(stage,'data.bin')),'preserve replacement'));
                assert(rmdir(stage,'s')); delete(alev4_p5_fault.relocated);
            case 'publish_nested'
                assert(~alev4.bundlePathExists(stage)); assert(isequal(namesOf(destination),{'racer'}));
                assert(strcmp(fileread(fullfile(destination,'racer')),'preserve racer'));
            case 'publish_identity'
                assert(~alev4.bundlePathExists(stage)); assert(isequal(namesOf(destination),{'foreign'}));
                assert(strcmp(fileread(fullfile(destination,'foreign')),'preserve directory replacement'));
                assert(exist(alev4_p5_fault.relocated,'dir')==7); assert(rmdir(alev4_p5_fault.relocated,'s'));
            case 'publish_postrename'
                assert(~alev4.bundlePathExists(stage)); assert(isequal(namesOf(destination),{'foreign'}));
                assert(strcmp(fileread(fullfile(destination,'foreign')),'preserve after rename'));
        end
    end
    metrics=struct('case_count',numel(modes),'injection_modes',{modes},'foreign_and_replaced_file_or_directory_preserved',true);
end

function metrics = testCloseFailures(c)
    [scope,guard]=faultScope(c,'close_failures'); %#ok<NASGU>
    global alev4_p5_fault;
    alev4_p5_fault.mode='close_failure'; count=0;
    for target={'data.bin','color.json'}
        alev4_p5_fault.close_target=fullfile([scope.base '.color-stage'],target{1}); alev4_p5_fault.hits=0;
        destination=fullfile(scope.parent,['write_' target{1}]);
        reject(@()alev4.exportColorBundle(c.base.unmapped.result,destination),['write close ' target{1}]);
        assert(alev4_p5_fault.hits==1 && ~alev4.bundlePathExists(destination));
        assert(~alev4.bundlePathExists([scope.base '.color-stage'])); count=count+1;
    end
    for target={'data.bin','color.json'}
        alev4_p5_fault.close_target=fullfile(c.base.unmapped.directory,target{1}); alev4_p5_fault.hits=0;
        reject(@()alev4.readColorBundle(c.base.unmapped.directory),['read close ' target{1}]);
        assert(alev4_p5_fault.hits==1); count=count+1;
    end
    source=c.sources.single; relative=sourceFile(c.base.source_single.meta,'.json');
    alev4_p5_fault.close_target=fullfile([scope.base '.color-stage'],strrep(relative,'/',filesep));
    alev4_p5_fault.hits=0; destination=fullfile(scope.parent,'source_copy_close');
    reject(@()alev4.exportColorBundle(source.result,destination,source.descriptor),'source copy close');
    assert(alev4_p5_fault.hits==1 && ~alev4.bundlePathExists(destination));
    assert(~alev4.bundlePathExists([scope.base '.color-stage'])); count=count+1;
    alev4_p5_fault.close_target=fullfile(c.base.source_single.directory,strrep(relative,'/',filesep));
    alev4_p5_fault.hits=0;
    reject(@()alev4.readColorBundle(c.base.source_single.directory),'source original read close');
    assert(alev4_p5_fault.hits==1); count=count+1;
    metrics=struct('case_count',count,'file_handles_and_rng_restored',true);
end

function [endpoint,samples,leaves] = auditTree(node,value,path,bytes,offset)
    samples=0; leaves=0; endpoint=offset;
    if isstruct(value)
        assert(strcmp(node.kind,'struct') && isequal(fieldnames(node.fields),fieldnames(value)));
        names=fieldnames(value);
        for k=1:numel(names)
            [endpoint,n,l]=auditTree(node.fields.(names{k}),value.(names{k}),[path '.' names{k}],bytes,endpoint);
            samples=samples+n; leaves=leaves+l;
        end
    elseif iscell(value)
        assert(strcmp(node.kind,'cell') && isequal(node.shape,size(value)));
        names=fieldnames(node.items);
        for k=1:numel(value)
            key=sprintf('i%06d',k); assert(strcmp(names{k},key));
            [endpoint,n,l]=auditTree(node.items.(key),value{k},[path '.' key],bytes,endpoint);
            samples=samples+n; leaves=leaves+l;
        end
    elseif ischar(value)
        assert(strcmp(node.kind,'char') && isequal(node.shape,size(value)) && isequal(node.value,value));
    else
        assert(strcmp(node.kind,'numeric') && strcmp(node.class,class(value)) && isequal(node.shape,size(value)));
        expected=nativeBytes(value); assert(node.offset==offset && node.byte_count==numel(expected));
        assert(isequal(segment(bytes,node),expected),['Independent payload mismatch: ' path]);
        endpoint=offset+numel(expected); samples=numel(value); leaves=1;
    end
end

function assertNativeSame(expected,actual)
    assert(strcmp(class(expected),class(actual)) && isequal(size(expected),size(actual)), ...
        'Native roundtrip changed a class or shape.');
    if isstruct(expected)
        names=fieldnames(expected); assert(isequal(names,fieldnames(actual)),'Native roundtrip changed field order.');
        for k=1:numel(names), assertNativeSame(expected.(names{k}),actual.(names{k})); end
    elseif iscell(expected)
        for k=1:numel(expected), assertNativeSame(expected{k},actual{k}); end
    elseif isa(expected,'double')
        assert(isequal(num2hex(expected(:)),num2hex(actual(:))),'Native roundtrip changed binary64 bits.');
    else, assert(isequal(expected,actual),'Native roundtrip changed a value.'); end
end

function rejectPatched(c,key,label,path,value)
    [directory,meta,bytes]=newCase(c,key,label); node=getNode(meta,path); replacement=nativeBytes(value);
    assert(numel(replacement)==node.byte_count && isequal(size(value),node.shape) && strcmp(class(value),node.class));
    bytes(node.offset+(1:node.byte_count))=replacement;
    writePayload(directory,meta,bytes); reject(@()alev4.readColorBundle(directory),label);
end

function directory = writeNativeUnchecked(c,key,label,result)
% Independent traversal emits modified native values without invoking either
% production exporter or encoder, so semantic rejection is a reader gate.
    [directory,meta]=newCase(c,key,label); bytes=zeros(0,1,'uint8'); samples=0;
    [meta.result,bytes,samples]=rewriteNative(meta.result,result,bytes,samples);
    meta.payload.byte_count=numel(bytes); meta.payload.sample_count=samples;
    writePayload(directory,meta,bytes);
end

function [node,bytes,samples] = rewriteNative(node,value,bytes,samples)
    if isstruct(value)
        names=fieldnames(value);
        for k=1:numel(names), [node.fields.(names{k}),bytes,samples]=rewriteNative(node.fields.(names{k}),value.(names{k}),bytes,samples); end
    elseif iscell(value)
        for k=1:numel(value), key=sprintf('i%06d',k); [node.items.(key),bytes,samples]=rewriteNative(node.items.(key),value{k},bytes,samples); end
    elseif ischar(value), node.shape=size(value); node.value=value;
    else
        node.offset=numel(bytes); node.shape=size(value); node.class=class(value); encoded=nativeBytes(value);
        node.byte_count=numel(encoded); bytes=[bytes;encoded]; samples=samples+numel(value); %#ok<AGROW>
    end
end

function value = getNative(value,path)
    names=strsplit(path,'.'); for k=1:numel(names), value=value.(names{k}); end
end

function result = setNative(result,path,value)
    names=strsplit(path,'.'); name=names{1};
    if numel(names)==1, result.(name)=value;
    else, result.(name)=setNative(result.(name),strjoin(names(2:end),'.'),value); end
end

function node = getNode(meta,path)
    node=meta.result; if isempty(path), return; end
    names=strsplit(path,'.'); for k=1:numel(names), node=node.fields.(names{k}); end
end

function meta = setNode(meta,path,node)
    if isempty(path), meta.result=node; return; end
    names=strsplit(path,'.'); wire='result';
    for k=1:numel(names), wire=[wire '.fields.' names{k}]; end %#ok<AGROW>
    meta=setNative(meta,wire,node);
end

function bytes = nativeBytes(value)
    widths=struct('double',8,'uint16',2,'logical',1); cls=class(value);
    bytes=zeros(numel(value)*widths.(cls),1,'uint8'); offset=0;
    for row=1:size(value,1)
        for column=1:size(value,2)
            for band=1:size(value,3)
                encoded=scalarBytes(value(row,column,band),cls);
                bytes(offset+(1:numel(encoded)))=encoded; offset=offset+numel(encoded);
            end
        end
    end
end

function bytes = scalarBytes(value,cls)
    if strcmp(cls,'double')
        word=num2hex(value); bytes=zeros(8,1,'uint8');
        for k=1:8, start=17-2*k; bytes(k)=uint8(hex2dec(word(start:start+1))); end
    elseif strcmp(cls,'uint16'), bytes=uint8([mod(double(value),256);floor(double(value)/256)]);
    else, bytes=uint8(value); end
end

function bytes = segment(payload,node)
    bytes=payload(node.offset+(1:node.byte_count)); bytes=bytes(:);
end

function meta = wireManifest(directory)
    meta=alev4.spatialDecodeJson(native2unicode(readBytes(fullfile(directory,'color.json')).','UTF-8'));
end

function writePayload(directory,meta,bytes)
    meta.payload.sha256=sha256(bytes); writeBytes(fullfile(directory,'data.bin'),bytes); writeMeta(directory,meta);
end

function writeMeta(directory,meta)
% The wire tree contains only exact bounded integers, booleans and strings.
% A separate native JSON encoder avoids testing the producer against itself.
    writeBytes(fullfile(directory,'color.json'),unicode2native([jsonencode(meta) sprintf('\n')],'UTF-8'));
end

function digest = sha256(bytes)
    if exist('hash','builtin'), digest=lower(hash('sha256',char(bytes(:).')));
    elseif (exist('usejava','builtin') || exist('usejava','file')) && usejava('jvm')
        md=javaMethod('getInstance','java.security.MessageDigest','SHA-256'); md.update(typecast(uint8(bytes(:)),'int8'));
        raw=typecast(int8(md.digest()),'uint8'); digest=lower(reshape(dec2hex(raw,2).',1,[]));
    else, error('ALEV4:TestFilesystemCapability','SHA-256 tests require Octave hash or a JVM.'); end
end

function reject(action,label,identifier)
    if nargin<3, identifier=''; end
    state=rng; handles=fopen('all'); caught=false;
    try, action(); catch err
        % As in Phase 3, Octave can reject invalid UTF-8 in its native
        % converter before the schema check, with an empty identifier.
        native_utf8=strcmp(label,'invalid UTF-8') && isempty(err.identifier) && ...
            ~isempty(strfind(err.message,'native2unicode')); %#ok<STREMP>
        caught=true; assert(strncmp(err.identifier,'ALEV4:',6) || native_utf8, ...
            ['Unexpected error in ' label ': ' err.identifier ': ' err.message]);
        if ~isempty(identifier), assert(strcmp(err.identifier,identifier), ...
            ['Original error changed in ' label ': ' err.identifier]); end
    end
    assert(caught,['Expected rejection: ' label]);
    assert(isequal(state,rng),['Caller RNG changed on ' label]);
    assert(isequal(handles,fopen('all')),['File handles leaked on ' label]);
end

function bytes = readBytes(path)
    fid=fopen(path,'rb'); assert(fid>=0); guard=onCleanup(@()closeQuietly(fid)); %#ok<NASGU>
    bytes=fread(fid,Inf,'*uint8'); [message,status]=ferror(fid); assert(status==0,message); assert(fclose(fid)==0);
end

function writeBytes(path,bytes)
    fid=fopen(path,'wb'); assert(fid>=0); guard=onCleanup(@()closeQuietly(fid)); %#ok<NASGU>
    assert(fwrite(fid,bytes,'uint8')==numel(bytes)); assert(fclose(fid)==0);
end

function closeQuietly(fid)
    try, fclose(fid); catch, end
end

function names = namesOf(directory)
    entries=dir(directory); names={entries.name}; names=sort(names(~ismember(names,{'.','..'})));
end

function [folder,guard] = ownFolder()
    folder=tempname(); assert(mkdir(folder)); marker=fullfile(folder,'.phase5-artifacts-owned');
    writeBytes(marker,uint8('phase5-artifacts-test')); guard=onCleanup(@()removeTestFolder(folder,marker));
end

function removeTestFolder(folder,marker)
    if exist(folder,'dir')==7 && exist(marker,'file')==2 && strcmp(fileread(marker),'phase5-artifacts-test')
        [ok,message]=rmdir(folder,'s'); assert(ok,message);
    end
end

function makeSymlink(source,destination)
    if exist('symlink','builtin') || exist('symlink','file'), [status,message]=symlink(source,destination); assert(status==0,message);
    elseif (exist('usejava','builtin') || exist('usejava','file')) && usejava('jvm')
        from=javaObject('java.io.File',source); to=javaObject('java.io.File',destination);
        javaMethod('createSymbolicLink','java.nio.file.Files',to.toPath(),from.toPath(),javaArray('java.nio.file.attribute.FileAttribute',0));
    else, error('ALEV4:TestFilesystemCapability','Native artifact tests require symlink support.'); end
end

function makeHardLink(source,destination)
    if exist('link','builtin') || exist('link','file'), [status,message]=link(source,destination); assert(status==0,message);
    elseif (exist('usejava','builtin') || exist('usejava','file')) && usejava('jvm')
        from=javaObject('java.io.File',source); to=javaObject('java.io.File',destination);
        javaMethod('createLink','java.nio.file.Files',to.toPath(),from.toPath());
    else, error('ALEV4:TestFilesystemCapability','Native artifact tests require hardlink support.'); end
end

function yes = isSymlink(path)
    if exist('lstat','builtin') || exist('lstat','file'), [info,status]=lstat(path); yes=status==0 && info.modestr(1)=='l';
    else, file=javaObject('java.io.File',path); yes=javaMethod('isSymbolicLink','java.nio.file.Files',file.toPath()); end
end

function removeLink(path)
    if exist('unlink','builtin') || exist('unlink','file'), [status,message]=unlink(path); assert(status==0,message);
    else, file=javaObject('java.io.File',path); javaMethod('delete','java.nio.file.Files',file.toPath()); end
end

function assertDistinct(left,right)
    if exist('lstat','builtin') || exist('lstat','file')
        [a,sa]=lstat(left); [b,sb]=lstat(right); assert(sa==0 && sb==0 && (a.dev~=b.dev || a.ino~=b.ino));
    else
        a=javaObject('java.io.File',left); b=javaObject('java.io.File',right);
        assert(~javaMethod('isSameFile','java.nio.file.Files',a.toPath(),b.toPath()));
    end
end

function [scope,guard] = faultScope(c,label)
    global alev4_p5_fault;
    parent=fullfile(c.folder,['fault_' label]); assert(mkdir(parent));
    writeBytes(fullfile(parent,'sentinel'),uint8('preserve parent'));
    shadow=fullfile(parent,'shadow'); assert(mkdir(shadow));
    previous_path=path; previous_warning=warning('query','all');
    alev4_p5_fault=struct('parent',parent,'base',fullfile(parent,'owned_stage'),'mode','none','hits',0, ...
        'counter',0,'mkdir',@mkdir,'movefile',@movefile,'relocated',fullfile(parent,'relocated'), ...
        'close_target','');
    scope=struct('parent',parent,'base',alev4_p5_fault.base);
    sources=faultSources(); names=fieldnames(sources);
    for k=1:numel(names), writeBytes(fullfile(shadow,[names{k} '.m']),uint8(sprintf(sources.(names{k})))); end
    guard=onCleanup(@()restoreFaultScope(previous_path,previous_warning));
    warning('off','Octave:shadowed-function'); warning('off','ALEV4:ColorCleanup');
    addpath(shadow,'-begin'); clear tempname mkdir movefile fwrite fclose;
    for k=1:numel(names), assert(strcmp(which(names{k}),fullfile(shadow,[names{k} '.m']))); end
end

function sources = faultSources()
    sources=struct();
    sources.tempname=[ ...
        'function name=tempname(varargin)\n' ...
        'global alev4_p5_fault;\n' ...
        'if nargin>=1 && strcmp(varargin{1},alev4_p5_fault.parent), name=alev4_p5_fault.base; return; end\n' ...
        'if nargin>=1, parent=varargin{1}; else, parent=alev4_p5_fault.parent; end\n' ...
        'while true, alev4_p5_fault.counter=alev4_p5_fault.counter+1;\n' ...
        'name=fullfile(parent,sprintf(''p5-internal-%%d'',alev4_p5_fault.counter));\n' ...
        'if ~alev4.bundlePathExists(name), return; end; end\nend\n'];
    sources.mkdir=[ ...
        'function [ok,message,messageid]=mkdir(varargin)\n' ...
        'global alev4_p5_fault; [ok,message,messageid]=alev4_p5_fault.mkdir(varargin{:});\n' ...
        'if strcmp(alev4_p5_fault.mode,''ambiguous_mkdir'') && nargin==1 && strcmp(varargin{1},[alev4_p5_fault.base ''.color-stage''])\n' ...
        'fid=fopen(fullfile(varargin{1},''foreign''),''wb''); builtin(''fwrite'',fid,uint8(''foreign creation''),''uint8''); builtin(''fclose'',fid);\n' ...
        'message=''directory exists''; messageid=''mkdir''; end\nend\n'];
    sources.fwrite=[ ...
        'function count=fwrite(fid,data,varargin)\n' ...
        'global alev4_p5_fault; name=fopen(fid); stage=[alev4_p5_fault.base ''.color-stage'']; mode=alev4_p5_fault.mode;\n' ...
        'payload=strcmp(name,fullfile(stage,''data.bin'')); manifest=strcmp(name,fullfile(stage,''color.json''));\n' ...
        'source_prefix=[fullfile(stage,''source'') filesep]; source=strncmp(name,source_prefix,numel(source_prefix));\n' ...
        'fire=alev4_p5_fault.hits==0 && ((payload && any(strcmp(mode,{''short_payload'',''throw_payload'',''payload_foreign''}))) || (manifest && any(strcmp(mode,{''short_manifest'',''throw_manifest'',''manifest_replaced'',''manifest_source_foreign''}))) || (source && any(strcmp(mode,{''short_source'',''throw_source'',''source_foreign''}))));\n' ...
        'if ~fire, count=builtin(''fwrite'',fid,data,varargin{:}); return; end\n' ...
        'alev4_p5_fault.hits=alev4_p5_fault.hits+1; rand(1,3); randn(1,5);\n' ...
        'if any(strcmp(mode,{''short_payload'',''short_manifest'',''short_source''})), count=builtin(''fwrite'',fid,data(1:max(0,numel(data)-1)),varargin{:}); return; end\n' ...
        'if strcmp(mode,''payload_foreign''), other=fopen(fullfile(stage,''foreign''),''wb''); builtin(''fwrite'',other,uint8(''preserve foreign''),''uint8''); builtin(''fclose'',other); end\n' ...
        'if any(strcmp(mode,{''source_foreign'',''manifest_source_foreign''})), other=fopen(fullfile(stage,''source'',''foreign''),''wb''); builtin(''fwrite'',other,uint8(''preserve nested foreign''),''uint8''); builtin(''fclose'',other); end\n' ...
        'if strcmp(mode,''manifest_replaced''), [ok,message]=alev4_p5_fault.movefile(name,alev4_p5_fault.relocated); assert(ok,message); other=fopen(name,''wb''); builtin(''fwrite'',other,uint8(''preserve replacement''),''uint8''); builtin(''fclose'',other); end\n' ...
        'error(''ALEV4:InjectedArtifactWrite'',''Injected owned temporary write failure.'');\nend\n'];
    sources.movefile=[ ...
        'function [ok,message]=movefile(source,destination,varargin)\n' ...
        'global alev4_p5_fault; mode=alev4_p5_fault.mode;\n' ...
        'if ~strcmp(source,[alev4_p5_fault.base ''.color-stage'']) || ~strncmp(mode,''publish_'',8), [ok,message]=alev4_p5_fault.movefile(source,destination,varargin{:}); return; end\n' ...
        'alev4_p5_fault.hits=alev4_p5_fault.hits+1; rand(1,3); randn(1,5); ok=false; message=''injected publication failure'';\n' ...
        'if strcmp(mode,''publish_foreign''), name=fullfile(source,''foreign''); value=''preserve foreign'';\n' ...
        'elseif strcmp(mode,''publish_replace''), name=fullfile(source,''data.bin''); [done,msg]=alev4_p5_fault.movefile(name,alev4_p5_fault.relocated); assert(done,msg); value=''preserve replacement'';\n' ...
        'elseif strcmp(mode,''publish_nested''), [done,msg]=alev4_p5_fault.mkdir(destination); assert(done,msg); name=fullfile(destination,''racer''); value=''preserve racer'';\n' ...
        'elseif strcmp(mode,''publish_identity''), [done,msg]=alev4_p5_fault.movefile(source,alev4_p5_fault.relocated); assert(done,msg); [done,msg]=alev4_p5_fault.mkdir(destination); assert(done,msg); name=fullfile(destination,''foreign''); value=''preserve directory replacement'';\n' ...
        'elseif strcmp(mode,''publish_postrename''), [done,msg]=alev4_p5_fault.movefile(source,destination); assert(done,msg); name=fullfile(destination,''foreign''); value=''preserve after rename'';\n' ...
        'else, return; end\n' ...
        'fid=fopen(name,''wb''); builtin(''fwrite'',fid,uint8(value),''uint8''); builtin(''fclose'',fid);\n' ...
        'if strcmp(mode,''publish_nested''), [~,stem,ext]=fileparts(source); [ok,message]=alev4_p5_fault.movefile(source,fullfile(destination,[stem ext]));\n' ...
        'elseif any(strcmp(mode,{''publish_identity'',''publish_postrename''})), ok=true; message=''''; end\nend\n'];
    sources.fclose=[ ...
        'function status=fclose(fid)\n' ...
        'global alev4_p5_fault; name=''''; try, name=fopen(fid); catch, end\n' ...
        'status=builtin(''fclose'',fid);\n' ...
        'if strcmp(alev4_p5_fault.mode,''close_failure'') && strcmp(name,alev4_p5_fault.close_target) && alev4_p5_fault.hits==0\n' ...
        'alev4_p5_fault.hits=alev4_p5_fault.hits+1; status=-1; end\nend\n'];
end

function restoreFaultScope(previous_path,previous_warning)
    path(previous_path); clear tempname mkdir movefile fwrite fclose;
    warning(previous_warning); clear global alev4_p5_fault;
end
