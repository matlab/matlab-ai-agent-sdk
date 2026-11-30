function snapshot = filesystemSnapshot(paths, maxDepth, options)
%filesystemSnapshot Collect bounded metadata without reading file contents.

%   Copyright 2026 The MathWorks, Inc.

    arguments
        paths (1,:) string
        maxDepth (1,1) double {mustBeInteger, mustBeNonnegative}
        options.DirectoryReadFcn (1,1) function_handle = @dir
    end

    % Seed typed empty columns so an empty root list keeps the same table schema.
    pathParts = cell(numel(paths) + 1, 1);
    directoryParts = pathParts;
    byteParts = pathParts;
    modifiedParts = pathParts;
    pathParts{1} = strings(0, 1);
    directoryParts{1} = false(0, 1);
    byteParts{1} = zeros(0, 1);
    modifiedParts{1} = zeros(0, 1);
    for index = 1:numel(paths)
        path = paths(index);
        % Include the configured root itself, but not its external parent.
        rootEntries = options.DirectoryReadFcn(path);
        rootEntry = rootEntries(strcmp({rootEntries.name}, '.'));
        % Monitoring includes hidden entries and continues through nested skills.
        entries = aisdk.internal.boundedFilesystemEntries(path, maxDepth, ...
            IncludeHidden=true, DirectoryReadFcn=options.DirectoryReadFcn);
        entryPaths = fullfile(string({entries.folder})', string({entries.name})');
        pathParts{index + 1} = [repmat(path, numel(rootEntry), 1); entryPaths];
        directoryParts{index + 1} = [true(numel(rootEntry), 1); [entries.isdir]'];
        byteParts{index + 1} = [[rootEntry.bytes]'; [entries.bytes]'];
        modifiedParts{index + 1} = [[rootEntry.datenum]'; [entries.datenum]'];
    end
    % Build one table after collecting all roots, avoiding repeated table joins.
    snapshot = table(vertcat(pathParts{:}), vertcat(directoryParts{:}), ...
        vertcat(byteParts{:}), vertcat(modifiedParts{:}), ...
        VariableNames=["Path", "IsDirectory", "Bytes", "Modified"]);
    % Enumeration order alone does not represent a filesystem change.
    snapshot = sortrows(snapshot, "Path");
end
