function varargout = colorSourceBinding(action, varargin)
%COLORSOURCEBINDING Verify original files and their observed color projection.
%   Source inventory is flat, bounded to 16 files and 800 million total bytes.
%   Files preserve their original names and bytes beneath source/. This
%   helper never rewrites earlier manifests or changes earlier reader rules.
    switch action
        case 'develop', [varargout{1:nargout}]=develop(varargin{:});
        case 'manifest', validateBinding(varargin{:});
        case 'inventory', requireCopiedInventory(varargin{:});
        case 'verify', varargout{1}=verifyCopied(varargin{:});
        case 'copy', [varargout{1:nargout}]=copySource(varargin{:});
        case 'unchanged', requireUnchanged(varargin{:});
        case 'disjoint', requireDisjoint(varargin{:});
        case 'equal', varargout{1}=exactEqual(varargin{:});
        otherwise, invalid('Unknown source binding action.');
    end
end

function [result,binding,state]=develop(source,profile)
    [observation,configuration,binding,state]=inspectSource(source);
    if isempty(configuration)
        result=alev4.developSyntheticRaw(observation,profile);
    else
        result=alev4.developSyntheticRaw(observation,profile,configuration);
    end
    requireUnchanged(state);
end

function [observation,configuration,binding,state]=inspectSource(source)
    exactFields(source,{'kind','path'},'source descriptor');
    kinds={'single','dual','spatial','structured'};
    requireText(source.kind,'source kind');
    if ~any(strcmp(source.kind,kinds)), invalid('Unsupported original bundle kind.'); end
    source.path=alev4.colorBundleUtil('path',source.path);
    base=any(strcmp(source.kind,{'single','dual'}));
    if base
        [root,stem]=alev4.validateBundleBase(source.path);
        requireName(stem);
        names=baseNames(source.kind,stem);
        entrypoint=['source/' stem];
    else
        root=source.path; stem='';
        names=directoryNames(root);
        entrypoint='source';
    end
    identity=alev4.colorBundleUtil('identity',root,'directory');
    names=sort(names);
    validateNames(source.kind,names,stem);
    paths=cellfun(@(name)fullfile(root,name),names,'UniformOutput',false);
    snapshots=cell(size(paths)); descriptors=struct(); total=0;
    for k=1:numel(paths)
        snapshots{k}=alev4.colorBundleUtil('snapshot',paths{k});
        count=snapshots{k}.bytes;
        requireInteger(count,0,800000000,'source file byte count');
        if isJson(names{k}) && (count<2 || count>2000000)
            invalid('Original JSON files must contain 2 to 2,000,000 bytes.');
        end
        if count>800000000-total, invalid('Original source exceeds 800 million bytes.'); end
        total=total+count;
    end
    alev4.spatialBundleUtil('distinct',paths);
    for k=1:numel(paths)
        [digest,count]=alev4.spatialBundleUtil('hash',paths{k},snapshots{k}.bytes);
        if count~=snapshots{k}.bytes, invalid('Original source length changed.'); end
        descriptors.(sprintf('i%06d',k))=struct('name',['source/' names{k}], ...
            'byte_count',count,'sha256',digest);
        if isJson(names{k})
            % Reject ambiguous keys and malformed numeric tokens without
            % replacing the established reader's decoded numerical values.
            alev4.spatialBundleUtil('readjson',paths{k});
        end
    end
    formats={'ALEV4-SYNTHETIC-RAW','ALEV4-SYNTHETIC-DUAL-GAIN', ...
        'ALEV4-SYNTHETIC-SPATIAL','ALEV4-SYNTHETIC-STRUCTURED-NOISE'};
    binding=struct('kind','bundle_observation','source_kind',source.kind, ...
        'format',formats{find(strcmp(source.kind,kinds),1)}, ...
        'schema_version','1.0','configuration_policy','exact_source_binary64', ...
        'entrypoint',entrypoint,'files',descriptors);
    state=struct('source',source,'root',root,'identity',identity, ...
        'names',{names},'paths',{paths},'snapshots',{snapshots},'binding',binding);
    configuration=[];
    switch source.kind
        case 'single'
            [raw,metadata]=alev4.readSyntheticRaw(source.path);
            % Validate through the unchanged reader first, then honor the
            % exact declared source numbers in this new color adapter.
            precise=alev4.spatialBundleUtil('readjson',[source.path '.json']);
            observation=struct('raw_dn',raw);
            configuration=alev4.createBaselineSensor(normalizeQe(precise.sensor));
        case 'dual'
            [observation,metadata]=alev4.readDualGainBundle(source.path);
            precise=alev4.spatialBundleUtil('readjson',[source.path '.json']);
            configuration=precise.configuration;
            configuration.sensor=normalizeQe(configuration.sensor);
            configuration=alev4.createDualGainSensor(configuration);
        case 'spatial'
            [observation,metadata]=alev4.readSpatialBundle(source.path);
        case 'structured'
            [observation,metadata]=alev4.readStructuredBundle(source.path);
    end
    if ~strcmp(metadata.format,binding.format) || ~strcmp(metadata.schema_version,'1.0')
        invalid('Original reader returned a conflicting format identity.');
    end
    requireUnchanged(state);
