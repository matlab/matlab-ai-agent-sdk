function [entries, folderDepths] = boundedFilesystemEntries(path, maxDepth, options)
%boundedFilesystemEntries Enumerate entries within a folder-depth boundary.
% The starting folder is depth zero; filenames do not add to the depth.
% folderDepths records each entry's containing-folder depth during traversal.

%   Copyright 2026 The MathWorks, Inc.

    arguments
        path (1,1) string
        maxDepth (1,1) double {mustBeInteger, mustBeNonnegative}
        options.StopAtFile (1,1) string = ""
        options.IncludeHidden (1,1) logical = false
        options.DirectoryReadFcn (1,1) function_handle = @dir
    end

    [entries, folderDepths] = walk(path, 0);

    function [entries, folderDepths] = walk(folder, depth)
        entries = options.DirectoryReadFcn(folder);
        entries = entries(:);
        names = string({entries.name});
        % A descendant marker owns its subtree; the starting folder still contributes files.
        if depth > 0 && options.StopAtFile ~= "" && isfile(fullfile(folder, options.StopAtFile))
            entries = entries([]);
            folderDepths = zeros(0, 1);
            return
        end
        % Never follow aliases back to this folder or its parent.
        keep = ~ismember(names, [".", ".."]);
        % Discovery skips hidden entries; change monitoring includes them.
        if ~options.IncludeHidden
            keep = keep & ~startsWith(names, ".");
        end
        % At the boundary, retain sibling files but do not enter child folders.
        if depth == maxDepth
            keep = keep & ~[entries.isdir];
        end
        entries = entries(keep);
        folderDepths = repmat(depth, numel(entries), 1);
        % Only retained folders are visited, so traversal stops at the boundary.
        children = entries([entries.isdir]);
        for child = children'
            [childEntries, childDepths] = walk(fullfile(folder, child.name), depth + 1);
            entries = [entries; childEntries]; %#ok<AGROW>
            folderDepths = [folderDepths; childDepths]; %#ok<AGROW>
        end
    end
end
