function varargout = colorBundleUtil(action, varargin)
%COLORBUNDLEUTIL Strict Phase 5 typed-tree wire and owned-file helpers.
%   The color schema and deterministic replay belong to colorValidateResult.
%   This helper preserves native double/uint16/logical leaves, actual C
%   row-major ordering and explicit units without changing earlier formats.
%   Bounds are 2,000,000 metadata bytes, 100 million numeric/logical values,
%   10,000 typed nodes, 64 JSON container levels and 256 fields/items.
    switch action
        case {'path','identity','snapshot'}
            % The unchanged Phase 4 ownership helpers reject symlinks,
            % hardlinked files and unsafe paths, and preserve substitutions.
            [varargout{1:nargout}]=alev4.structuredBundleUtil(action,varargin{:});
        case 'removeowned', removeOwned(varargin{:});
        case 'inventory', requireInventory(varargin{:});
        case 'encode', [varargout{1:nargout}]=encodeTree(varargin{1});
        case 'decode', varargout{1}=decodeTree(varargin{:});
        case 'manifest', validateManifest(varargin{:});
        case 'units', varargout{1}=leafUnits(varargin{:});
        otherwise, invalid('Unknown color bundle utility action.');
    end
end

function requireInventory(directory,binding)
    alev4.structuredBundleUtil('identity',directory,'directory');
    entries=dir(directory);
    names={entries.name}; names=names(~ismember(names,{'.','..'}));
    basic={'color.json','data.bin'};
    if nargin==2
        expected=basic;
        if strcmp(binding.kind,'bundle_observation'), expected{end+1}='source'; end
        valid=isequal(sort(names),sort(expected));
    else
        valid=isequal(sort(names),sort(basic)) || isequal(sort(names),sort([basic {'source'}]));
    end
    if ~valid
        invalid('Color bundle inventory disagrees with its source binding.');
    end
    paths={fullfile(directory,'color.json'),fullfile(directory,'data.bin')};
    for k=1:2, alev4.structuredBundleUtil('identity',paths{k},'regular'); end
    alev4.spatialBundleUtil('distinct',paths);
    if any(strcmp(names,'source'))
        alev4.structuredBundleUtil('identity',fullfile(directory,'source'),'directory');
        if nargin==2, alev4.colorSourceBinding('inventory',directory,binding); end
    end
end

function removeOwned(directory,identity,paths,identities)
% Unlink only recorded identities; never recurse into an unowned directory.
    if ~alev4.bundlePathExists(directory), return; end
    try
        if ~isequal(alev4.structuredBundleUtil('identity',directory,'directory'),identity), return; end
        source_index=find(strcmp(paths,'source'),1);
        for k=1:numel(paths)
            name=paths{k};
            if strcmp(name,'source'), continue; end
            if any(strcmp(name,{'color.json','data.bin'}))
                path=fullfile(directory,name);
            elseif numel(name)>7 && strcmp(name(1:7),'source/') && ...
                    ~isempty(source_index) && isempty(regexp(name(8:end),'[\\/:]','once')) && ...
                    ~any(strcmp(name(8:end),{'.','..'}))
                source_dir=fullfile(directory,'source');
                if ~alev4.bundlePathExists(source_dir) || ...
                        ~isequal(alev4.structuredBundleUtil('identity',source_dir,'directory'),identities{source_index})
                    continue;
                end
                path=fullfile(source_dir,name(8:end));
            else
                continue;
            end
            if alev4.bundlePathExists(path) && ...
                    isequal(alev4.structuredBundleUtil('identity',path,'regular'),identities{k})
                delete(path);
            end
        end
        if ~isempty(source_index)
            removeEmpty(fullfile(directory,'source'),identities{source_index});
        end
        removeEmpty(directory,identity);
    catch observed
        warning('ALEV4:ColorCleanup','Owned cleanup preserved unknown content: %s',observed.message);
    end
end

