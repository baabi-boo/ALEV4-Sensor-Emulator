function report = run_phase5_tests(output_dir, require_phase4)
%RUN_PHASE5_TESTS Execute post-capture color and preserved numerical gates.
%   run_phase5_tests() runs all Phase 5 suites and the complete Phase 4/Phase 3/Phase 2/Phase 1
%   numerical/ISETCam prerequisites. Missing or failed gates raise an error.
%   run_phase5_tests(path, false) runs standalone Phase 5 suites only;
%   status is core_only and phase5_passed remains FALSE.
%
%   This report covers numerical execution. Full phase acceptance also
%   requires independent demo artifacts, repeated-process verification and
%   clean pinned dependencies, as described in the Phase 5 documentation.
    if nargin < 1
        output_dir = fullfile(fileparts(fileparts(mfilename('fullpath'))), ...
            'outputs', 'phase5', 'validation');
    end
    if nargin < 2, require_phase4 = true; end
    if ~islogical(require_phase4) || ~isscalar(require_phase4)
        error('ALEV4:InvalidSetupMode', 'require_phase4 must be a logical scalar.');
    end
    if ~ischar(output_dir) || isempty(output_dir) || size(output_dir, 1) ~= 1 || ...
            any(output_dir == char(0))
        error('ALEV4:InvalidOutputPath', 'Output directory must be a nonempty character row.');
    end
    if exist(output_dir, 'file') ~= 0 && exist(output_dir, 'dir') ~= 7
        error('ALEV4:OutputDirectory', 'The output path exists and is not a directory.');
    end
    if ~isfolder(output_dir)
        [ok, message] = mkdir(output_dir);
        if ~ok, error('ALEV4:OutputDirectory', '%s', message); end
    end
    report = struct('schema_version', '1.0', 'phase', 5, ...
        'runtime_version', version, 'status', 'running', ...
        'phase5_passed', false, 'calibrated_alev4', false, ...
        'phase4_required', require_phase4);
    if exist('OCTAVE_VERSION', 'builtin')
        report.runtime = 'GNU Octave';
    else
        report.runtime = 'MATLAB';
    end
    report.phase4 = struct('status', 'not_run', 'phase4_passed', false, ...
        'reason', 'Phase 4 prerequisite has not executed.');
    destination = fullfile(output_dir, 'phase5-validation.json');
    % Invalidate any previous success before setup or numerical execution.
    % If this write itself fails, the invocation fails; an old report must
    % never substitute for the current process exit status.
    writeReport(destination, report);
    try
        setup_project(require_phase4);
        report.provenance = alev4.sourceProvenance();
        functions = {'test_phase5_profile', 'test_phase5_normalization', ...
            'test_phase5_demosaic', 'test_phase5_mapping', 'test_phase5_logc4', ...
            'test_phase5_pipeline', 'test_phase5_preview', 'test_phase5_artifacts', ...
            'test_phase5_demo', 'test_phase5_numerical_edges'};
        fields = {'profile', 'normalization', 'demosaic', 'mapping', ...
            'logc4', 'pipeline', 'preview', 'artifact_io', 'demo_contract', 'numerical_edges'};
        for k = 1:numel(functions)
            report.(fields{k}) = feval(functions{k});
            requirePassedSuite(report.(fields{k}), fields{k});
        end
        if require_phase4
            report.phase4 = run_phase4_tests( ...
                fullfile(output_dir, 'phase4-regression'), true);
            requirePriorChain(report.phase4);
            report.status = 'passed';
            report.phase5_passed = true;
        else
            report.phase4.reason = 'Standalone Phase 5 execution explicitly requested.';
            report.status = 'core_only';
        end
    catch err
        report.status = 'failed';
        report.phase5_passed = false;
        report.error = struct('identifier', err.identifier, 'message', err.message);
        writeReport(destination, report);
        rethrow(err);
    end
    writeReport(destination, report);
    fprintf('Phase 5 numerical gates passed: %d (%s %s)\n', ...
        report.phase5_passed, report.runtime, report.runtime_version);
end