end

function validateBinding(binding,wire)
    if ~isstruct(binding) || ~isscalar(binding) || ~isfield(binding,'kind') || ...
            ~isstruct(wire) || ~isscalar(wire) || ~isfield(wire,'kind') || ...
            ~isequal(wire.kind,'text')
        invalid('Source binding requires a JSON string kind.');
    end
    requireText(binding.kind,'binding kind');
    if strcmp(binding.kind,'in_memory_observation')
        exactFields(binding,{'kind'},'in-memory binding');
        exactFields(wire,{'kind'},'in-memory wire kinds');
        return;
    end
    fields={'kind','source_kind','format','schema_version','configuration_policy','entrypoint','files'};
    exactFields(binding,fields,'source binding'); exactFields(wire,fields,'source wire kinds');
    for k=1:6
        name=fields{k};
        if ~isequal(wire.(name),'text'), invalid('Source labels must be JSON strings.'); end
        requireText(binding.(name),name);
    end
    source_kinds={'single','dual','spatial','structured'};
    formats={'ALEV4-SYNTHETIC-RAW','ALEV4-SYNTHETIC-DUAL-GAIN', ...
        'ALEV4-SYNTHETIC-SPATIAL','ALEV4-SYNTHETIC-STRUCTURED-NOISE'};
    index=find(strcmp(binding.source_kind,source_kinds),1);
    if ~strcmp(binding.kind,'bundle_observation') || isempty(index) || ...
            ~strcmp(binding.format,formats{index}) || ~strcmp(binding.schema_version,'1.0') || ...
            ~strcmp(binding.configuration_policy,'exact_source_binary64')
        invalid('Unsupported source binding identity.');
    end
    if index<=2
        if numel(binding.entrypoint)<=7 || ~strcmp(binding.entrypoint(1:7),'source/')
            invalid('A direct original requires a source/<basename> entrypoint.');
        end
        stem=binding.entrypoint(8:end); requireName(stem);
    else
        if ~strcmp(binding.entrypoint,'source'), invalid('Directory source entrypoint must be source.'); end
        stem='';
    end
    if ~isstruct(binding.files) || ~isscalar(binding.files) || ...
            ~isstruct(wire.files) || ~isscalar(wire.files)
        invalid('Source file descriptors must be JSON objects.');
    end
    keys=fieldnames(binding.files); count=numel(keys);
    if count<2 || count>16, invalid('Original sources require 2 to 16 files.'); end
    expected=arrayfun(@(k)sprintf('i%06d',k),1:count,'UniformOutput',false).';
    if ~isequal(keys,expected), invalid('Source file keys must be ordered and contiguous.'); end
    exactFields(wire.files,expected,'source descriptor wire kinds');
    names=cell(1,count); total=0;
    for k=1:count
        item=binding.files.(keys{k}); iw=wire.files.(keys{k});
        exactFields(item,{'name','byte_count','sha256'},'source file');
        exactFields(iw,{'name','byte_count','sha256'},'source file wire kinds');
        if ~isequal(iw.name,'text') || ~isequal(iw.sha256,'text') || ...
                ~isequal(iw.byte_count,'number')
            invalid('Source file wire kinds are invalid.');
        end
        requireText(item.name,'source name'); requireText(item.sha256,'source digest');
        if numel(item.name)<=7 || ~strcmp(item.name(1:7),'source/')
            invalid('Source files must be directly beneath source/.');
        end
        names{k}=item.name(8:end); requireName(names{k});
        requireInteger(item.byte_count,0,800000000,'source byte count');
        if isJson(names{k}) && (item.byte_count<2 || item.byte_count>2000000)
            invalid('Source JSON size is outside its supported range.');
        end
        if item.byte_count>800000000-total, invalid('Source total exceeds 800 million bytes.'); end
        total=total+item.byte_count;
        if numel(item.sha256)~=64 || isempty(regexp(item.sha256,'^[0-9a-f]{64}\z','once'))
            invalid('Source SHA-256 must be exactly 64 lowercase hexadecimal characters.');
        end
    end
    validateNames(binding.source_kind,names,stem);
end