function removeEmpty(path,identity)
    if ~alev4.bundlePathExists(path) || ...
            ~isequal(alev4.structuredBundleUtil('identity',path,'directory'),identity), return; end
    entries=dir(path); names={entries.name};
    if all(ismember(names,{'.','..'}))
        [ok,message]=rmdir(path);
        if ~ok, warning('ALEV4:ColorCleanup','Owned directory cleanup failed: %s',message); end
    else
        warning('ALEV4:ColorCleanup','Unknown or changed directory entries were preserved.');
    end
end

function [tree,leaves,byte_count,sample_count]=encodeTree(value)
    leaves={}; byte_count=0; sample_count=0; nodes=0;
    % The manifest is container level 1; its result descriptor is level 2.
    tree=encodeNode(value,'result',2);
    function node=encodeNode(item,path,json_depth)
        nodes=nodes+1; requireTreeBound(json_depth,nodes);
        if isstruct(item) && isscalar(item)
            names=fieldnames(item);
            if numel(names)>256, invalid('Typed structs support at most 256 fields.'); end
            contents=struct();
            for j=1:numel(names)
                name=names{j};
                contents.(name)=encodeNode(item.(name),[path '.' name],json_depth+2);
            end
            node=struct('kind','struct','fields',contents);
        elseif iscell(item)
            shape=double(size(item)); validateShape(shape);
            if numel(item)>256, invalid('Typed cells support at most 256 items.'); end
            items=struct();
            for j=1:numel(item)
                key=sprintf('i%06d',j);
                items.(key)=encodeNode(item{j},[path '.' key],json_depth+2);
            end
            node=struct('kind','cell','shape',shape,'items',items);
        elseif ischar(item) && (isempty(item) || isrow(item)) && ismatrix(item)
            if any(item(:)==char(0)), invalid('Character data must not contain NUL.'); end
            node=struct('kind','char','shape',double(size(item)),'value',item);
        elseif any(strcmp(class(item),{'double','uint16','logical'})) && ...
                isreal(item) && ~issparse(item)
            shape=double(size(item)); count=validateShape(shape);
            if any(~isfinite(item(:))), invalid('Numerical data must be finite.'); end
            if count>1e8-sample_count
                invalid('Bundle exceeds 100 million numerical samples.');
            end
            sample_count=sample_count+count;
            bytes=count*classBytes(class(item));
            node=struct('kind','numeric','class',class(item),'shape',shape, ...
                'offset',byte_count,'byte_count',bytes,'units',leafUnits(path,class(item)));
            byte_count=byte_count+bytes;
            leaves{end+1}=item;
        else
            invalid('Typed tree contains an unsupported native type or shape.');
        end
    end
end

function value=decodeTree(tree,kinds,fid,payload)
    value=walkTree(tree,kinds,payload,true,fid);
    trailing=fread(fid,1,'*uint8');
    [message,status]=ferror(fid);
    if ~isempty(trailing) || status~=0
        error('ALEV4:ColorRead','Unexpected payload bytes or read failure: %s',message);
    end
end