function requirePriorChain(previous)
    current = previous;
    for number = 4:-1:1
        flag = sprintf('phase%d_passed',number);
        if ~passedReport(current,flag)
            error('ALEV4:Phase4Prerequisite', 'A preserved phase did not report a complete pass.');
        end
        if number == 4
            gates = {'config','core','noise','rng','sequence','spatial', ...
                'artifact_io','demo_contract','numerical_edges'};
            for k = 1:numel(gates)
                if ~isfield(current,gates{k})
                    error('ALEV4:Phase4Prerequisite', 'A required Phase 4 suite is missing.');
                end
                requirePassedSuite(current.(gates{k}),gates{k},'ALEV4:Phase4Prerequisite');
            end
        elseif number == 3
            if ~isfield(current,'iset_spatial')
                error('ALEV4:Phase4Prerequisite', 'Phase 3 ISET execution is missing.');
            end
            requirePassedSuite(current.iset_spatial,'iset_spatial','ALEV4:Phase4Prerequisite');
        elseif number == 1
            if ~isfield(current,'iset') || ~isstruct(current.iset) || ...
                    ~isscalar(current.iset) || ~isfield(current.iset,'status') || ...
                    ~passedText(current.iset.status) || ~isfield(current.iset,'test_count') || ...
                    ~positiveTestCount(current.iset.test_count)
                error('ALEV4:Phase4Prerequisite', 'Phase 1 ISET execution is missing.');
            end
        end
        if number > 1
            required = sprintf('phase%d_required',number-1);
            nested = sprintf('phase%d',number-1);
            if ~isfield(current,required) || ~trueLogical(current.(required)) || ...
                    ~isfield(current,nested)
                error('ALEV4:Phase4Prerequisite', 'A preserved prerequisite was not required.');
            end
            current = current.(nested);
        end
    end
end

function requirePassedSuite(suite, name, identifier)
    if nargin < 3, identifier = 'ALEV4:Phase5SuiteFailed'; end
    if ~isstruct(suite) || ~isscalar(suite) || ...
            ~isfield(suite, 'status') || ~passedText(suite.status) || ...
            ~isfield(suite, 'passed') || ~trueLogical(suite.passed) || ...
            ~isfield(suite, 'test_count') || ...
            ~positiveTestCount(suite.test_count) || ...
            ~isfield(suite, 'tests') || ~isstruct(suite.tests) || ...
            numel(suite.tests) ~= suite.test_count
        error(identifier, ...
            'Required suite %s did not report a complete pass.', name);
    end
    test_names = cell(1, numel(suite.tests));
    for k = 1:numel(suite.tests)
        test = suite.tests(k);
        if ~isfield(test, 'name') || ~ischar(test.name) || ...
                ~isrow(test.name) || isempty(strtrim(test.name)) || ...
                ~isfield(test, 'status') || ~passedText(test.status) || ...
                ~isfield(test, 'passed') || ~trueLogical(test.passed)
            error(identifier, ...
                'Required suite %s contains an unpassed test.', name);
        end
        test_names{k} = test.name;
    end
    if numel(unique(test_names)) ~= numel(test_names)
        error(identifier, ...
            'Required suite %s contains duplicate test group names.', name);
    end
end

function answer = positiveTestCount(value)
    answer = isnumeric(value) && isreal(value) && isscalar(value) && ...
        isfinite(value) && value >= 1 && value == fix(value);
end

function answer = trueLogical(value)
    answer = islogical(value) && isscalar(value) && value;
end

function answer = passedText(value)
    answer = ischar(value) && isrow(value) && strcmp(value,'passed');
end

function answer = passedReport(value,flag)
    answer = isstruct(value) && isscalar(value) && ...
        isfield(value,'status') && passedText(value.status) && ...
        isfield(value,flag) && trueLogical(value.(flag));
end

function writeReport(destination, report)
    bytes = unicode2native(jsonencode(report), 'UTF-8');
    fid = fopen(destination, 'wb');
    if fid < 0, error('ALEV4:ReportWrite', 'Cannot open Phase 5 validation report.'); end
    cleanup = onCleanup(@() closeQuietly(fid)); %#ok<NASGU>
    count = fwrite(fid, bytes, 'uint8');
    close_status = fclose(fid);
    if count ~= numel(bytes) || close_status ~= 0
        error('ALEV4:ReportWrite', 'Incomplete Phase 5 validation report write.');
    end
end

function closeQuietly(fid)
    try
        fclose(fid);
    catch
        % Normal completion has already closed this handle.
    end
end