function sensor=normalizeQe(sensor)
    % JSON cannot retain the row shape of a single spectral bin. This is
    % exactly the canonical shape rule used by the earlier native readers.
    if isnumeric(sensor.qe) && numel(sensor.wavelength_nm)==1 && ...
            isvector(sensor.qe) && numel(sensor.qe)==3
        sensor.qe=sensor.qe(:).';
    end
end

function requireCopiedInventory(directory,binding)
    root=fullfile(directory,'source');
    actual=directoryNames(root); keys=fieldnames(binding.files);
    expected=cell(1,numel(keys)); paths=cell(size(expected));
    for k=1:numel(keys)
        expected{k}=binding.files.(keys{k}).name(8:end);
        paths{k}=fullfile(root,expected{k});
    end
    if ~isequal(actual,expected), invalid('Copied source directory has missing or extra entries.'); end
    for k=1:numel(paths), alev4.colorBundleUtil('identity',paths{k},'regular'); end
    alev4.spatialBundleUtil('distinct',paths);
end

function state=verifyCopied(directory,binding,result)
    if strcmp(binding.kind,'in_memory_observation'), state=[]; return; end
    requireCopiedInventory(directory,binding);
    path=fullfile(directory,strrep(binding.entrypoint,'/',filesep));
    source=struct('kind',binding.source_kind,'path',path);
    [observed,actual,state]=develop(source,result.profile);
    if ~exactEqual(actual,binding)
        error('ALEV4:ColorSourceHashMismatch','Original source names, sizes or hashes differ from the binding.');
    end
    if ~exactEqual(observed,result)
        error('ALEV4:ColorSourceMismatch', ...
            'The original bundle observation, configuration, geometry, masks or developed output disagree.');
    end
end

function requireUnchanged(state)
    if isempty(state), return; end
    if ~isequal(alev4.colorBundleUtil('identity',state.root,'directory'),state.identity)
        invalid('Original source directory identity changed.');
    end
    if any(strcmp(state.source.kind,{'spatial','structured'})) && ...
            ~isequal(directoryNames(state.root),state.names)
        invalid('Original source inventory changed.');
    end
    for k=1:numel(state.paths)
        if ~isequal(alev4.colorBundleUtil('snapshot',state.paths{k}),state.snapshots{k})
            invalid('Original source file identity, length or timestamps changed.');
        end
        item=state.binding.files.(sprintf('i%06d',k));
        [digest,count]=alev4.spatialBundleUtil('hash',state.paths{k},item.byte_count);
        if count~=item.byte_count || ~strcmp(digest,item.sha256)
            invalid('Original source bytes changed while validating or copying.');
        end
    end
end

function requireDisjoint(state,destination)
    if strcmp(state.source.path,destination) || ...
            (any(strcmp(state.source.kind,{'spatial','structured'})) && ...
            strncmp(destination,[state.root filesep],numel(state.root)+1))
        invalid('A source and destination must not alias or nest the destination in the original bundle.');
    end
end

function [owned_names,owned_identities]=copySource(state,staging,identity)
    requireUnchanged(state);
    source_dir=fullfile(staging,'source'); requireStage(staging,identity);
    refuseExisting(source_dir);
    [ok,message]=mkdir(source_dir);
    if ~ok || ~isempty(message), invalid(['Cannot create owned source directory: ' message]); end
    source_identity=alev4.colorBundleUtil('identity',source_dir,'directory');
    owned_names={'source'}; owned_identities={source_identity}; input=-1; output=-1;
    try
        for k=1:numel(state.paths)
            requireStage(staging,identity); requireStage(source_dir,source_identity);
            name=['source/' state.names{k}]; target=fullfile(source_dir,state.names{k});
            refuseExisting(target);
            [input,message]=fopen(state.paths{k},'rb');
            if input<0, invalid(['Cannot read original source: ' message]); end
            [output,message]=fopen(target,'wb');
            if output<0, invalid(['Cannot create owned source copy: ' message]); end
            copied_identity=alev4.colorBundleUtil('identity',target,'regular');
            owned_names{end+1}=name; owned_identities{end+1}=copied_identity;
            if isequal(copied_identity,state.snapshots{k}.identity)
                invalid('Original source and copied file must have distinct identities.');
            end
            remaining=state.snapshots{k}.bytes;
            while remaining>0
                request=min(1048576,remaining); [bytes,count]=fread(input,request,'*uint8');
                if count~=request || fwrite(output,bytes,'uint8')~=request
                    invalid('Original source copy is incomplete.');
                end
                remaining=remaining-request;
            end
            if ~isempty(fread(input,1,'*uint8')), invalid('Original source grew during copying.'); end
            [~,read_status]=ferror(input); [~,write_status]=ferror(output);
            read_closed=fclose(input); if read_closed==0, input=-1; end
            write_closed=fclose(output); if write_closed==0, output=-1; end
            if read_status~=0 || write_status~=0 || read_closed~=0 || write_closed~=0
                invalid('Original source copy read/write or close failed.');
            end
            item=state.binding.files.(sprintf('i%06d',k));
            [digest,count]=alev4.spatialBundleUtil('hash',target,item.byte_count);
            if count~=item.byte_count || ~strcmp(digest,item.sha256)
                invalid('Copied original source bytes differ.');
            end
        end
        requireUnchanged(state);
        requireCopiedInventory(staging,state.binding);
    catch observed
        closeQuietly(input); closeQuietly(output);
        try
            alev4.colorBundleUtil('removeowned',staging,identity,owned_names,owned_identities);
        catch
            % Cleanup must preserve the source-copy exception, including
            % when a warning about retained foreign content becomes an error.
        end
        rethrow(observed);
    end
