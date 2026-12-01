function report = test_phase5_preview()
%TEST_PHASE5_PREVIEW Independent display conversion and explicit policy checks.
    before = rng; guard = onCleanup(@()rng(before)); %#ok<NASGU>
    names = {'neutral_srgb_anchors', 'independent_awg4_xyz_srgb_color', ...
        'explicit_exposure_and_clipping', 'signed_linear_values_only_clip_in_preview', ...
        'unmapped_domain_requires_explicit_assumption', ...
        'camera_preview_selects_camera_stage', 'unusable_contributor_visualization', ...
        'known_physical_invalidity_visualization', 'unknown_physical_state_retained', ...
        'strict_option_validation', 'finite_exposure_boundaries_and_overflow', ...
        'scientific_result_and_rng_unchanged', 'preview_metadata_and_source_identity'};
    results = cell(1,numel(names));
    results{1} = testAnchors();
    results{2} = testIndependentColor();
    results{3} = testExposure();
    results{4} = testSigned();
    results{5} = testUnmapped();
    results{6} = testStageSelection();
    results{7} = testUnusable();
    results{8} = testSaturation();
    results{9} = testUnknown();
    results{10} = testOptions();
    results{11} = testNumeric();
    results{12} = testState();
    results{13} = testMetadata();
    tests = repmat(struct('name','','status','passed','passed',true),1,numel(names));
    for k=1:numel(names), tests(k).name=names{k}; end
    report = struct('suite','phase5_preview','status','passed','passed',true, ...
        'test_count',numel(names),'tests',tests,'metrics',struct('case_counts',[results{:}]));
    fprintf('PASS: Phase 5 display preview, %d groups.\n',numel(names));
end

function count=testAnchors()
    values=[0 0.001 0.003 0.01 0.18 0.5 1];
    expected=uint8([0 3 10 25 118 188 255]);
    for k=1:numel(values)
        r=fixture(repmat(values(k),1,3),true,true);
        p=alev4.renderColorPreview(r);
        assert(all(p.rgb(:)==expected(k)) && p.invalid_pixel_count==0);
    end
    count=numel(values);
end

function count=testIndependentColor()
    vectors=[0.18 0.25 0.5; 0.8 0.1 0.2; 0.03 0.6 0.05; 0.1 0.2 0.9];
    for k=1:size(vectors,1)
        r=fixture(vectors(k,:),true,true);
        p=alev4.renderColorPreview(r);
        expected=referenceDisplay(vectors(k,:),0);
        for channel=1:3, assert(all(all(p.rgb(:,:,channel)==expected(channel)))); end
    end
    count=size(vectors,1);
end

function count=testExposure()
    r=fixture([0.18 0.18 0.18],true,true);
    for stops=[-2 -1 0 1 2]
        p=alev4.renderColorPreview(r,struct('exposure_stops',stops));
        expected=referenceDisplay([0.18 0.18 0.18],stops);
        assert(all(p.rgb(:)==expected(1)) && p.exposure_stops==stops);
    end
    p=alev4.renderColorPreview(r,struct('exposure_stops',4));
    assert(all(p.rgb(:)==255) && p.high_clipped_component_count==12);
    count=6;
end

function count=testSigned()
    r=fixture([-0.1 -0.1 -0.1],true,true); saved=r;
    p=alev4.renderColorPreview(r);
    assert(all(p.rgb(:)==0) && p.low_clipped_component_count==12);
    assert(all(r.awg4.rgb(:)<0) && isequal(r,saved));
    count=1;
end

function count=testUnmapped()
    r=fixture([0.18 0.18 0.18],false,true);
    rejects(@()alev4.renderColorPreview(r),'ALEV4:PreviewNeedsColorDomain');
    p=alev4.renderColorPreview(r,struct('input_domain','camera_rgb_as_linear_srgb'));
    assert(all(p.rgb(:)==118));
    assert(strcmp(p.source_domain,'camera_rgb_as_linear_srgb'));
    count=2;
