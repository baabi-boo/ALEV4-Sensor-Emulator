function summary = phase5_demo(output_dir)
%PHASE5_DEMO Develop, export and exactly read back fourteen color fixtures.
%   Call setup_project(false) first. OUTPUT_DIR must be a fresh named path;
%   existing paths and symbolic-link/dot-segment aliases always reject.
%   Ordinary missing parents may be created after numerical preflight.
%
%   Each named color bundle is accompanied by a separate deterministic P6
%   PPM and preview JSON. Display pixels are never scientific color data.
%   structured_crop_dual also retains the unchanged structured source pair.
%   The summary stays incomplete until every real native readback, preview
%   write and actual file hash succeeds. Completion is a demo receipt, never
%   release acceptance, sensor calibration or genuine ARRIRAW support.
    if nargin > 1
        error('ALEV4:Phase5DemoArguments','Only an optional output directory is accepted.');
    end
    if nargin < 1
        output_dir = fullfile(fileparts(fileparts(mfilename('fullpath'))), ...
            'outputs','phase5','demo');
    end
    caller_rng = rng;
    rng_guard = onCleanup(@() rng(caller_rng)); %#ok<NASGU>
    output_dir = destinationPath(output_dir);
    refuseExisting(output_dir);
    parent = fileparts(output_dir);
    validateParents(parent,false);
    required = {'alev4.phase5Fixtures','alev4.developSyntheticRaw', ...
        'alev4.exportColorBundle','alev4.readColorBundle','alev4.renderColorPreview', ...
        'alev4.exportStructuredBundle','alev4.developSyntheticBundle', ...
        'alev4.readStructuredBundle','alev4.colorSourceBinding','alev4.structuredBundleUtil', ...
        'alev4.colorBundleUtil','alev4.spatialBundleUtil','alev4.sourceProvenance'};
    for k = 1:numel(required)
        if isempty(which(required{k}))
            error('ALEV4:Phase5ColorDependencyMissing', ...
                'Required Phase 5 demo dependency is missing: %s.',required{k});
        end
    end
    fixtures = alev4.phase5Fixtures();
    [colors,previews,frames] = preflight(fixtures);
    summary = struct('schema_version','1.0','phase',5, ...
        'fixture_set_id','ASSUMED-P5-DEMO-v1','frame_count',14,'frames',frames, ...
        'status','in_progress','demo_complete',false,'export_readback_complete',false, ...
        'exported_frame_count',0,'verified_frame_count',0,'synthetic',true, ...
        'calibrated_alev4',false,'authentic_arriraw',false, ...
        'parameter_classification','assumed','release_accepted',false, ...
        'completion_scope','all_14_color_bundles_previews_and_native_readbacks', ...
        'reproducibility','same_runtime_and_version_only', ...
        'runtime',alev4.spatialBundleUtil('runtime'),'provenance',alev4.sourceProvenance());
    initial_summary = jsonBytes(summary);
    validateParents(parent,true);
    refuseExisting(output_dir);
    staging = [tempname(parent) '.phase5-demo-stage'];
    refuseExisting(staging);
    [ok,message] = mkdir(staging);
    if ~ok || ~isempty(message)
        error('ALEV4:Phase5DemoWrite','Cannot create exclusively owned staging: %s',message);
    end
    root_identity = alev4.colorBundleUtil('identity',staging,'directory');
    owned = repmat(struct('path','','kind','','identity',struct()),1,0);
    original_dir = ''; original_identity = struct(); original_owned = owned;
    fid = -1;
    % Explicit cleanup avoids retaining mutable nested onCleanup workspaces.
    try
        summary_name = 'phase5-demo-summary.json';
        [fid,identity] = openNew(staging,root_identity,summary_name);
        owned(end+1) = ownership(summary_name,'regular',identity);
        summary_identity = identity;
        writeContents(fid,initial_summary); fid = -1;
        verifyBytes(fullfile(staging,summary_name),initial_summary);
        for k = 1:14
            requireRoot(staging,root_identity);
            name = frames(k).name;
            frame_dir = fullfile(staging,name);
            source_backed = strcmp(name,'structured_crop_dual');
            source_leaves = {'data.bin','structured.json'};
            if source_backed
                original_dir = [tempname(parent) '.phase5-demo-source'];
                refuseExisting(original_dir);
                alev4.exportStructuredBundle(fixtures(k).result,original_dir);
                original_identity = alev4.colorBundleUtil('identity',original_dir,'directory');
                original_files = repmat(fileRecord(),1,numel(source_leaves));
                for j = 1:numel(source_leaves)
                    leaf = source_leaves{j}; path = fullfile(original_dir,leaf);
                    original_owned(end+1) = ownership(leaf,'regular', ...
                        alev4.colorBundleUtil('identity',path,'regular'));
                    [digest,count] = alev4.spatialBundleUtil('hash',path,2000000);
                    original_files(j) = struct('path',leaf,'byte_count',count,'sha256',digest);
                end
                alev4.structuredBundleUtil('inventory',original_dir);
                source = struct('kind','structured','path',original_dir);
                source_color = alev4.developSyntheticBundle(source,fixtures(k).profile);
                if ~exactlyEqual(source_color,colors{k})
                    error('ALEV4:Phase5DemoReadback', ...
                        'Original structured source development differs from fixture %s.',name);
                end
                alev4.exportColorBundle(source_color,frame_dir,source);
            else
                alev4.exportColorBundle(colors{k},frame_dir);
            end
            requireRoot(staging,root_identity);
            alev4.colorBundleUtil('inventory',frame_dir);
            owned(end+1) = ownership(name,'directory', ...
                alev4.colorBundleUtil('identity',frame_dir,'directory'));
            for leaf = {'color.json','data.bin'}
                relative = [name '/' leaf{1}];
                owned(end+1) = ownership(relative,'regular', ...
                    alev4.colorBundleUtil('identity',fullfile(staging,relative),'regular'));
            end
            source_paths = {};
            if source_backed
                relative = [name '/source'];
                owned(end+1) = ownership(relative,'directory', ...
                    alev4.colorBundleUtil('identity',fullfile(staging,relative),'directory'));
                for j = 1:numel(source_leaves)
                    relative = [name '/source/' source_leaves{j}];
                    owned(end+1) = ownership(relative,'regular', ...
                        alev4.colorBundleUtil('identity',fullfile(staging,relative),'regular'));
                    source_paths{end+1} = relative; %#ok<AGROW>
                end
                requireRoot(original_dir,original_identity);
                verifyOwned(original_dir,original_owned);
                alev4.structuredBundleUtil('inventory',original_dir);
                for j = 1:numel(original_files)
                    item = original_files(j);
                    [digest,count] = alev4.spatialBundleUtil('hash', ...
                        fullfile(original_dir,item.path),2000000);
                    if ~strcmp(digest,item.sha256) || count~=item.byte_count
                        error('ALEV4:Phase5DemoReadback','Original structured source bytes changed.');
                    end
                    [copied_digest,copied_count] = alev4.spatialBundleUtil('hash', ...
                        fullfile(frame_dir,'source',item.path),2000000);
                    if ~strcmp(copied_digest,item.sha256) || copied_count~=item.byte_count || ...
                            isequal(owned(end-numel(source_leaves)+j).identity,original_owned(j).identity)
                        error('ALEV4:Phase5DemoReadback', ...
                            'Retained structured source must be an independent unchanged copy.');
                    end
                end
                removeOwned(original_dir,original_identity,original_owned);
                if alev4.bundlePathExists(original_dir)
                    error('ALEV4:Phase5DemoWrite','Temporary source contains unowned or changed entries.');
                end
                original_dir = ''; original_identity = struct(); original_owned = original_owned([]);
            end
            summary.frames(k).export_complete = true;
            summary.exported_frame_count = summary.exported_frame_count+1;
            decoded = alev4.readColorBundle(frame_dir);
            if ~exactlyEqual(decoded,colors{k})
                error('ALEV4:Phase5DemoReadback','Native color readback differs from fixture %s.',name);
            end
            summary.frames(k).readback_verified = true;
            summary.verified_frame_count = summary.verified_frame_count+1;
            requireRoot(staging,root_identity);
            image_bytes = ppmBytes(previews{k}.rgb);
            metadata_bytes = jsonBytes(rmfield(previews{k},'rgb'));
            paths = {frames(k).preview_file,frames(k).preview_metadata_file};
            contents = {image_bytes,metadata_bytes};
            for j = 1:2
                [fid,identity] = openNew(staging,root_identity,paths{j});
                owned(end+1) = ownership(paths{j},'regular',identity);
                writeContents(fid,contents{j}); fid = -1;
                verifyBytes(fullfile(staging,paths{j}),contents{j});
            end
            relative_paths = sort({[name '/color.json'],[name '/data.bin'],paths{:},source_paths{:}});
            files = repmat(fileRecord(),1,numel(relative_paths));
            for j = 1:numel(relative_paths)
                path = fullfile(staging,relative_paths{j});
                alev4.colorBundleUtil('identity',path,'regular');
                [digest,count] = alev4.spatialBundleUtil('hash',path,2000000);
                files(j) = struct('path',relative_paths{j},'byte_count',count,'sha256',digest);
            end
            summary.frames(k).files = files;
        end
        if summary.exported_frame_count ~= 14 || summary.verified_frame_count ~= 14 || ...
                ~all([summary.frames.export_complete]) || ~all([summary.frames.readback_verified])
            error('ALEV4:Phase5DemoIncomplete','All fourteen exports, previews and readbacks must execute.');
        end
        summary.status = 'complete';
        summary.demo_complete = true;
        summary.export_readback_complete = true;
        final_summary = jsonBytes(summary);
        requireRoot(staging,root_identity);
        summary_path = fullfile(staging,summary_name);
        if ~isequal(alev4.colorBundleUtil('identity',summary_path,'regular'),summary_identity)
            error('ALEV4:Phase5DemoWrite','Owned summary identity changed before completion.');
        end
        [fid,message] = fopen(summary_path,'wb');
        if fid < 0, error('ALEV4:Phase5DemoWrite','Cannot complete summary: %s',message); end
        writeContents(fid,final_summary); fid = -1;
        verifyBytes(summary_path,final_summary);
        validateParents(parent,false);
        refuseExisting(output_dir);
        [ok,message] = movefile(staging,output_dir);
        if ~ok, error('ALEV4:Phase5DemoWrite','Cannot publish demo: %s',message); end
        [~,stem,extension] = fileparts(staging);
        nested = fullfile(output_dir,[stem extension]);
        if alev4.bundlePathExists(nested)
            removeOwned(nested,root_identity,owned);
            error('ALEV4:Phase5DemoWrite','A concurrent destination caused nested publication.');
        end
        requireRoot(output_dir,root_identity);
        if alev4.bundlePathExists(staging)
            error('ALEV4:Phase5DemoWrite','Publication left its owned stage in place.');
        end
        verifyBytes(fullfile(output_dir,summary_name),final_summary);
        verifyOwned(output_dir,owned);
    catch observed
        closeQuietly(fid);
        if ~isempty(original_dir), removeOwned(original_dir,original_identity,original_owned); end
        removeOwned(staging,root_identity,owned);
        removeOwned(output_dir,root_identity,owned);
        rethrow(observed);
    end
    fprintf('Phase 5 demo exported and exactly read back all %d synthetic color frames; complete=1.\n', ...
        summary.frame_count);