end

function names=directoryNames(directory)
    alev4.colorBundleUtil('identity',directory,'directory');
    entries=dir(directory); names={entries.name}; names=sort(names(~ismember(names,{'.','..'})));
    if numel(names)<2 || numel(names)>16, invalid('Source directory must contain 2 to 16 ordinary files.'); end
    for k=1:numel(names), requireName(names{k}); end
end

function names=baseNames(kind,stem)
    if strcmp(kind,'single'), suffixes={'.json','.raw'};
    else, suffixes={'.flags.u8','.high.raw','.json','.low.raw','.merged.f64'}; end
    names=sort(cellfun(@(suffix)[stem suffix],suffixes,'UniformOutput',false));
end

function validateNames(kind,names,stem)
    if ~isequal(names,sort(names)) || numel(unique(names))~=numel(names)
        invalid('Source names must be unique and lexically ordered.');
    end
    for k=1:numel(names), requireName(names{k}); end
    switch kind
        case {'single','dual'}, expected=baseNames(kind,stem);
        case 'structured', expected={'data.bin','structured.json'};
        case 'spatial'
            expected={'expected.f64','input.f64','optical.f64','sampled.f64','spatial.json','readout.json'};
            if any(strcmp(names,'psf.f64')), expected{end+1}='psf.f64'; end
            if any(strcmp(names,'readout.raw')), expected{end+1}='readout.raw';
            else
                expected=[expected {'readout.flags.u8','readout.high.raw','readout.low.raw','readout.merged.f64'}];
            end
        otherwise, invalid('Unsupported original source kind.');
    end
    if ~isequal(names,sort(expected)), invalid('Original source inventory contains missing or extra files.'); end
end

function requireName(name)
    requireText(name,'source basename');
    if numel(name)>255 || any(strcmp(name,{'.','..'})) || ...
            any(double(name)<32 | double(name)==127) || any(name=='/' | name==char(92) | name==':')
        invalid('Source basenames must be portable, at most 255 characters, and contain no traversal or separators.');
    end
end

function value=isJson(name)
    value=numel(name)>=5 && strcmp(name(end-4:end),'.json');
end

function requireStage(path,identity)
    if ~isequal(alev4.colorBundleUtil('identity',path,'directory'),identity)
        invalid('Owned staging directory identity changed.');
    end
end

function refuseExisting(path)
    if alev4.bundlePathExists(path), invalid('Refusing to overwrite an existing source copy path.'); end
end

function equal=exactEqual(actual,expected)
    equal=strcmp(class(actual),class(expected)) && isequal(size(actual),size(expected)) && isequal(actual,expected);
    if ~equal, return; end
    if isa(expected,'double')
        equal=isequal(typecast(actual(:),'uint64'),typecast(expected(:),'uint64'));
    elseif isstruct(expected)
        names=fieldnames(expected);
        for k=1:numel(names)
            if ~exactEqual(actual.(names{k}),expected.(names{k})), equal=false; return; end
        end
    elseif iscell(expected)
        for k=1:numel(expected)
            if ~exactEqual(actual{k},expected{k}), equal=false; return; end
        end
    end
end

function exactFields(value,names,label)
    if ~isstruct(value) || ~isscalar(value) || ~isequal(sort(fieldnames(value)),sort(names(:)))
        invalid([label ' must have exactly its declared fields.']);
    end
end

function requireText(value,label)
    if ~ischar(value) || ~isrow(value) || isempty(value) || any(value==char(0))
        invalid([label ' must be nonempty character-row text.']);
    end
end

function requireInteger(value,low,high,label)
    if ~isa(value,'double') || ~isreal(value) || ~isscalar(value) || ...
            ~isfinite(value) || value<low || value>high || value~=fix(value)
        invalid([label ' must be a bounded integer number.']);
    end
end

function closeQuietly(fid)
    try, fclose(fid); catch, end
end

function invalid(message)
    error('ALEV4:InvalidColorSource','%s',message);
end