function value=walkTree(tree,kinds,payload,read_payload,fid)
% With read_payload=false, inspect every descriptor before payload allocation.
    offset=0; samples=0; nodes=0;
    value=walkNode(tree,kinds,'result',2);
    if offset~=payload.byte_count || samples~=payload.sample_count
        invalid('Payload totals disagree with the complete typed tree.');
    end
    function item=walkNode(node,node_kinds,path,json_depth)
        nodes=nodes+1; requireTreeBound(json_depth,nodes);
        if ~isstruct(node) || ~isscalar(node) || ~isfield(node,'kind') || ...
                ~isstruct(node_kinds) || ~isscalar(node_kinds) || ...
                ~isfield(node_kinds,'kind') || ~isequal(node_kinds.kind,'text') || ...
                ~ischar(node.kind) || ~isrow(node.kind)
            invalid('Every typed node requires a string kind.');
        end
        switch node.kind
            case 'struct'
                wireFields(node,node_kinds,{'kind','fields'},'struct node');
                if ~isstruct(node.fields) || ~isscalar(node.fields) || ...
                        ~isstruct(node_kinds.fields) || ~isscalar(node_kinds.fields)
                    invalid('Struct fields must be a JSON object.');
                end
                names=fieldnames(node.fields);
                fields(node_kinds.fields,names,'struct field wire kinds');
                if numel(names)>256, invalid('Typed structs support at most 256 fields.'); end
                item=struct();
                for j=1:numel(names)
                    name=names{j};
                    item.(name)=walkNode(node.fields.(name),node_kinds.fields.(name), ...
                        [path '.' name],json_depth+2);
                end
            case 'cell'
                wireFields(node,node_kinds,{'kind','shape','items'},'cell node');
                shape=wireShape(node.shape,node_kinds.shape); count=validateShape(shape);
                if count>256 || ~isstruct(node.items) || ~isscalar(node.items) || ...
                        ~isstruct(node_kinds.items) || ~isscalar(node_kinds.items)
                    invalid('Invalid bounded cell items.');
                end
                names=fieldnames(node.items); expected=cell(count,1);
                for j=1:count, expected{j}=sprintf('i%06d',j); end
                if ~isequal(names,expected)
                    invalid('Cell item keys must be contiguous and ordered.');
                end
                fields(node_kinds.items,expected,'cell item wire kinds');
                item=cell(shape);
                for j=1:count
                    key=expected{j};
                    item{j}=walkNode(node.items.(key),node_kinds.items.(key), ...
                        [path '.' key],json_depth+2);
                end
            case 'char'
                wireFields(node,node_kinds,{'kind','shape','value'},'character node');
                shape=wireShape(node.shape,node_kinds.shape);
                if numel(shape)~=2 || ~isequal(node_kinds.value,'text') || ...
                        ~ischar(node.value) || ~ismatrix(node.value) || ...
                        numel(node.value)~=prod(shape) || any(node.value(:)==char(0)) || ...
                        (~isempty(node.value) && (shape(1)~=1 || ~isrow(node.value)))
                    invalid('Character shape and JSON text disagree.');
                end
                item=reshape(node.value,shape);
            case 'numeric'
                wireFields(node,node_kinds, ...
                    {'kind','class','shape','offset','byte_count','units'},'numeric node');
                if ~isequal(node_kinds.class,'text') || ~isequal(node_kinds.units,'text') || ...
                        ~ischar(node.class) || ~isrow(node.class)
                    invalid('Numeric class and units must be JSON strings.');
                end
                shape=wireShape(node.shape,node_kinds.shape); count=validateShape(shape);
                bytes=count*classBytes(node.class);
                integer(node.offset,node_kinds.offset,0,800000000,'offset');
                integer(node.byte_count,node_kinds.byte_count,0,800000000,'byte count');
                if node.offset~=offset || node.byte_count~=bytes || ...
                        bytes>payload.byte_count-offset || count>payload.sample_count-samples
                    invalid('Numerical payload offsets or lengths are inconsistent.');
                end
                textEqual(node.units,leafUnits(path,node.class),'numerical units');
                if read_payload
                    switch node.class
                        case 'double', precision='*double';
                        case 'uint16', precision='*uint16';
                        case 'logical', precision='*uint8';
                    end
                    [flat,actual]=fread(fid,count,precision);
                    if actual~=count || any(~isfinite(flat))
                        invalid('Numerical payload is truncated or nonfinite.');
                    end
                    if strcmp(node.class,'logical')
                        if any(flat~=0 & flat~=1)
                            invalid('Logical payload bytes must be zero or one.');
                        end
                        flat=logical(flat);
                    end
                    item=permute(reshape(flat,fliplr(shape)),numel(shape):-1:1);
                    if ~isequal(size(item),shape) || ~strcmp(class(item),node.class)
                        invalid('Typed reconstruction changed its class or shape.');
                    end
                else
                    item=[];
                end
                offset=offset+bytes; samples=samples+count;
            otherwise
                invalid('Unknown typed node kind.');
        end
    end
