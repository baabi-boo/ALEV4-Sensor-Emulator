function [result, metadata] = readColorBundle(directory)
%READCOLORBUNDLE Verify and replay a complete retained Phase 5 color result.
%   The first output preserves every retained native class, shape and stage.
%   Strict metadata and descriptor preflight precede payload allocation.
%   Actual bytes, deterministic observed-RAW reconstruction and every color
%   stage are verified. This does not authenticate stochastic camera origin.
    if nargin~=1
        error('ALEV4:ColorReadArguments','One bundle directory is required.');
    end
    caller_rng=rng;
    rng_guard=onCleanup(@()rng(caller_rng)); %#ok<NASGU>
    directory=alev4.colorBundleUtil('path',directory);
    alev4.colorBundleUtil('inventory',directory);
    identity=alev4.colorBundleUtil('identity',directory,'directory');
    manifest_path=fullfile(directory,'color.json');
    payload_path=fullfile(directory,'data.bin');
    before_manifest=alev4.colorBundleUtil('snapshot',manifest_path);
    before_payload=alev4.colorBundleUtil('snapshot',payload_path);
    [metadata,kinds]=alev4.spatialBundleUtil('readjson',manifest_path);
    alev4.colorBundleUtil('manifest',metadata,kinds);
    alev4.colorBundleUtil('inventory',directory,metadata.source_binding);
    [digest,byte_count]=alev4.spatialBundleUtil('hash',payload_path,metadata.payload.byte_count);
    if byte_count~=metadata.payload.byte_count || ~strcmp(digest,metadata.payload.sha256)
        error('ALEV4:ColorHashMismatch','Payload size or SHA-256 differs from the manifest.');
    end
    [fid,message]=fopen(payload_path,'rb','ieee-le');
    if fid<0, error('ALEV4:ColorRead','Cannot read payload: %s',message); end
    guard=onCleanup(@()closeQuietly(fid)); %#ok<NASGU>
    result=alev4.colorBundleUtil('decode',metadata.result,kinds.result,fid,metadata.payload);
    if fclose(fid)~=0, error('ALEV4:ColorRead','Closing the payload read failed.'); end
    result=alev4.colorValidateResult(result);
    source_state=alev4.colorSourceBinding('verify',directory,metadata.source_binding,result);
    alev4.colorBundleUtil('inventory',directory,metadata.source_binding);
    if ~isequal(alev4.colorBundleUtil('identity',directory,'directory'),identity) || ...
            ~isequal(alev4.colorBundleUtil('snapshot',manifest_path),before_manifest) || ...
            ~isequal(alev4.colorBundleUtil('snapshot',payload_path),before_payload)
        error('ALEV4:ColorRead','Bundle identity or files changed during validation.');
    end
    alev4.colorSourceBinding('unchanged',source_state);
end

function closeQuietly(fid)
    try, fclose(fid); catch, end
end
