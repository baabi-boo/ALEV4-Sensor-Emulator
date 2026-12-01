function files = exportColorBundle(result, directory, source)
%EXPORTCOLORBUNDLE Publish a complete, validated synthetic color result.
%   FILES = alev4.exportColorBundle(RESULT,DIRECTORY) requires a fresh target
%   and an existing ordinary parent directory. color.json describes every
%   native leaf in the little-endian, true C row-major data.bin payload.
%   The optional strict SOURCE descriptor {kind,path} retains unchanged
%   original files under source/ and binds actual bytes and their decoded
%   observation. Without SOURCE, no original camera-file hashes are claimed.
%   Validation and bounds precede staging; exact native readback precedes
%   publication. Concurrent writers/filesystem replacement are unsupported.
    if nargin<2 || nargin>3
        error('ALEV4:ColorExportArguments','Result, directory and optional original source are required.');
    end
    caller_rng=rng;
    rng_guard=onCleanup(@()rng(caller_rng)); %#ok<NASGU>
    directory=alev4.colorBundleUtil('path',directory);
    refuseExisting(directory);
    result=alev4.colorValidateResult(result);
    binding=struct('kind','in_memory_observation'); source_state=[];
    if nargin==3
        [source_result,binding,source_state]=alev4.colorSourceBinding('develop',source,result.profile);
        alev4.colorSourceBinding('disjoint',source_state,directory);
        if ~alev4.colorSourceBinding('equal',source_result,result)
            error('ALEV4:ColorSourceMismatch', ...
                'Original source observation, configuration, geometry, masks or developed output disagree.');
        end
    end
    [tree,leaves,byte_count,sample_count]=alev4.colorBundleUtil('encode',result);
    transform_source=struct('specification_date','2025-01-23', ...
        'pdf_sha256','b8f9f86d12fd756ab1e852be4ad5b027648979b914225bfa63455144cc95baec', ...
        'transcription_sha256','dba5bfc757fd871d5e68133b6fce75002f83c6d5d7c70d1864bda4ccd654f0c4');
    meta=struct('format','ALEV4-SYNTHETIC-COLOR','schema_version','1.0', ...
        'wire_version','typed-tree-v1','byte_order','little-endian','array_order','row-major', ...
        'synthetic',true,'calibrated_alev4',false,'authentic_arriraw',false, ...
        'parameter_classification','assumed','provenance',alev4.sourceProvenance(), ...
        'runtime',alev4.spatialBundleUtil('runtime'),'transform_source',transform_source, ...
        'source_binding',binding, ...
        'payload',struct('name','data.bin','byte_count',byte_count, ...
            'sample_count',sample_count,'sha256',repmat('0',1,64)), ...
        'result',tree);
    % Check portable JSON, the newline-inclusive byte bound, every wire kind
    % and every descriptor before creating even the staging directory.
    preflight=manifestBytes(meta);
    [checked,kinds]=alev4.spatialDecodeJson(native2unicode(preflight,'UTF-8'));
    alev4.colorBundleUtil('manifest',checked,kinds);
    parent=fileparts(directory);
    staging=[tempname(parent) '.color-stage'];
    refuseExisting(staging);
    [ok,message]=mkdir(staging);
    if ~ok || ~isempty(message)
        error('ALEV4:ColorWrite','Cannot create an owned stage: %s',message);
    end
    identity=alev4.colorBundleUtil('identity',staging,'directory');
    owned_names={}; owned_identities={};
    cleanup_path=staging;
    fid=-1;
    % Explicit failure cleanup avoids Octave nested onCleanup workspaces
    % retaining their own file handles or delaying stage removal.
    try
        payload_path=fullfile(staging,'data.bin');
        [fid,file_identity]=openOwned(staging,identity,'data.bin');
        owned_names{end+1}='data.bin'; owned_identities{end+1}=file_identity;
        total=0;
        for k=1:numel(leaves)
            values=leaves{k}; precision=class(values);
            if strcmp(precision,'logical'), precision='uint8'; end
            total=total+fwrite(fid,permute(values,ndims(values):-1:1),precision);
        end
        [message,status]=ferror(fid);
        closed=fclose(fid); if closed==0, fid=-1; end
        if total~=sample_count || status~=0 || closed~=0
            error('ALEV4:ColorWrite','Incomplete numerical payload write: %s',message);
        end
        [meta.payload.sha256,actual_bytes]=alev4.spatialBundleUtil('hash',payload_path,byte_count);
        if actual_bytes~=byte_count
            error('ALEV4:ColorWrite','Payload bytes disagree with its typed descriptors.');
        end
        if ~isempty(source_state)
            [source_names,source_identities]=alev4.colorSourceBinding('copy',source_state,staging,identity);
            owned_names=[owned_names source_names]; owned_identities=[owned_identities source_identities];
        end
        manifest_bytes=manifestBytes(meta);
        [fid,file_identity]=openOwned(staging,identity,'color.json');
        owned_names{end+1}='color.json'; owned_identities{end+1}=file_identity;
        count=fwrite(fid,manifest_bytes,'uint8');
        [message,status]=ferror(fid); closed=fclose(fid); if closed==0, fid=-1; end
        if count~=numel(manifest_bytes) || status~=0 || closed~=0
            error('ALEV4:ColorWrite','Incomplete manifest write: %s',message);
        end
        decoded=alev4.readColorBundle(staging);
        if ~exactlyEqual(decoded,result)
            error('ALEV4:ColorWrite','Complete color result failed exact staged readback.');
        end
        alev4.colorSourceBinding('unchanged',source_state);
        alev4.colorBundleUtil('path',directory);
        refuseExisting(directory);
        [ok,message]=movefile(staging,directory);
        if ~ok, error('ALEV4:ColorWrite','Cannot publish color bundle: %s',message); end
        [~,stem,ext]=fileparts(staging);
        nested=fullfile(directory,[stem ext]);
        if alev4.bundlePathExists(nested)
            alev4.colorBundleUtil('removeowned',nested,identity,owned_names,owned_identities);
            error('ALEV4:ColorWrite','A concurrent destination caused nested publication.');
        end
        cleanup_path=directory;
        if alev4.bundlePathExists(staging) || ...
                ~isequal(alev4.colorBundleUtil('identity',directory,'directory'),identity)
            error('ALEV4:ColorWrite','Publication did not preserve the owned directory.');
        end
        alev4.colorBundleUtil('inventory',directory,binding);
        alev4.colorSourceBinding('unchanged',source_state);
        files=struct('directory',directory,'metadata',fullfile(directory,'color.json'), ...
            'payload',fullfile(directory,'data.bin'));
    catch observed
        closeQuietly(fid);
        try
            alev4.colorBundleUtil('removeowned',cleanup_path,identity,owned_names,owned_identities);
        catch
            % Cleanup must not conceal the original error or remove content
            % whose ownership cannot still be established.
        end
        rethrow(observed);
    end
