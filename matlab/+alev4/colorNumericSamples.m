function count = colorNumericSamples(value)
%COLORNUMERICSAMPLES Bounded preflight without densifying retained arrays.
%   Count represented numeric/logical values, including sparse dimensions.
%   Repeated fields count separately, independently of copy-on-write storage.
%   Color processing supports at most 100 million retained values, 10,000
%   tree nodes and 64 container levels. This is not a peak-memory benchmark.
    count = 0;
    nodes = 0;
    visit(value, 0);

    function visit(item, depth)
        nodes = nodes + 1;
        if nodes > 10000 || depth > 64
            error('ALEV4:ColorSize', 'Color input exceeds the bounded container inventory.');
        end
        if isnumeric(item) || islogical(item)
            count = count + numel(item);
            if count > 1e8
                error('ALEV4:ColorSize', 'Color input exceeds 100 million represented values.');
            end
        elseif isstruct(item)
            names = fieldnames(item);
            if numel(item) > 10000 || numel(names) > 256 || ...
                    numel(item) * numel(names) > 10000 - nodes
                error('ALEV4:ColorSize', 'Color input has too many struct fields.');
            end
            for j = 1:numel(item)
                for k = 1:numel(names)
                    visit(item(j).(names{k}), depth + 1);
                end
            end
        elseif iscell(item)
            if numel(item) > 10000 - nodes
                error('ALEV4:ColorSize', 'Color input has too many cell entries.');
            end
            for k = 1:numel(item)
                visit(item{k}, depth + 1);
            end
        end
    end
end