end

function [colors,previews,frames] = preflight(fixtures)
    expected = {'single_dark','single_flat_rggb','single_flat_bggr', ...
        'single_flat_grbg','single_flat_gbrg','single_ramp_signed','single_edge', ...
        'color_patches','dual_handoff','dual_rails','structured_crop_single', ...
        'structured_crop_dual','unmapped_camera','unknown_physical'};
    fields = {'name';'result';'configuration';'profile';'preview_options';'description'};
    if ~isstruct(fixtures) || ~isequal(size(fixtures),[1 14]) || ...
            ~isequal(sort(fieldnames(fixtures)),sort(fields)) || ...
            ~isequal({fixtures.name},expected)
        error('ALEV4:Phase5DemoFixtures','The complete frozen fourteen-fixture row inventory is required.');
    end
    template = struct('name','','bundle_dir','','image_size',[], ...
        'readout_mode','','source_kind','','source_stage','','output_domain','', ...
        'description','','preview_file','','preview_metadata_file','', ...
        'files',repmat(fileRecord(),1,0),'export_complete',false,'readback_verified',false);
    frames = repmat(template,1,14); colors = cell(1,14); previews = cell(1,14);
    for k = 1:14
        fixture = fixtures(k);
        if ~ischar(fixture.description) || ~isrow(fixture.description) || ...
                isempty(fixture.description) || any(fixture.description==char(0))
            error('ALEV4:Phase5DemoFixtures','Every fixture needs a nonempty description.');
        end
        colors{k} = alev4.developSyntheticRaw(fixture.result,fixture.profile,fixture.configuration);
        previews{k} = alev4.renderColorPreview(colors{k},fixture.preview_options);
        normalized = colors{k}.normalized;
        frames(k).name = fixture.name; frames(k).bundle_dir = fixture.name;
        frames(k).image_size = normalized.image_size;
        frames(k).readout_mode = normalized.readout_mode;
        frames(k).source_kind = normalized.source_kind;
        frames(k).source_stage = normalized.source_stage;
        frames(k).output_domain = colors{k}.demosaic.domain;
        if ~isempty(colors{k}.logc4), frames(k).output_domain = colors{k}.logc4.domain; end
        frames(k).description = fixture.description;
        frames(k).preview_file = [fixture.name '.ppm'];
        frames(k).preview_metadata_file = [fixture.name '-preview.json'];
        % Validate all preview encodings before any output is created.
        ppmBytes(previews{k}.rgb); jsonBytes(rmfield(previews{k},'rgb'));
    end