end

function bytes=manifestBytes(meta)
    bytes=unicode2native([alev4.encodeBundleJson(meta) sprintf('\n')],'UTF-8');
    if numel(bytes)>2000000
        error('ALEV4:ColorWrite','Manifest exceeds 2,000,000 bytes.');
    end
end

function equal=exactlyEqual(actual,expected)
    equal=strcmp(class(actual),class(expected)) && ...
        isequal(size(actual),size(expected)) && isequal(actual,expected);
    if ~equal, return; end
    if isa(expected,'double')
        equal=isequal(typecast(actual(:),'uint64'),typecast(expected(:),'uint64'));
    elseif isstruct(expected)
        names=fieldnames(expected);
        for k=1:numel(names)
            if ~exactlyEqual(actual.(names{k}),expected.(names{k})), equal=false; return; end
        end
    elseif iscell(expected)
        for k=1:numel(expected)
            if ~exactlyEqual(actual{k},expected{k}), equal=false; return; end
        end
    end
end

function [fid,file_identity]=openOwned(staging,identity,name)
    if ~isequal(alev4.colorBundleUtil('identity',staging,'directory'),identity)
        error('ALEV4:ColorWrite','Staging directory identity changed.');
    end
    path=fullfile(staging,name); refuseExisting(path);
    [fid,message]=fopen(path,'wb','ieee-le');
    if fid<0, error('ALEV4:ColorWrite','Cannot create owned file: %s',message); end
    try
        file_identity=alev4.colorBundleUtil('identity',path,'regular');
    catch observed
        closeQuietly(fid);
        rethrow(observed);
    end
end

function refuseExisting(path)
    if alev4.bundlePathExists(path)
        error('ALEV4:ColorAlreadyExists','Refusing to overwrite an existing color bundle path.');
    end
end

function closeQuietly(fid)
    try, fclose(fid); catch, end
end
