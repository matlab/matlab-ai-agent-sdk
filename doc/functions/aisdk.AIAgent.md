# aisdk.AIAgent
<a id="aisdkaiagent"></a>

Build AI agent
## Description
<a id="description"></a>

Use an `aisdk.AIAgent` object to build and run AI agents inside
MATLAB&#x00AE;.
## Creation
<a id="creation"></a>
### Description
<a id="description-1"></a>

`agent = aisdk.AIAgent(client)`
creates an `aisdk.AIAgent` object with the specified LLM client
`client`.

`agent = aisdk.AIAgent(client,Name=Value)`
specifies additional options using one or more name-value arguments. For example, to limit
the maximum number of tool calling iterations to 10, set
`MaxIterations` to `10`.
### `client` — LLM client
<a id="client"></a>

`OpenAIClient` | `OllamaClient`

LLM client, specified as an [`OpenAIClient`](OpenAIClient.md) or [`OllamaClient`](OllamaClient.md) object.

Create a client by using the [`aisdk.LLMClient`](aisdk.LLMClient.md) function.

This argument sets the `Client` property.

Data Types: `OpenAIClient` | `OllamaClient`
### Name-Value Arguments
<a id="name-value-arguments"></a>

Specify optional pairs of arguments as
`Name1=Value1,...,NameN=ValueN`, where `Name` is
the argument name and `Value` is the corresponding value.
Name-value arguments must appear after other arguments, but the order of the
pairs does not matter.

Example: `aisdk.AIAgent(client,MaxIterations=10)` limits the maximum number
of iterations to 10.

#### Agent Properties
<a id="agent-properties"></a>

These properties can be set using name-value arguments.