end

function path = destinationPath(path)
    if ~ischar(path) || ~isrow(path) || isempty(path) || ...
            any(path==char(0) | path==char(10) | path==char(13))
        error('ALEV4:InvalidOutputPath','Output must be a nonempty character path.');
    end
    pieces = regexp(path,'[\\/]','split');
    if any(strcmp(pieces,'.') | strcmp(pieces,'..')) || ...
            any(cellfun(@isempty,pieces(2:end)))
        error('ALEV4:Phase5DemoAliasedPath','Dot segments and repeated/trailing separators reject.');
    end
    absolute = path(1)==filesep || ~isempty(regexp(path,'^[A-Za-z]:[\\/]','once'));
    if ~absolute, path = fullfile(pwd,path); end
    [~,stem,extension] = fileparts(path);
    if isempty([stem extension]), error('ALEV4:InvalidOutputPath','A named output directory is required.'); end
end

function validateParents(parent,create_missing)
    ancestors = {parent};
    while true
        next = fileparts(ancestors{end});
        if isempty(next) || strcmp(next,ancestors{end}), break; end
        ancestors{end+1} = next; %#ok<AGROW>
    end
    for k = numel(ancestors):-1:1
        path = ancestors{k};
        if alev4.bundlePathExists(path)
            alev4.spatialBundleUtil('directory',path);
        elseif create_missing
            [ok,message] = mkdir(path);
            if ~ok || ~isempty(message)
                error('ALEV4:Phase5DemoWrite','Cannot create ordinary parent: %s',message);
            end
            alev4.spatialBundleUtil('directory',path);
        end
    end
