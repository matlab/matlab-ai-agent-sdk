classdef MessageCatalog
%MessageCatalog Stores display, error, and LLM-facing messages for this repository

%   Copyright 2026 The MathWorks, Inc.

    properties(Constant)
        %CATALOG dictionary mapping error ids to error msgs
        Catalog = buildMessageCatalog;
    end

    methods(Static)
        function msg = getMessage(messageId, hole)
            %getMessage returns error message given a messageID and a HOLE.
            %   The value in HOLE should be ordered, where the n-th element
            %   will replace the value "{n}".

            arguments
                messageId {mustBeNonzeroLengthText}
            end
            arguments(Repeating)
                % Holes may be empty: a message forwarded from a server or
                % from the MEX gateway can come in without any text.
                hole {mustBeTextScalar}
            end

            msg = aisdk.internal.MessageCatalog.Catalog(messageId);
            if ~isempty(hole)
                for i=1:numel(hole)
                    msg = replace(msg,"{"+i+"}", hole{i});
                end
            end
        end

        function s = createCatalog()
            %createCatalog will run the initialization code and return the catalog
            %   This is only meant to get more correct test coverage reports:
            %   The test coverage reports do not include the properties initialization
            %   for Catalog from above, so we have a test seam here to re-run it
            %   within the framework, where it is reported.
            s = buildMessageCatalog;
        end
    end
end