end

function validateManifest(meta,kinds)
    wireFields(meta,kinds,{'format','schema_version','wire_version','byte_order','array_order', ...
        'synthetic','calibrated_alev4','authentic_arriraw','parameter_classification', ...
        'provenance','runtime','transform_source','source_binding','payload','result'},'manifest');
    literal={'format','ALEV4-SYNTHETIC-COLOR';'schema_version','1.0'; ...
        'wire_version','typed-tree-v1';'byte_order','little-endian'; ...
        'array_order','row-major';'parameter_classification','assumed'};
    for k=1:size(literal,1)
        name=literal{k,1};
        if ~isequal(kinds.(name),'text'), invalid('Manifest literals must be JSON strings.'); end
        textEqual(meta.(name),literal{k,2},name);
    end
    flags={'synthetic','calibrated_alev4','authentic_arriraw'}; expected=[true false false];
    for k=1:3
        if ~isequal(kinds.(flags{k}),'boolean') || ~isequal(meta.(flags{k}),expected(k))
            invalid('Synthetic/calibration declarations are inconsistent.');
        end
    end
    wireFields(meta.provenance,kinds.provenance, ...
        {'repository_head','isetcam_head','isethdrsensor_head','meaning'},'provenance');
    names={'repository_head','isetcam_head','isethdrsensor_head'};
    for k=1:numel(names)
        value=meta.provenance.(names{k});
        if ~isequal(kinds.provenance.(names{k}),'text') || ~ischar(value) || ...
                (~isempty(value) && (~isrow(value) || ...
                isempty(regexp(value,'^[0-9a-f]{40}$','once'))))
            invalid('Observed source revisions must be empty or lowercase SHA-1 text.');
        end
    end
    meaning=['Observed Git HEADs; an empty value means unavailable. ' ...
        'Uncommitted edits, object existence and agreement with dependency gitlinks ' ...
        'are not established by these metadata observations.'];
    if ~isequal(kinds.provenance.meaning,'text'), invalid('Provenance meaning must be text.'); end
    textEqual(meta.provenance.meaning,meaning,'provenance meaning');
    wireFields(meta.runtime,kinds.runtime,{'name','version'},'runtime');
    if ~isequal(kinds.runtime.name,'text') || ...
            ~any(strcmp(meta.runtime.name,{'GNU Octave','MATLAB'})) || ...
            ~isequal(kinds.runtime.version,'text') || ...
            ~ischar(meta.runtime.version) || ~isrow(meta.runtime.version) || ...
            isempty(meta.runtime.version) || any(meta.runtime.version==char(0))
        invalid('Runtime must identify MATLAB or GNU Octave and a nonempty version string.');
    end
    wireFields(meta.transform_source,kinds.transform_source, ...
        {'specification_date','pdf_sha256','transcription_sha256'},'transform_source');
    sources={'specification_date','2025-01-23'; ...
        'pdf_sha256','b8f9f86d12fd756ab1e852be4ad5b027648979b914225bfa63455144cc95baec'; ...
        'transcription_sha256','dba5bfc757fd871d5e68133b6fce75002f83c6d5d7c70d1864bda4ccd654f0c4'};
    for k=1:size(sources,1)
        name=sources{k,1};
        if ~isequal(kinds.transform_source.(name),'text')
            invalid('Transform source declarations must be JSON strings.');
        end
        textEqual(meta.transform_source.(name),sources{k,2},['transform_source.' name]);
    end
    alev4.colorSourceBinding('manifest',meta.source_binding,kinds.source_binding);
    wireFields(meta.payload,kinds.payload,{'name','byte_count','sample_count','sha256'},'payload');
    if ~isequal(kinds.payload.name,'text') || ~isequal(kinds.payload.sha256,'text')
        invalid('Payload name and hash must be JSON strings.');
    end
    textEqual(meta.payload.name,'data.bin','payload name');
    integer(meta.payload.byte_count,kinds.payload.byte_count,0,800000000,'payload byte count');
    integer(meta.payload.sample_count,kinds.payload.sample_count,0,1e8,'payload sample count');
    if ~ischar(meta.payload.sha256) || ~isrow(meta.payload.sha256) || ...
            isempty(regexp(meta.payload.sha256,'^[0-9a-f]{64}$','once'))
        invalid('Payload SHA-256 must be lowercase hexadecimal.');
    end
    % Complete strict descriptor validation occurs before hashing or reading
    % any numerical payload. The later semantic validator checks its roles.
    walkTree(meta.result,kinds.result,meta.payload,false,-1);