end

function refuseExisting(path)
    if alev4.bundlePathExists(path)
        error('ALEV4:OutputExists','Phase 5 demo refuses an existing output path.');
    end
end

function requireRoot(path,identity)
    if ~isequal(alev4.colorBundleUtil('identity',path,'directory'),identity)
        error('ALEV4:Phase5DemoWrite','Owned demo directory identity changed.');
    end
end

function [fid,identity] = openNew(root,root_identity,relative)
    requireRoot(root,root_identity);
    path = fullfile(root,relative); refuseExisting(path);
    [fid,message] = fopen(path,'wb');
    if fid < 0, error('ALEV4:Phase5DemoWrite','Cannot create output: %s',message); end
    try, identity = alev4.colorBundleUtil('identity',path,'regular');
    catch observed, closeQuietly(fid); rethrow(observed); end
end

function value = ownership(path,kind,identity)
    value = struct('path',path,'kind',kind,'identity',identity);
end

function value = fileRecord()
    value = struct('path','','byte_count',0,'sha256','');
end

function verifyOwned(root,owned)
    for k = 1:numel(owned)
        actual = alev4.colorBundleUtil('identity',fullfile(root,owned(k).path),owned(k).kind);
        if ~isequal(actual,owned(k).identity)
            error('ALEV4:Phase5DemoWrite','A published output identity changed.');
        end
    end
end

function removeOwned(root,root_identity,owned)
% Never recursively remove unknown content or a substituted entry.
    if ~alev4.bundlePathExists(root), return; end
    try
        if ~isequal(alev4.colorBundleUtil('identity',root,'directory'),root_identity), return; end
        for k = numel(owned):-1:1
            path = fullfile(root,owned(k).path);
            if ~alev4.bundlePathExists(path), continue; end
            try
                if ~ownedParentsUnchanged(root,owned,owned(k).path), continue; end
                same = isequal(alev4.colorBundleUtil('identity',path,owned(k).kind),owned(k).identity);
                if ~same, continue; end
                if strcmp(owned(k).kind,'regular'), delete(path);
                elseif isemptyEntries(path), rmdir(path); end
            catch
                % Preserve entries whose original ownership cannot be proved.
            end
        end
        if isemptyEntries(root), rmdir(root); end
    catch
        % Failure cleanup cannot obscure the original error or remove unowned content.
    end
