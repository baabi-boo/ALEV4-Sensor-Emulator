function [result, binding] = developSyntheticBundle(source, profile)
%DEVELOPSYNTHETICBUNDLE Develop observed RAW from a validated original bundle.
%   SOURCE has exactly kind and path. kind is single, dual, spatial, or
%   structured; path is the original basename for single/dual and the
%   original directory for spatial/structured. Existing readers validate the
%   complete original format before its selected observation is developed.
%   Direct original JSON configuration uses exact binary64 numeric tokens
%   after reader validation; no legacy decoder or source bytes are changed.
%   BINDING describes actual unchanged files; exporting the result with
%   exportColorBundle(RESULT,DIRECTORY,SOURCE) revalidates and copies them.
%   A binding alone is not an alternative to retaining those source bytes.
    if nargin~=2
        error('ALEV4:ColorBundleDevelopmentArguments', ...
            'A strict source descriptor and explicit color profile are required.');
    end
    caller_rng=rng;
    rng_guard=onCleanup(@()rng(caller_rng)); %#ok<NASGU>
    [result,binding]=alev4.colorSourceBinding('develop',source,profile);
end