[`SystemPrompt`](#systemprompt) | [`Tools`](#tools) | [`Messages`](#messages) | [`Workspace`](#workspace) | [`DisplayMode`](#displaymode) | [`MaxIterations`](#maxiterations) | [`ApprovalFcn`](#approvalfcn) | [`SkillDirectories`](#skilldirectories)
## Properties
<a id="properties"></a>
### `Client` — LLM client
<a id="client-1"></a>

`OpenAIClient` | `OllamaClient`

LLM client, specified as an [`OpenAIClient`](OpenAIClient.md) or [`OllamaClient`](OllamaClient.md) object.

Data Types: `OpenAIClient` | `OllamaClient`
### `SystemPrompt` — System prompt
<a id="systemprompt"></a>

`[]` (default) | string scalar

System prompt, specified as a string scalar.

The system prompt is a natural language description that provides the framework in
which a large language model generates its responses. The system prompt can include
instructions about tone, communication style, language, and so on.

Data Types: `string`
### `Tools` — LLM tools
<a id="tools"></a>

`[]` (default) | `LocalLLMTool` | `MCPTool` | LLM tool array

LLM tools, specified as one or more [`LocalLLMTool`](LocalLLMTool.md) objects, [`MCPTool`](MCPTool.md) objects, or a combination of both.

Each tool must have a unique name.

Data Types: `LocalLLMTool` | `MCPTool`
### `Messages` — Message history
<a id="messages"></a>

`[]` (default) | LLM message array

Message history, specified as an array of LLM messages.

LLM message arrays can contain one or more of these objects:

- [`aisdk.LLMTextMessage`](aisdk.LLMTextMessage.md)

- [`aisdk.LLMImageMessage`](aisdk.LLMImageMessage.md)

- [`aisdk.LLMToolCallMessage`](aisdk.LLMToolCallMessage.md)

- [`aisdk.LLMToolResultMessage`](aisdk.LLMToolResultMessage.md)

When you use the [`run`](run.md)
function, the software automatically updates the message history.

You can provide the agent with an initial message history for:

- One-shot prompting.

- Providing a summary of a previous conversation.

- Creating subagents.

Data Types: `aisdk.LLMTextMessage` | `aisdk.LLMImageMessage` | `aisdk.LLMToolCallMessage` | `aisdk.LLMToolResultMessage`
### `Workspace` — Agent workspace
<a id="workspace"></a>

structure

Agent workspace, specified as a structure.

Instead of providing data to an LLM directly, you can store the data in the agent
workspace and configure tools to read and write to parts of the agent workspace. For
example, use this for large amounts of data, matrices, or data types that cannot be converted to
JSON data types, such as complex numbers or custom classes.

To configure a tool to operate on the agent workspace, set the
`Workspace` property of the tool to `"agent"`. The
underlying function must be configured as follows:

- The first input argument must be a structure representing the input agent
workspace.

- The last output argument must be a structure representing the updated agent workspace
after tool execution.

- Do not add either of the workspace arguments to the tool as an
`aisdk.LLMToolArgument` object.

- The agent does not directly interact with the agent workspace. To let the agent
generate a response or decide on next steps, add one or more additional output
arguments. For example:

  - Add an output argument that describes the outcome of the tool call to the
agent in natural language.
  - Add an output argument that contains the parts of the result that are
relevant to the agent. For example, if you have a tool that calculates the
eigenvalues of a large matrix in the workspace, then you can return the top
three largest eigenvalues as a separate output argument.

Ensure that any workspace field names that the underlying function uses are
defined in the `Workspace` property of the agent before the agent calls the
tool.

For example, configure the underlying function as follows:

```
function [out1,...,outM,agentWorkspace] = myFunction(agentWorkspace,in1,...,inN)
...
end
```

Then, create an LLM tool by using the [`aisdk.LLMTool`](aisdk.LLMTool.md)
function.

```
tool = aisdk.LLMTool(@myFunction,Workspace="agent");

```

For an example of how to configure a tool to operate on the agent workspace, see
[`Configure Tool to Use Agent Workspace`](#configure-tool-to-use-agent-workspace).

Example: `struct(x = randn(100),y = dlarray(1:10))`

Data Types: `struct`
### `DisplayMode` — Option for displaying messages in the MATLAB Command Window
<a id="displaymode"></a>

`"detailed"` (default) | `"off"`

Option for displaying messages in the MATLAB Command Window, specified as `"detailed"` or
`"off"`.

When `DisplayMode` is set to `"detailed"`, the
agent prints information about each step of the agentic loop, including tool calls and
responses.

You can also view the chat history of the agent, including tool calls and responses,
by using the `Messages` property.

Data Types: `string`
### `MaxIterations` — Maximum number of agent iterations per run
<a id="maxiterations"></a>

25 (default) | positive integer

Maximum number of agent iterations per run, specified as a positive integer.

Agents can attempt more than one agent iteration during a single execution of the
[`run`](run.md)
function. To avoid getting stuck in the loop, limit the maximum number of agent
iterations.

For example, agents can attempt more than one tool call. If a tool is misconfigured,
then an agent can get stuck trying and failing to call the same tool repeatedly.

For more information on the agentic loop, see [`Algorithms`](#algorithms).

Data Types: `double`
### `ApprovalFcn` — Tool approval function
<a id="approvalfcn"></a>

function handle

Tool approval function, specified as a function handle.

The software calls the tool approval function when the agent tries to call a tool that requires human approval.

By default, the software opens a confirmation dialog that lets you approve or deny a tool call. If the tool's `ApprovalRequest` property is set to `"once"`, then you can also choose to approve the tool automatically for the remainder of the agent session.

A custom approval function must fulfill these requirements:
- The function must have two positional input arguments.
- The first argument must be the tool.
- The second argument must be the tool arguments returned by the tool call.
- The function must have one output argument. The output argument must be a struct with these fields:
  - `Approved` - `true` or `false`. This field indicates whether the tool is approved or not.
  - `Permanent` - `true` or `false`. This field indicates whether the tool requires approval the next time the agent tries to call it.
  - `Reason` - string scalar. This field explains the approval decision. The field must exist, but can be set to `""`.

For example, this function requests human approval in the MATLAB Command Window. 
```
function result = myApprovalFcn(tool,toolArgument)

prompt = "The agent wants to call the tool " + tool.Name + ...
    " with arguments " + jsonencode(toolArgument) + ...
    ". Do you approve this tool call? Y/N [Y]: ";
txt = input(prompt,"s");
if isempty(txt)
    txt = "Y";
end

if strcmp(txt,"Y")
    result.Approved = true;
    result.Permanent = tool.ApprovalRequest == "once";
else
    result.Approved = false;
    result.Permanent = false;
end

result.Reason = input("(Optional) Provide a reason: ","s");
end
```
Example: `@myApprovalFcn`

Data Types: `function_handle`
### `SkillDirectories` — Skill directories
<a id="skilldirectories"></a>

`[]` (default) | string scalar | string array | character vector | cell array of character vectors

Skill directories, specified as a string scalar, string array, character vector, or cell array of character vectors. 

For example, if you have a skill directory of the
form:

```
my-skill-directory/
  my-favorite-skill/
    SKILL.md
    references/
      my-supplemental-information.md
  my-second-favorite-skill/
    SKILL.md
```
Then to give the agent access to the skills, set `SkillDirectories` to `"my-skill-directory"`.

The skill directory can contain one or more skill directories. For example, if you have a skill directory of the form:

```
my-skill-directory/
  engineering-skills/
    build-engine/
      SKILL.md
    test-battery/
      SKILL.md
  mathematics-skills/
    find-counter-example/
      SKILL.md
    prove-p-equals-np/
      SKILL.md
```

Then you can specify `SkillDirectories` as `"my-skill-directory"`, `"my-skill-directory/engineering-skills"`, 
or `"my-skill-directory/mathematics-skills"`, depending on which skills you want to provide to the agent.

When you specify the `SkillDirectories` property, the software also sets the [`Skills`](#skills) 
property. Each subfolder that contains a `SKILL.md` file becomes an available skill.

The software checks subfolders up to six levels deep. For example, the software finds a skill in `my-skill-directory/subfolder1/subfolder2/.../subfolder6/SKILL.md`.

When you run an agent, the software adds the names and short descriptions of the available skills to the 
system prompt. The agent can decide to load a skill into its message history. You can also choose to load
a skill by using the [`loadSkill`](loadSkill.md) function.

Example: `SkillDirectories="./my-skills"`

Example: `SkillDirectories=["./skills", "./shared-skills"]`

Data Types: `string` | `char` | `cell`

### `Skills` — Names of skills the agent can load
<a id="skills"></a>

Read-only: `[]` (default) | string scalar | string array

This property is read-only.

Names of skills the agent can load, specified as a string scalar or string array.

Specify the skills by setting the [`SkillDirectories`](#skilldirectories) name-value argument.

Data Types: `string`

### `ContextUsage` — Fraction of model context used
<a id="contextusage"></a>

Read-only: `NaN` | positive scalar

This property is read-only.

Fraction of model context used, specified as `NaN` or as a positive
scalar.

The context usage increases during each run of the agent. When the context usage
grows above 1, the model cannot keep track of the beginning of the conversation and the
response quality can degrade. Some models may error or display other unexpected
behavior. To avoid this degradation, consider summarizing the conversation and starting
a new agent when the context usage grows too large.

The software calculates the context usage based on the
`ContextSize` property of the underlying LLM client
`client`. By default, the context size, and therefore the context
usage, is `NaN`.

Data Types: `double`
### `NumInputTokens` — Cumulative number of input tokens
<a id="numinputtokens"></a>

Read-only: 0 (default) | nonnegative integer

This property is read-only.

Cumulative number of input tokens, returned as a nonnegative integer.

Each time you run the agent by using the `run` function, the
software adds the number of input tokens used during the run to
`NumInputTokens`.

Data Types: `double`
### `NumCachedInputTokens` — Cumulative number of cached input tokens
<a id="numcachedinputtokens"></a>

Read-only: 0 (default) | nonnegative integer

This property is read-only.

Cumulative number of cached input tokens, returned as a nonnegative integer.

Data Types: `double`
### `NumOutputTokens` — Cumulative number of output tokens
<a id="numoutputtokens"></a>

Read-only: 0 (default) | nonnegative integer

This property is read-only.

Cumulative number of output tokens, returned as a nonnegative integer.

Each time you run the agent by using the `run` function, the
software adds the number of output tokens generated during the run to
`NumOutputTokens`.

Data Types: `double`
### `NumTotalTokens` — Cumulative number of tokens
<a id="numtotaltokens"></a>

Read-only: 0 (default) | nonnegative integer

This property is read-only.

Cumulative number of tokens, returned as a nonnegative integer.

Each time you run the agent by using the `run` function, the
software adds the number of input tokens used and output tokens generated during the run
to `NumTotalTokens`.

`NumTotalTokens` is equal to the sum of
`NumInputTokens` and `NumOutputTokens`.

Data Types: `double`
### `UserApprovedTools` — Names of tools permanently approved by the user
<a id="userapprovedtools"></a>

Read-only: string scalar | string vector

This property is read-only.

Names of tools permanently approved by the user, returned as a string scalar or string vector.

Use the `UserApprovedTools` property to check which tools the agent can evaluate without needing additional human approval.

When you permanently approve a tool that has `ApprovalRequest` set to `"once"`, the software adds the name of that tool to `UserApprovedTools`. When you reset the approval status of the agent's tools by using the `resetApproval` function, the software removes those tools from `UserApprovedTools`.

If you save and load an agent, the software automatically resets the approval status of the agent's tools.

Data Types: `string`
## Object Functions
<a id="object-functions"></a>

| Function | Description |
| --- | --- |
| [`run`](run.md) | Run AI agent |
| [`loadSkill`](loadSkill.md) | Load skill into agent |
| [`resetApproval`](resetApproval.md) | Reset tool approvals |

## Examples
<a id="examples"></a>
### Create Chat With LLM
<a id="create-chat-with-llm"></a>

This example shows how to create a conversation with an LLM and
automatically keep track of the message history by using the [`aisdk.AIAgent`](aisdk.AIAgent.md) function.

Create the agent from an LLM client `client` by using the [`aisdk.AIAgent`](aisdk.AIAgent.md) function. Provide a system prompt.

```
systemPrompt = "Reply as if you are writing telegrams.";
agent = aisdk.AIAgent(client,SystemPrompt=systemPrompt);
```

Run the agent by using the [`run`](run.md)
function. Provide a prompt.

```
prompt = "TOMATO FRUIT OR VEGETABLE STOP";
run(agent,prompt)
```

```
ans =

    "TOMATO TECHNICALLY A FRUIT STOP COMMONLY USED AS VEGETABLE IN CULINARY CONTEXT STOP END OF TRANSMISSION."
```

Ask a follow up question by using the [`run`](run.md)
function again.

```
run(agent,"HOW ABOUT AVOCADO STOP")
```

```
ans =

    "AVOCADO ALSO A FRUIT STOP KNOWN AS ALLIGATOR PEAR STOP HIGH IN HEALTHY FATS AND NUTRIENTS STOP END OF TRANSMISSION."
```

Inspect the chat history by using the `Messages` property of the
agent.

```
agent.Messages
```

```
ans =

  1×4 LLMMessage array with messages:

    1    User         Text    "TOMATO FRUIT OR VEGETABLE STOP"
    2    Assistant    Text    "TOMATO TECHNICALLY A FRUIT STOP COMMONLY USED AS VEGETABLE I…"
    3    User         Text    "HOW ABOUT AVOCADO STOP"
    4    Assistant    Text    "AVOCADO ALSO A FRUIT STOP KNOWN AS ALLIGATOR PEAR STOP HIGH …"
```
### Call Tool Using AI Agent
<a id="call-tool-using-ai-agent"></a>

This example shows how to create an AI agent with a set of tools by
using the [`aisdk.AIAgent`](aisdk.AIAgent.md) function.

Create a tool from the `count` function by using the [`aisdk.LLMTool`](aisdk.LLMTool.md) function. The `count` function counts the
occurrences of patterns in strings. Add information about input and output arguments to
the tool by using the [`aisdk.LLMToolArgument`](aisdk.LLMToolArgument.md)
function.

```
tool = aisdk.LLMTool(@count);
tool.InputArguments(1) = aisdk.LLMToolArgument("word",DataType="string");
tool.InputArguments(2) = aisdk.LLMToolArgument("letter",DataType="string");
tool.OutputArguments = aisdk.LLMToolArgument("numLetter",DataType="number");
```

Create the agent from an LLM client `client` by using the
[`aisdk.AIAgent`](aisdk.AIAgent.md) function.

```
agent = aisdk.AIAgent(client,Tools=tool);
```

Run the agent by using the [`run`](run.md)
function.

```
run(agent,"How many times is the letter r in the word strawberry?")
```

```
[think]
[call function count with inputs {"word":"strawberry","letter":"r"}]
[function return] {"numLetter":3}
[think]
The letter "r" appears 3 times in the word "strawberry."
ans = "The letter "r" appears 3 times in the word "strawberry.""
```

To see whether the agent called a tool, inspect the chat history by using the
`Messages` property of the agent.

```
agent.Messages
```

```
ans =
  1×4 LLMMessage array with messages:

    1    User         Text         "How many times is the letter r in the word strawberry?"
    2    Assistant    Tool Call    count({"word":"strawberry","letter":"r"})
    3    Tool         Text         "{"numLetter":3}"
    4    Assistant    Text         "The letter "r" appears 3 times in the word "strawberry.""
```

### Configure Tool to Use Agent Workspace
<a id="configure-tool-to-use-agent-workspace"></a>

This example shows how to configure an LLM tool to use data from the
agent workspace as input or output data.

The `eig` function calculates the eigenvectors and eigenvalues of
matrices. Vectors and matrices can contain large amounts of numerical data. Instead of
sending all this data to an LLM, which costs tokens, keep the data in the agent workspace
and configure your tools to work on that workspace.

Create a function called `eigTool`.

- The first input argument of the function must be a structure array
representing the input agent workspace. Call the argument
`agentWorkspace`.

- The last output argument of the function must be a structure array
representing the updated agent workspace after the tool call.

- To allow the agent to understand the outcome of the tool call, add another
output argument, `observation`, that contains a natural
language description of the outcome of the tool call.

```
function [observation,agentWorkspace] = eigTool(agentWorkspace)
% Compute the eigenvalues of a matrix
agentWorkspace.eigenvalues = eig(agentWorkspace.matrix);
observation = "Eigenvalues were computed and added to the agent workspace.";
end

```

Create an LLM tool from the `eigTool` function by using the
[`aisdk.LLMTool`](aisdk.LLMTool.md) function. Set the `Workspace` name-value
argument to `"agent"`.

```
tool = aisdk.LLMTool(@eigTool,Workspace="agent");
```

Create an agent from an LLM client `client` and system prompt
`systemPrompt`. Set the `Tools` name-value
argument to `tool`.

```
agent = aisdk.AIAgent(client,SystemPrompt=systemPrompt,Tools=tool);
```

The `eigTool` function expects the agent workspace to have a
variable called `matrix`. To allow an agent to use the tool
`tool`, add the matrix to the agent workspace.

```
agent.Workspace.matrix = randn(10);
```
### Require Human Approval Before Running a Tool
<a id="require-human-approval-before-running-a-tool"></a>

This example shows how to keep a human in the loop by requiring approval before an agent
runs a tool.

Create a tool that can have side effects, such as one that deletes a file, from the
`delete` function. Set the `ApprovalRequest` name-value argument to `"always"` so that the
agent asks for approval every time it calls the tool.

```
tool = aisdk.LLMTool(@delete,ApprovalRequest="always");
tool.InputArguments = aisdk.LLMToolArgument("filename",DataType="string");
```

Create the agent from an LLM client `client`.

```
agent = aisdk.AIAgent(client,Tools=tool);
```

Run the agent. Before the agent calls the tool, the default approval callback opens a
confirmation dialog in which you can approve or deny the call.

```
run(agent,"Delete the file results.tmp.");
```

To approve tool calls without a dialog, for example to apply a fixed policy or to connect
to an external approval service, provide your own approval callback by using the
`ApprovalFcn` name-value argument. The callback receives the tool and the generated tool
arguments and returns a structure with the fields `Approved`, `Permanent`, and `Reason`.

```
function result = approvePolicy(tool,toolArguments)
% Approve every tool except delete.
approved = tool.Name ~= "delete";
result = struct("Approved",approved,"Permanent",false, ...
    "Reason","Denied by policy: delete is not allowed.");
end
```

```
agent = aisdk.AIAgent(client,Tools=tool,ApprovalFcn=@approvePolicy);
```

When you set `ApprovalRequest` to `"once"`, the human can approve a tool for the rest of
the session. To require approval again, clear the accumulated approvals by using the
[`resetApproval`](resetApproval.md) function.

```
resetApproval(agent)
```

### Run Agent With Skills
<a id="run-agent-with-skills"></a>

This example shows how to load a specific skill into the message
history of an AI agent.

Assume you have a skills directory of the
form:

```
my-skill-directory/
  my-favorite-skill/
    SKILL.md
    references/
      my-supplemental-information.md
  my-second-favorite-skill/
    SKILL.md
```

Create the agent from an LLM client `client` by using the
[`aisdk.AIAgent`](aisdk.AIAgent.md) function. Suppress the command line output of the agent by setting
`DisplayMode` to `"off"`. Provide the agent with
your skills by specifying the `SkillDirectories` name-value
argument.

```
agent = aisdk.AIAgent(client,DisplayMode="off",SkillDirectories="./my-skill-directory");
```

Inspect the `Skills` property of the agent.

```
agent.Skills
```

```
ans =

  2×1 string array

    "my-favorite-skill"
    "my-second-favorite-skill"
```

Instruct the agent to perform a task by using the first
skill.

```
run(agent,"Perform my favorite task by using my favorite skill.");
```

Inspect the message
history.

```
agent.Messages
```

```
ans =

  1×4 LLMMessage array with messages:

    1    User         Text         "Perform my favorite task by using my favorite skill."
    2    Assistant    Tool Call    loadSkill({"name":"my-favorite-skill"})
    3    Tool         Text         "# My Favorite Skill This is the text at the start of my fav…"
    4    Assistant    Text         "This is the agent's response."
```

If the agent has loaded the skill, then the message history contains a call to the `loadSkill` tool and a tool response that contains the text of the skill. Whether an agent loads a skill depends on the underlying model, as well as the name and description of the skill. To ensure that an agent reads a skill, load the skill manually by using the `loadSkill` function.

## Algorithms
<a id="algorithms"></a>

An AI agent combines an LLM with a set of software tools. During each run of the
agent:

- User provides a prompt.

- Model decides whether to call one or more tools.

- If yes, then:

  - Model calls one or more tools. This step is called a tool calling
iteration.
  - Model decides whether to call additional tools.

- Model provides answer.

The user can then provide a follow-up prompt by using the `run`
function and the software repeats the same steps to generate a new answer.

## Version History

> ### v0.3.0 Behavior Change
> #### Renamed Property
> Since v0.3.0, the `ApprovedTools` property is renamed to `UserApprovedTools`.

## References
<a id="references"></a>

[1] Yao, S., J. Zhao, D. Yu, N. Du, I. Shafran, K. Narasimhan, and Y. Cao. "ReAct: Synergizing
Reasoning and Acting in Language Models" Preprint, submitted Mar 10, 2023. https://doi.org/10.48550/arXiv.2210.03629.
## See Also
<a id="see-also"></a>

[`aisdk.LLMClient`](aisdk.LLMClient.md) | [`aisdk.LLMTool`](aisdk.LLMTool.md) | [`LocalLLMTool`](LocalLLMTool.md) | [`MCPTool`](MCPTool.md) | [`aisdk.LLMToolArgument`](aisdk.LLMToolArgument.md) | [`OpenAIClient`](OpenAIClient.md) | [`OllamaClient`](OllamaClient.md) | ['loadSkill'](loadSkill.md)

*Copyright 2026 The MathWorks, Inc.*
