classdef tparseYAMLScalar < matlab.unittest.TestCase
% Tests for the supported YAML scalar subset.

%   Copyright 2026 The MathWorks, Inc.

    properties (TestParameter)
        QuotedDescription = struct( ...
            'singleQuoted', struct('Source', "'Use MATLAB''s tools.'", ...
                'Expected', "Use MATLAB's tools."), ...
            'doubleQuoted', struct('Source', """Use \""tools\"" at C:\\work.""", ...
                'Expected', "Use ""tools"" at C:\work."))
        MultilineQuotedDescription = struct( ...
            'singleQuoted', struct('Lines', ["description: 'Use MATLAB''s"; "  tools.'"; "license: MIT"], ...
                'Expected', "Use MATLAB's tools."), ...
            'doubleQuoted', struct('Lines', ["description: ""Use \""tools\"" at"; "  C:\\work."""; "license: MIT"], ...
                'Expected', "Use ""tools"" at C:\work."))
        InvalidQuotedDescription = struct('unclosedSingleQuote', "'Missing end", ...
            'unclosedDoubleQuote', """Missing end", ...
            'unsupportedEscape', """Use \q""")
        BlockIndicator = {"|", "|-", ">", ">-"}
        LiteralIndicator = {"|", "|-"}
        FoldedIndicator = {">", ">-"}
    end

    methods (Test, TestTags = {'Unit'})
        function parseYAMLScalar_withQuotedText_decodesText(testCase, QuotedDescription)
            % description: 'Use MATLAB''s tools.'
            % Decoded: Use MATLAB's tools.
            % description: "Use \"tools\" at C:\\work."
            % Decoded: Use "tools" at C:\work.
            lines = ["description: " + QuotedDescription.Source; "license: MIT"];

            [value, nextIdx] = aisdk.internal.parseYAMLScalar(lines, 1, "description:");

            testCase.verifyEqual(value, QuotedDescription.Expected);
            testCase.verifyEqual(nextIdx, 2);
        end

        function parseYAMLScalar_withQuotedContinuation_joinsAndDecodesText(testCase, MultilineQuotedDescription)
            % description: 'Use MATLAB''s
            %   tools.'
            % Decoded: Use MATLAB's tools.
            % description: "Use \"tools\" at
            %   C:\\work."
            % Decoded: Use "tools" at C:\work.
            lines = MultilineQuotedDescription.Lines;

            [value, nextIdx] = aisdk.internal.parseYAMLScalar(lines, 1, "description:");

            testCase.verifyEqual(value, MultilineQuotedDescription.Expected);
            testCase.verifyEqual(nextIdx, 3);
        end

        function parseYAMLScalar_withInvalidQuotedText_throwsInvalidFrontmatter(testCase, InvalidQuotedDescription)
            % Invalid examples:
            % description: 'Missing end
            % description: "Missing end
            % description: "Use \q"
            lines = "description: " + InvalidQuotedDescription;

            testCase.verifyError(@() aisdk.internal.parseYAMLScalar(lines, 1, "description:"), ...
                "aisdk:skills:InvalidFrontmatter");
        end

        function parseYAMLScalar_withFoldedLines_joinsWithSpace(testCase, FoldedIndicator)
            % description: >       (also >-)
            %   line one.
            %   line two.
            % license: MIT
            % Decoded: line one. line two.
            lines = ["description: " + FoldedIndicator; "  line one."; "  line two."; "license: MIT"];

            [value, nextIdx] = aisdk.internal.parseYAMLScalar(lines, 1, "description:");

            testCase.verifyEqual(value, "line one. line two.");
            testCase.verifyEqual(nextIdx, 4);
        end

        function parseYAMLScalar_withLiteralParagraphs_preservesBlankLine(testCase, LiteralIndicator)
            % description: |       (also |-)
            %   line one.
            %   line two.
            %
            %   Triggers include pricing.
            % license: MIT
            % Decoded:
            % line one.
            % line two.
            %
            % Triggers include pricing.
            lines = ["description: " + LiteralIndicator; "  line one."; "  line two."; ...
                ""; "  Triggers include pricing."; "license: MIT"];

            [value, nextIdx] = aisdk.internal.parseYAMLScalar(lines, 1, "description:");

            testCase.verifyEqual(value, ...
                "line one." + newline + "line two." + newline + newline + "Triggers include pricing.");
            testCase.verifyEqual(nextIdx, 6);
        end

        function parseYAMLScalar_withFoldedParagraphs_preservesParagraphBreak(testCase, FoldedIndicator)
            % description: >       (also >-)
            %   First line.
            %   Second line.
            %
            %   Triggers include pricing.
            % license: MIT
            % Decoded:
            % First line. Second line.
            % Triggers include pricing.
            lines = ["description: " + FoldedIndicator; "  First line."; "  Second line."; ...
                ""; "  Triggers include pricing."; "license: MIT"];

            [value, nextIdx] = aisdk.internal.parseYAMLScalar(lines, 1, "description:");

            testCase.verifyEqual(value, ...
                "First line. Second line." + newline + "Triggers include pricing.");
            testCase.verifyEqual(nextIdx, 6);
        end

        function parseYAMLScalar_withTrailingBlankLines_omitsTerminalLineBreaks(testCase, BlockIndicator)
            % description: |       (also |-, >, >-)
            %   Paragraph.
            %   [indentation-only blank line]
            % [empty line]
            % license: MIT
            % Decoded: Paragraph. (no terminal newline)
            lines = ["description: " + BlockIndicator; "  Paragraph."; "  "; ""; "license: MIT"];

            [value, nextIdx] = aisdk.internal.parseYAMLScalar(lines, 1, "description:");

            testCase.verifyEqual(value, "Paragraph.");
            testCase.verifyEqual(nextIdx, 5);
        end

        function parseYAMLScalar_withPlainContinuation_joinsWithSpace(testCase)
            % description: This is a long
            %   description that continues
            % license: MIT
            % Decoded: This is a long description that continues
            lines = ["description: This is a long"; "  description that continues"; "license: MIT"];

            [value, nextIdx] = aisdk.internal.parseYAMLScalar(lines, 1, "description:");

            testCase.verifyEqual(value, "This is a long description that continues");
            testCase.verifyEqual(nextIdx, 3);
        end
    end
end
