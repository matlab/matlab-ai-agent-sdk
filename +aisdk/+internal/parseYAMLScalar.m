function [value, nextIdx] = parseYAMLScalar(yamlLines, idx, key)
%parseYAMLScalar Parse a supported subset of YAML scalar syntax.
%   Returns the decoded value and the index of the first unconsumed line.
%   Supports quotes with indented continuation, plain continuation, and |, |-, >, >- blocks.
%
%   Copyright 2026 The MathWorks, Inc.
    raw = strtrim(extractAfter(yamlLines(idx), key));
    nextIdx = idx + 1;
    if startsWith(raw, "'") || startsWith(raw, """")
        [value, closed] = decodeQuotedScalar(raw);
        % Fold ordinary indented lines until the matching closing quote is found.
        while ~closed && nextIdx <= numel(yamlLines) && ...
                startsWith(yamlLines(nextIdx), " ") && strlength(strtrim(yamlLines(nextIdx))) > 0
            raw = raw + " " + strtrim(yamlLines(nextIdx));
            nextIdx = nextIdx + 1;
            [value, closed] = decodeQuotedScalar(raw);
        end
        if ~closed
            error("aisdk:skills:InvalidFrontmatter", ...
                "Unclosed quoted frontmatter value.");
        end
        return
    end

    isLiteral = any(raw == ["|", "|-"]);
    isFolded = any(raw == [">", ">-"]);
    isBlock = isLiteral || isFolded;
    parts = string.empty(1, 0);
    if ~isBlock
        parts = raw;
    end
    % Blank lines belong to blocks; a top-level key ends collection.
    while nextIdx <= numel(yamlLines)
        line = yamlLines(nextIdx);
        if ~startsWith(line, " ") && ~(isBlock && strlength(strtrim(line)) == 0)
            break
        end
        parts(end+1) = strtrim(line); %#ok<AGROW>
        nextIdx = nextIdx + 1;
    end
    % Normalize block values by omitting trailing blank lines.
    while isBlock && ~isempty(parts) && parts(end) == ""
        parts(end) = [];
    end
    if isLiteral
        value = join(parts, newline);
    elseif isFolded
        % Fold ordinary line breaks, retaining one newline per blank line.
        value = "";
        for index = 1:numel(parts)
            if index > 1
                if parts(index) == ""
                    value = value + newline;
                elseif parts(index - 1) ~= ""
                    value = value + " ";
                end
            end
            value = value + parts(index);
        end
    else
        value = join(parts, " ");
    end
end

function [value, closed] = decodeQuotedScalar(raw)
% Decode doubled apostrophes or escaped double quotes/backslashes.
    text = char(raw);
    delimiter = text(1);
    closed = false;
    value = "";
    index = 2;
    while index <= numel(text)
        current = text(index);
        if current == delimiter
            if delimiter == char(39) && index < numel(text) && text(index + 1) == delimiter
                value = value + string(delimiter);
                index = index + 2;
                continue
            end
            if index == numel(text)
                closed = true;
                return
            end
            error("aisdk:skills:InvalidFrontmatter", ...
                "Unexpected text after a quoted frontmatter value.");
        end
        if delimiter == '"' && current == '\'
            index = index + 1;
            if index > numel(text) || ~ismember(text(index), ['"', '\'])
                error("aisdk:skills:InvalidFrontmatter", ...
                    "Unsupported escape in a quoted frontmatter value.");
            end
            current = text(index);
        end
        value = value + string(current);
        index = index + 1;
    end
end