end

function count=testStageSelection()
    r=fixture([0.18 0.18 0.18],true,true);
    profile=r.profile; profile.mapping.white_balance_gains=[2 1 1];
    r=alev4.developSyntheticRaw(observation([0.18 0.18 0.18],true),profile,r.normalized.configuration);
    awg=alev4.renderColorPreview(r);
    camera=alev4.renderColorPreview(r,struct('input_domain','camera_rgb_as_linear_srgb'));
    assert(all(camera.rgb(:)==118) && ~isequal(camera.rgb,awg.rgb));
    count=1;
end

function count=testUnusable()
    r=fixture([0.18 0.18 0.18],false,true);
    source=observation([0.18 0.18 0.18],true); source.raw_dn(1,1)=0;
    r=alev4.developSyntheticRaw(source,r.profile,r.normalized.configuration);
    p=alev4.renderColorPreview(r,struct('input_domain','camera_rgb_as_linear_srgb', ...
        'invalid_rgb',[0 1 0]));
    assert(p.invalid_pixel_count==4 && p.unknown_reconstruction_pixel_count==0);
    assert(all(all(p.rgb(:,:,1)==0)) && all(all(p.rgb(:,:,2)==255)) && all(all(p.rgb(:,:,3)==0)));
    count=1;
end

function count=testSaturation()
    r=fixture([0.18 0.18 0.18],true,true);
    source=observation([0.18 0.18 0.18],true); source.full_well_saturated(2,2)=true;
    r=alev4.developSyntheticRaw(source,r.profile,r.normalized.configuration);
    p=alev4.renderColorPreview(r);
    assert(p.invalid_pixel_count==4 && all(all(p.rgb(:,:,1)==255)) && ...
        all(all(p.rgb(:,:,2)==0)) && all(all(p.rgb(:,:,3)==255)));
    count=1;
end

function count=testUnknown()
    r=fixture([0.18 0.18 0.18],true,false);
    p=alev4.renderColorPreview(r);
    assert(p.unknown_reconstruction_pixel_count==4 && p.invalid_pixel_count==0);
    assert(all(p.rgb(:)==118) && all(~r.awg4.masks.reconstruction_known(:)));
    count=1;
end

function count=testOptions()
    r=fixture([0.18 0.18 0.18],true,true);
    options={[],{1},struct('unknown',1),struct('exposure_stops',true), ...
        struct('exposure_stops',NaN),struct('exposure_stops',Inf), ...
        struct('exposure_stops',1i),struct('exposure_stops',[1 2]), ...
        struct('exposure_stops',25),struct('exposure_stops',-25), ...
        struct('input_domain','camera_rgb_linear'),struct('input_domain',{'x';'y'}), ...
        struct('invalid_rgb',[1;0;1]),struct('invalid_rgb',[1 -1 1]), ...
        struct('invalid_rgb',[1 0 2]),struct('invalid_rgb',[1 NaN 1]), ...
        struct('invalid_rgb',logical([1 0 1]))};
    for k=1:numel(options)
        rejects(@()alev4.renderColorPreview(r,options{k}),'ALEV4:InvalidPreviewOptions');
    end
    count=numel(options);
end

function count=testNumeric()
    r=fixture([0.18 0.18 0.18],false,true);
    for stops=[-24 24]
        p=alev4.renderColorPreview(r,struct('input_domain','camera_rgb_as_linear_srgb','exposure_stops',stops));
        assert(isa(p.rgb,'uint8'));
    end
    cfg=r.normalized.configuration; cfg.gain_dn_per_e=1e-300;
    p=alev4.createColorProfile(struct('reference_e',1));
    r=alev4.developSyntheticRaw(struct('raw_dn',uint16(518*ones(2))),p,cfg);
    rejects(@()alev4.renderColorPreview(r,struct('input_domain', ...
        'camera_rgb_as_linear_srgb','exposure_stops',24)),'ALEV4:PreviewOverflow');
    count=3;