function catalog = buildMessageCatalog
catalog = dictionary("string", "string");
catalog("aisdk:keyMustBeSpecified") = "Unable to find API key. Either set environment variable {1} or specify name-value argument ""APIKey"".";
catalog("aisdk:mustSetFunctionsForCall") = "When Tools is empty, ToolChoice must be ""none"" or ""auto"".";
catalog("aisdk:apiReturnedError") = "Server returned error indicating: ""{1}""";
catalog("aisdk:parameterUnsupportedByResponsesAPI") = "The OpenAI Responses API does not support ""{1}"". To use it, create the client with aisdk.LLMClient(""openai"", ...).";
catalog("aisdk:unreadableResponse") = "Unable to read the reply from ""{1}"" as an OpenAI Responses API response.";
catalog("aisdk:responseIsChatCompletions") = "The reply from ""{1}"" is a Chat Completions response. Create the client with aisdk.LLMClient(""openai"", ...) instead.";
catalog("aisdk:client:missingAPIKey") = "Server rejected the request: ""{1}"". Set the APIKey property of the client.";
catalog("aisdk:apiReturnedIncompleteJSON") = "Model output is invalid JSON: {1}";
catalog("aisdk:modelReturnedNoOutput") = "Model failed to return output.";
catalog("aisdk:stream:responseStreamer:InvalidInput") = "Unable to stream model output.";
catalog("aisdk:unsupportedDatatypeInPrototype") = "Invalid argument data type. Field values of struct must be numeric, string, logical, or categorical.";
catalog("aisdk:incorrectResponseFormat") = "Response format must be ""text"", ""json"", a struct containing example output, or a string scalar containing a JSON schema.";
catalog("aisdk:requiredArgumentNotFound") = "Model did not generate required input argument {1}.";
catalog("aisdk:anonymousFunctionRequiresName") = "Unable to derive tool name from an anonymous function. Specify the Name name-value argument.";
catalog("aisdk:duplicateArgumentNames") = "Argument names must be unique.";
catalog("aisdk:duplicateToolNames") = "Tool name ""{1}"" is not unique.";
catalog("aisdk:reservedToolName") = "Tool name ""{1}"" is reserved for a built-in tool. Choose a different name by specifying the Name name-value argument.";
catalog("aisdk:reservedMCPToolName") = "Tool name ""{1}"" is reserved for a built-in tool.";
catalog("aisdk:invalidToolCallArguments") = "Unable to convert tool arguments to struct: {1}";
catalog("aisdk:llmToolArgument:complexValueInPrototype") = "Numeric values in tool argument prototypes must be real.";
catalog("aisdk:llmToolArgument:arrayShapeNotSupported") = "Argument {1} must be a scalar, row vector, or column vector.";
catalog("aisdk:llmToolArgument:characterShapeNotSupported") = "Character argument ""{1}"" must be a row vector. To pass multiple text values in a column, use a string array.";
catalog("aisdk:llmToolArgument:invalidSize") = "Size must be [1 N] or [N 1], where N is a positive integer or NaN.";
catalog("aisdk:llmToolArgument:sizeRequiresSingleFieldPrototype") = "Size can only be used when specifying a single argument. Create separate LLMToolArgument objects to specify multiple arguments with sizes.";
catalog("aisdk:llmToolArgument:emptyPrototype") = "Array prototypes must contain at least one element. Use a nonempty example or define the array by name with DataType and Size.";
catalog("aisdk:llmToolArgument:prototypeWithDataType") = "A struct prototype and DataType cannot be specified together.";
catalog("aisdk:llmToolArgument:invalidDataType") = "DataType must be ""number"", ""integer"", ""boolean"", ""string"", or """" to leave it unspecified. Use Size to define an array.";
catalog("aisdk:invalidArrayArgument") = "Argument ""{1}"" is not a supported vector. Supply a row or column vector of numeric, logical, or text values.";
catalog("aisdk:unsupportedMATLABType") = "Unable to convert data type ""{1}"" to JSON schema. Data type must be numeric, logical, string, or char.";
catalog("aisdk:missingTypeAnnotation") = "Unable to infer data type of argument ""{1}"". Specify the class in an arguments block or set the DataType name-value argument.";
catalog("aisdk:invalidFunctionDefinition") = "First argument must be a function handle or an mcpHTTPClient object.";
catalog("aisdk:invalidClientType") = "Client must be an OpenAIClient, OpenAIResponsesClient, or OllamaClient object.";
catalog("aisdk:llmToolArgument:invalidInput") = "First argument must be a string scalar or a structure array.";
catalog("aisdk:llmToolArgument:nonScalarRequired") = "Required must be a scalar logical when constructing a single LLMToolArgument.";
catalog("aisdk:llmToolArgument:nonScalarNameValue") = "NameValue must be a scalar logical when constructing a single LLMToolArgument.";
catalog("aisdk:invalidToolArguments") = "Tool arguments must be a struct or LLMToolArgument object.";
catalog("aisdk:invalidFunctionCall") = "Unrecognized tool {1}.";
catalog("aisdk:message:InvalidToolCallID") = "Tool call ID must be empty or a string scalar.";
catalog("aisdk:unsupportedToolType") = "Tools must only contain LocalLLMTool and MCPTool objects.";
catalog("aisdk:workspaceRequiresMultipleOutputs") = "When Workspace is ""agent"", the underlying function must return one or more output arguments for the LLM to process, as well as the updated agent workspace.";
catalog("aisdk:workspaceDoesNotSupportVarargout") = "Functions that return varargout are not supported for tools that operate on the agent workspace.";
catalog("aisdk:client:InvalidMessageInput") = "Messages must be a string scalar, character vector, or LLMMessage array.";
catalog("aisdk:message:NotAnImage") = "Unable to read image from ""{1}"".";
catalog("aisdk:message:InvalidImageSource") = "Image must be a file path, URL, or numeric array.";
catalog("aisdk:message:InvalidImageDimensions") = "Size of image data must be m-by-n or m-by-n-by-3.";
catalog("aisdk:message:InvalidLogicalImageDimensions") = "Size of logical image data must be m-by-n.";
catalog("aisdk:message:InvalidTextContent") = "Message content must be a string scalar or character vector.";
catalog("aisdk:tool:arrayHeader") = "{1} LLMTool array with tools:";
catalog("aisdk:message:arrayHeader") = "{1} LLMMessage array with messages:";
catalog("aisdk:vararginInInputs") = "Unable to derive input arguments because the function signature contains varargin. Specify the InputArguments name-value argument.";
catalog("aisdk:cannotInferInputArguments") = "Unable to derive input arguments from the function metadata. Specify the InputArguments name-value argument.";
catalog("aisdk:varargoutInOutputs") = "Unable to derive output arguments because the function signature contains varargout. Specify the OutputArguments name-value argument.";
catalog("aisdk:unknownOutputCount") = "Unable to derive output arguments because the function has an unknown number of outputs. Specify the OutputArguments name-value argument.";
catalog("aisdk:nestedFunctionRequiresExplicitDefinition") = "Unable to derive function arguments from a nested function. Specify the InputArguments and OutputArguments name-value arguments.";
catalog("aisdk:confirmDialog:title") = "MATLAB AI Agent SDK";
catalog("aisdk:confirmDialog:header") = "The agent wants to evaluate the tool ""{1}"".";
catalog("aisdk:confirmDialog:nameLabel") = "Name";
catalog("aisdk:confirmDialog:argumentsLabel") = "Arguments";
catalog("aisdk:confirmDialog:feedbackLabel") = "Feedback";
catalog("aisdk:confirmDialog:feedbackPlaceholder") = "(Optional message to the agent)";
catalog("aisdk:confirmDialog:approveButton") = "Approve";
catalog("aisdk:confirmDialog:approveAlwaysButton") = "Always Approve";
catalog("aisdk:confirmDialog:denyButton") = "Deny";
catalog("aisdk:agent:approvalFcnFailed") = "Tool approval function returned an error: ""{1}"".";
catalog("aisdk:agent:approvalFcnFailedNoMessage") = "Tool approval function returned an error.";
catalog("aisdk:agent:approvalDecisionNotStruct") = "Tool approval function must return a scalar struct with fields ""Approved"", ""Permanent"", and ""Reason"". It returned a value of class ""{1}"".";
catalog("aisdk:agent:approvalDecisionMissingField") = "Tool approval function returned a struct without the required field ""{1}"".";
catalog("aisdk:agent:approvalDecisionFlagNotLogical") = "Tool approval function must return field ""{1}"" as a logical scalar.";
catalog("aisdk:agent:approvalDecisionReasonNotText") = "Tool approval function must return field ""Reason"" as a string scalar or character vector.";
catalog("aisdk:agent:approvalDisplayApproved") = "[user approved tool call to {1}]";
catalog("aisdk:agent:approvalDisplayApprovedWithMessage") = "[user approved tool call to {1} with message: {2}]";
catalog("aisdk:agent:approvalDisplayApprovedPermanently") = "[user permanently approved tool calls to {1}]";
catalog("aisdk:agent:approvalDisplayApprovedPermanentlyWithMessage") = "[user permanently approved tool calls to {1} with message: {2}]";
catalog("aisdk:agent:approvalDisplayDenied") = "[user denied tool call to {1}]";
catalog("aisdk:agent:approvalDisplayDeniedWithMessage") = "[user denied tool call to {1} with message: {2}]";
catalog("aisdk:agent:approvalDisplayUnavailable") = "[approval unavailable for tool call to {1}]";
catalog("aisdk:agent:approvalDisplayUnavailableWithMessage") = "[approval unavailable for tool call to {1} with message: {2}]";
catalog("aisdk:agent:denialCodeUserCanceled") = "user canceled";
catalog("aisdk:agent:denialCodeApprovalUnavailable") = "approval unavailable";
catalog("aisdk:agent:noApprovalToReset") = "Unable to reset approval for tool ""{1}"" because the tool is not in the UserApprovedTools property.";
catalog("aisdk:uiconfirm:noUserAvailable") = "Unable to request approval for tool call in a batch job.";
catalog("aisdk:skills:DirectoryNotFound") = "Unrecognized skills directory ""{1}"".";
catalog("aisdk:skills:NoSkillsConfigured") = "Unable to load skills because the SkillDirectories property of the agent is empty.";
catalog("aisdk:skills:EmptyResourcePath") = "Resource path must not be empty.";
catalog("aisdk:skills:DuplicateSkillName") = "Duplicate skill name ""{1}"" found in: {2}."; % DuplicateSkillName: {1} = frontmatter name, {2} = paths to both SKILL.md files.
catalog("aisdk:skills:SkillInRootDirectory") = "Invalid skill directory {1}. Each SKILL.md file must be inside a named subdirectory, for example, {1}/my-skill/SKILL.md.";
catalog("aisdk:skills:InvalidFrontmatterName") = "Invalid SKILL.md file. Skill name in {1} must be between 1 and 64 characters long and contain only lowercase letters, digits, and single internal hyphens.";
catalog("aisdk:skills:InvalidFrontmatterDescriptionLength") = "Invalid SKILL.md file. Skill description in {1} must contain at most 1024 characters.";

% --- LLM messages ---
catalog("aisdk:prompt:catalogPreamble") = "You have access to the following skills. Use the loadSkill tool to load a skill's full instructions when relevant to the current task. After loading a skill, load each referenced file that is relevant to the current task.";
catalog("aisdk:tool:SkillNotFound") = "Unrecognized skill name ""{1}"".";
catalog("aisdk:tool:ResourceNotFound") = "Unrecognized resource name ""{1}"" for skill ""{2}"".";
catalog("aisdk:tool:AvailableSkills") = "Available skills are: {1}.";
catalog("aisdk:tool:AvailableResources") = "For skill ""{1}"", resources must be one of: {2}.";
catalog("aisdk:mcpClient:nonScalarURL") = "MCP server URL must be a string scalar or character vector.";
catalog("aisdk:mcpClient:urlEndpointRequiresHttpTransport") = "To specify the MCP server as a URL, the transport protocol must be ""streamable-http"" or ""sse"".";
catalog("aisdk:mcpClient:httpTransportRequiresUrl") = "When Transport=""{1}"", the endpoint must start with ""http://"" or ""https://"". To start a local command, specify Transport=""stdio"" instead.";
catalog("aisdk:mcpClient:reservedToolName") = "Tool name ""{1}"" is reserved for a built-in tool. Set the ToolPrefix property of the client.";
catalog("aisdk:mcpClient:invalidToolPrefix") = "ToolPrefix must start with a letter and contain only letters, digits, and underscores.";
catalog("aisdk:mcpClient:oddNameValuePairs") = "Arguments after the tool name must be name-value pairs.";
catalog("aisdk:mcpClient:badRequest") = "The server rejected the connection with Bad Request. Check that the URL and transport type are correct: a server that expects streamable HTTP rejects SSE connections, and the other way round.";
catalog("aisdk:mcpClient:unauthorized") = "MCP servers that require authentication are not supported.";
catalog("aisdk:mcpClient:forbidden") = "The MCP server denied access.";
catalog("aisdk:mcpClient:notFound") = "The MCP server endpoint was not found. Check that the URL is correct.";
catalog("aisdk:mcpClient:methodNotAllowed") = "The server returned Method Not Allowed. Check that the URL and transport type are correct.";
catalog("aisdk:mcpClient:badGateway") = "The MCP server is unreachable (bad gateway). Check that the server is running.";
catalog("aisdk:mcpClient:hostNotFound") = "Host not found. Check that the URL is correct.";
catalog("aisdk:mcpClient:connectionRefused") = "Connection refused. Check that the server is running and the port is correct.";
catalog("aisdk:mcpClient:connectionTimeout") = "Connection timed out. The server may be unreachable or the TimeOut value may be too low.";
catalog("aisdk:mcpClient:stdioNotFound") = "The MCP server command was not found. Check that it is installed and on PATH.";
catalog("aisdk:mcpClient:stdioPermission") = "Permission denied when starting the MCP server. Check the file permissions.";
% The remaining messages come from outside MATLAB - the MEX gateway or the
% MCP server - and are reported verbatim.
catalog("aisdk:mcpClient:internalError") = "{1}";
catalog("aisdk:mcpClient:serverError") = "{1}";
end
