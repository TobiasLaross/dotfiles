---
name: second-opinion
description: >-
  Get two independent answers to one decision, from Opus and Fable subagents running in parallel, then have a fresh
  judge compare them blind against the raw data. For decisions such as pricing, what to build or cut, ad budgets, or
  conclusions drawn from logs. Use only when the user invokes /second-opinion by name.
argument-hint: "[low|medium|high|xhigh|max] <question or decision>"
disable-model-invocation: true
---

# Second opinion

Arguments: $ARGUMENTS

## 1. Read the arguments

- If the first word is `low`, `medium`, `high`, `xhigh` or `max`, that is the effort and the rest is the question.
  Otherwise the effort is `medium` and everything is the question.
- The effort applies to all three subagents. Never raise it yourself.
- With no question given, use the decision being discussed in this conversation. Ask only if there isn't a clear one.

## 2. Write one neutral brief

Collect the data the decision needs, then write a brief to a file in the session scratchpad:

- the question, and the constraints and goals the user stated
- the facts and figures, each with its source and date range
- where the raw data lives and how to query it (paths, commands, dashboards)
- known gaps in the data

Leave out your own opinion, any recommendation already made in this conversation, and any hint of which answer the
user prefers. If the user has a stated preference that is a real constraint, include it as a constraint. Never put
secrets in the brief: name where a credential is configured, not its value.

## 3. Ask both models in parallel

Start both in a single message with the Agent tool, `subagent_type: "general-purpose"`, the chosen `effort`, and
`model: "opus"` for one and `model: "fable"` for the other. Never use a fork: it would inherit this conversation.
Give both the same prompt, word for word:

> Read the brief at <absolute path>. Answer its question independently. Check the figures that matter against the raw
> data yourself, and look for relevant data the brief missed. This is read-only work: do not edit files, change any
> setting or service, publish, or send anything. Do not start subagents. Do not mention which model you are.
>
> Return, in under 500 words: your recommendation; the evidence it rests on, with sources; the strongest case against
> it; your confidence and why; what evidence would change your mind.

Wait for both. If one fails, retry it once. If it fails again, report the single answer and say plainly that there was
no second opinion. Never write the missing answer yourself or swap in another model unannounced.

## 4. Judge blind

Save the answers unedited as `answer-a.md` and `answer-b.md` in the scratchpad, removing only text that names the model.
Vary which model is A between runs. Start a fresh `general-purpose` subagent with `model: "opus"` and the same effort,
give it the paths to the brief and both answers, and do not say which models wrote them:

> Two analysts answered the brief independently. Compare them. Where they disagree, check the disputed claims against
> the raw data. Where they agree, test whether they share an unsupported assumption, since they worked from the same
> brief. Do not reward length or confidence, and do not split the difference to be fair. This is read-only work: do not
> edit files, change any setting or service, publish, or send anything. Do not start subagents.
>
> Return, in under 400 words: the best-supported recommendation; each material disagreement and what settles it; errors
> found in either answer; what both missed; what remains uncertain.

## 5. Report

Keep it under 200 words:

1. **Recommendation**, in one or two sentences.
2. **Where they disagreed**, naming Opus and Fable now, and what settled it. If they agreed, say so in one line.
3. **Still uncertain**, with the cheapest way to find out.

If you disagree with the judge, say so and why. Mention the effort used. Do not act on the recommendation: changing a
price, a budget or code needs the user's go-ahead.