end

function count=testState()
    r=fixture([0.18 0.25 0.5],true,true); saved=r; state=rng;
    alev4.renderColorPreview(r);
    assert(isequal(r,saved) && isequal(state,rng));
    rejects(@()alev4.renderColorPreview(r,struct('exposure_stops',Inf)), ...
        'ALEV4:InvalidPreviewOptions');
    assert(isequal(r,saved) && isequal(state,rng));
    bad=r; bad.logc4.rgb(1)=bad.logc4.rgb(1)+0.1;
    rejects(@()alev4.renderColorPreview(bad),'ALEV4:InvalidColorResult');
    count=3;
end

function count=testMetadata()
    p=alev4.renderColorPreview(fixture([0.18 0.18 0.18],true,true));
    assert(strcmp(p.format,'ALEV4-SYNTHETIC-COLOR-PREVIEW') && p.display_only && ...
        p.synthetic && ~p.calibrated_alev4 && strcmp(p.parameter_classification,'assumed'));
    assert(isequal(p.source_ids,{'S5-02','S5-06'}) && strcmp(p.target_domain,'srgb_display_encoded'));
    assert(strcmp(p.transfer,'srgb_piecewise') && strcmp(p.clip_policy,'linear_clamp_0_1'));
    assert(strcmp(p.quantization,'round_half_up_8bit') && ...
        strcmp(p.mask_policy,'usable_and_not_known_invalid'));
    count=1;
end

function r=fixture(rgb,mapped,known)
    cfg=alev4.createBaselineSensor(struct('image_size',[2 2], ...
        'gain_dn_per_e',1,'black_level_dn',1000,'adc_bits',16,'cfa_pattern','RGGB'));
    p=struct('reference_e',1000);
    if mapped
        p.mapping=struct('matrix_camera_to_awg4',eye(3),'white_balance_gains',[1 1 1], ...
            'input_domain','camera_rgb_linear','output_domain','awg4_linear', ...
            'channel_order','RGB','matrix_convention','column_vector', ...
            'illuminant_assumption','synthetic fixture','reference_white_assumption','assumed D65', ...
            'source_ids',{{'ASSUMED-PREVIEW-TEST'}},'parameter_classification','assumed');
    end
    r=alev4.developSyntheticRaw(observation(rgb,known),p,cfg);
end

function source=observation(rgb,known)
    e=1000.*[rgb(1) rgb(2);rgb(2) rgb(3)];
    assert(all(e(:)==round(e(:))));
    source=struct('raw_dn',uint16(1000+e));
    if known, source.full_well_saturated=false(2); end
end

function rgb=referenceDisplay(value,stops)
    % Independent scalar arithmetic, not either production matrix helper.
    x=value.*2^stops;
    xyz=[0.704858320407232064*x(1)+0.129760295170463003*x(2)+0.115837311473976537*x(3), ...
         0.254524176404027025*x(1)+0.781477732712002049*x(2)-0.036001909116029039*x(3), ...
         1.089057750759878429*x(3)];
    m=[12831/3959 -329/214 -1974/3959; ...
        -851781/878810 1648619/878810 36519/878810;705/12673 -2585/12673 705/667];
    rgb=zeros(1,3,'uint8');
    for channel=1:3
        v=0;
        for j=1:3, v=v+m(channel,j)*xyz(j); end
        v=max(0,min(1,v));
        if v<=0.0031308, encoded=12.92*v; else, encoded=1.055*v^(1/2.4)-0.055; end
        rgb(channel)=uint8(floor(encoded*255+0.5));
    end
end

function rejects(action,identifier)
    try
        action();
    catch observed
        assert(strcmp(observed.identifier,identifier),observed.message);
        return;
    end
    error('ALEV4:TestExpectedFailure','Expected %s.',identifier);
end