end

function same = ownedParentsUnchanged(root,owned,relative)
% A known child identity does not authorize traversal through a replaced parent.
    same = true; pieces = regexp(relative,'/','split');
    for k = 1:numel(pieces)-1
        parent = strjoin(pieces(1:k),'/');
        index = find(strcmp({owned.path},parent) & strcmp({owned.kind},'directory'),1);
        if isempty(index) || ~isequal(alev4.colorBundleUtil('identity', ...
                fullfile(root,parent),'directory'),owned(index).identity)
            same = false; return;
        end
    end
end

function answer = isemptyEntries(path)
    entries = dir(path); answer = all(ismember({entries.name},{'.','..'}));
end

function bytes = ppmBytes(rgb)
    if ~isa(rgb,'uint8') || ndims(rgb)~=3 || size(rgb,3)~=3
        error('ALEV4:Phase5DemoPreview','A preview must be a uint8 RGB cube.');
    end
    header = uint8(sprintf('P6\n%d %d\n255\n',size(rgb,2),size(rgb,1)));
    payload = permute(rgb,[3 2 1]);
    bytes = [header(:);payload(:)];
end

function bytes = jsonBytes(value)
    bytes = unicode2native([summaryJson(value) sprintf('\n')],'UTF-8');
    if numel(bytes)>2000000
        error('ALEV4:Phase5DemoSummary','JSON output exceeds 2,000,000 bytes.');
    end
end

function text = summaryJson(value)
% Use exact binary64 primitive encoding while permitting record arrays.
    if isstruct(value)
        if ~isscalar(value)
            parts = cell(1,numel(value));
            for k = 1:numel(value), parts{k} = summaryJson(value(k)); end
            text = ['[' strjoin(parts,',') ']'];
        else
            fields = fieldnames(value); parts = cell(1,numel(fields));
            for k = 1:numel(fields)
                parts{k} = [jsonencode(fields{k}) ':' summaryJson(value.(fields{k}))];
            end
            text = ['{' strjoin(parts,',') '}'];
        end
    elseif iscell(value)
        parts = cell(1,numel(value));
        for k = 1:numel(value), parts{k} = summaryJson(value{k}); end
        text = ['[' strjoin(parts,',') ']'];
    else
        text = alev4.encodeBundleJson(value);
    end
end

function writeContents(fid,bytes)
    count = fwrite(fid,bytes,'uint8');
    [message,status] = ferror(fid); closed = fclose(fid);
    if count~=numel(bytes) || status~=0 || closed~=0
        error('ALEV4:Phase5DemoWrite','Incomplete output write: %s',message);
    end
end

function verifyBytes(path,expected)
    alev4.colorBundleUtil('identity',path,'regular');
    [fid,message] = fopen(path,'rb');
    if fid < 0, error('ALEV4:Phase5DemoWrite','Cannot read output: %s',message); end
    guard = onCleanup(@() closeQuietly(fid)); %#ok<NASGU>
    actual = fread(fid,numel(expected)+1,'*uint8');
    [message,status] = ferror(fid);
    if status~=0 || ~isequal(actual(:),expected(:))
        error('ALEV4:Phase5DemoWrite','Output bytes failed exact readback: %s',message);
    end
end

function equal = exactlyEqual(actual,expected)
    equal = strcmp(class(actual),class(expected)) && ...
        isequal(size(actual),size(expected)) && isequal(actual,expected);
    if ~equal, return; end
    if isa(expected,'double')
        equal = isequal(typecast(actual(:),'uint64'),typecast(expected(:),'uint64'));
    elseif isstruct(expected)
        fields = fieldnames(expected);
        for k = 1:numel(fields)
            if ~exactlyEqual(actual.(fields{k}),expected.(fields{k})), equal = false; return; end
        end
    elseif iscell(expected)
        for k = 1:numel(expected)
            if ~exactlyEqual(actual{k},expected{k}), equal = false; return; end
        end
    end
end

function closeQuietly(fid)
    try, fclose(fid); catch, end
end