end

function shape=wireShape(shape,kind)
    if ~isequal(kind,'vector'), invalid('Shape must be a JSON numeric vector.'); end
    validateShape(shape); shape=double(shape(:).');
end

function count=validateShape(shape)
    if ~isa(shape,'double') || ~isreal(shape) || issparse(shape) || ~isvector(shape) || ...
            ~any(numel(shape)==[2 3]) || any(~isfinite(shape(:))) || ...
            any(shape(:)<0 | shape(:)>1e8 | shape(:)~=fix(shape(:))) || ...
            (numel(shape)==3 && shape(end)==1)
        invalid('Shape must be the canonical two- or three-dimensional native size.');
    end
    bound=1;
    for k=1:numel(shape)
        if shape(k)>0
            if shape(k)>1e8/bound, invalid('Array shape exceeds the numerical sample bound.'); end
            bound=bound*shape(k);
        end
    end
    count=prod(shape);
end

function bytes=classBytes(name)
    switch name
        case 'double', bytes=8;
        case 'uint16', bytes=2;
        case 'logical', bytes=1;
        otherwise, invalid('Only double, uint16 and logical numerical classes are supported.');
    end
end

function units=leafUnits(path,native_class)
    pieces=regexp(path,'\.','split'); name=pieces{end};
    if strcmp(native_class,'logical'), units='logical';
    elseif strcmp(name,'reference_e'), units='electrons relative^-1';
    elseif strcmp(path,'result.normalized.mosaic') || ...
            any(strcmp(path,{'result.demosaic.rgb','result.awg4.rgb'}))
        units='relative';
    elseif strcmp(path,'result.logc4.rgb'), units='LogC4';
    elseif strcmp(name,'support_radius_pixels'), units='index/count';
    else
        units=alev4.structuredBundleUtil('units',path,native_class);
    end
end

function requireTreeBound(json_depth,nodes)
    % Every descriptor contains a fields/items object or a shape array one
    % level below itself. Each child descriptor adds two container levels.
    if json_depth+1>64 || nodes>10000
        invalid('Typed tree exceeds 64 JSON container levels or 10,000 nodes.');
    end
end

function wireFields(value,kinds,names,label)
    fields(value,names,label);
    fields(kinds,names,[label ' wire kinds']);
end

function fields(value,names,label)
    if ~isstruct(value) || ~isscalar(value) || ...
            ~isequal(sort(fieldnames(value)),sort(names(:)))
        invalid([label ' must have exactly the declared fields.']);
    end
end

function integer(value,kind,low,high,label)
    if ~isequal(kind,'number') || ~isa(value,'double') || ...
            ~isreal(value) || ~isscalar(value) || ~isfinite(value) || ...
            value<low || value>high || value~=fix(value)
        invalid([label ' must be a bounded integer JSON number.']);
    end
end

function textEqual(value,expected,label)
    if ~ischar(value) || ~isrow(value) || ~strcmp(value,expected)
        invalid(['Invalid ' label '.']);
    end
end

function invalid(message)
    error('ALEV4:InvalidColorBundle','%s',message);
end
