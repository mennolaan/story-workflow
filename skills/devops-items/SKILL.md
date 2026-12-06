---
name: devops-items
description: Always load before writing anything to an Azure DevOps board, and before drafting or proposing board items in chat when nothing is posted yet - create, edit, draft or propose an Epic, Feature, User Story, Task or Bug, change a description or the Acceptance Criteria field, post a comment or a refinement review, add a link or a tag, mark an item Blocked or Ready, or check an item against the Definition of Ready. Also load when the user asks whether to create a story, how to split work into stories or tasks, or for refinement questions, and on Dutch requests such as "maak een story", "schrijf een feature", "zet dit op het bord". Applies the team standard for DevOps items (Dutch, written for the business reader, links instead of numbers, dependencies as links). Required even for a one-line comment or a draft in chat.
argument-hint: <draft|check|post> <item id or type>
---

# DevOps items

The team standard is in `standard.md` beside this file, in Dutch. Read it before the first board write of a session. It wins over this file. This file says how Claude applies it with the `az` CLI.

Items are written in Dutch, for the business reader (account manager, product owner, sales). The person whose account posts owns the text. Claude prepares; the team decides.

A draft in chat follows the same templates and checklist as a write. When the user asks whether to create a story or how to split work, answer in the shape of the items you would propose (type, Dutch title with size, the template headings), and post nothing until the user says so.

## Flow for every write

1. **Read first.** Read the item, its parent and every item you will mention with the story-reader agent (`subagent_type: "story-workflow:story-reader"`, `model: "haiku"`, `effort: "low"`). Ask it for the current description, the Acceptance Criteria field, the tags, and the relations with their link type and the title and tags of each linked item. You need the exact titles for every link you write, and the current tags to change them (see Mechanics).
2. **Draft** in the template of the type (below). A heading with no content is left out.
3. **Check** the draft against the checklist (below). Fix every miss before you show it. Name a miss you cannot fix yourself (a missing title, an unknown decider) as an open point.
4. **Show the draft to the user** as it will appear, with every board change listed: fields, tags, links (type and target), comment. Wait for a clear yes. The user owns the text; never post a draft they have not seen. In `/story`, only the orchestrator does this and posts.
5. **Write** with the commands under Mechanics. Check each write by its own output (`--query id -o tsv` or `-o none`), not by a second read.
6. **Report** what changed, per item: id, type, title and URL. A created item also goes into the session's work item list when the session keeps one.

## Templates per type

The title is Dutch and names the outcome. A User Story title ends with its size: ` - S`, ` - M` or ` - L`. Headings in this order:

| Type | Headings in the description | Never in it |
|---|---|---|
| Epic | As Feature. The standard has no Epic template yet; say so to the user when you create one. | as Feature |
| Feature | Doel (2-3 zinnen: wat en waarom) · Scope · Buiten scope · Afhankelijkheden · Definition of Done · Open vragen | a list of the stories (those are child links), technical design choices |
| User Story | Ik ben ..., wil ..., om ... · Context · Randvoorwaarden · Afhankelijkheden · Testscript · Open vragen | how it is built (that is in the tasks); the acceptance criteria (they go in the Acceptance Criteria field) |
| Task | What is done when the task is done, in 1-3 sentences, no headings. Hours go in Remaining Work. | a repeat of the story |
| Bug | Stappen om te herhalen · Verwacht · Werkelijk · Omgeving (dev of acc) · Foutmelding of schermafdruk | a fix presented as fact |

Acceptance criteria of a User Story go in the field `Microsoft.VSTS.Common.AcceptanceCriteria`, one criterion per list item, as **Gegeven** ... **Wanneer** ... **Dan** ...

Technical detail that only the builder needs goes into a Task, the wiki or the PR, with a link from the item.

## Writing rules

- **A link, never a bare number.** Every item reference is an HTML link with number and title: `<a href="{url}">#120 Inschrijving vastleggen in het ledenportaal</a>`. A `#120` written through the API stays plain text. `{url}` is `board.itemUrl` of `.claude/story.json` with `{id}` filled in. Without that key, ask the user for the URL of one item on their board (`https://dev.azure.com/<org>/<project>/_workitems/edit/<id>`) and use it for the session; never guess an organization or project. No title known: read it first, never guess one.
- **A dependency is a link, not a sentence.** Every dependency is a Predecessor or Successor relation on the item, at the level where we plan: story to story for the sprint, feature to feature for the roadmap. Under Afhankelijkheden, one line per relation: the link type, the clickable link, and why in one clause. Related is not a dependency. Parent/Child is the hierarchy; never list children in the text.
- **The description is the current state.** A decision or correction goes into the description. An answered question moves from Open vragen into the description, and the comment gets one line: `Besloten op <datum>, verwerkt in de beschrijving.` A correction to an earlier comment goes into that comment or the description as `Bijgewerkt op <datum>: ...`, never as a separate comment.
- **No internal term without explanation.** Say what it means for the user, or leave it out. Examples: L-reeks, worker, Blob, poorten, nachtelijke run. Also: class, table, endpoint, branch, pipeline names.
- **Structure, not more text.** Headings, numbered lists, blank lines, one question per decision. Write HTML: `<h3>`, `<p>`, `<ol>`/`<ul>`, `<b>`. No block of text, no Markdown (the board does not render it).
- **No hidden work.** What you found out and the reader needs is in the item or behind a link. What only you needed stays off the board: no tool logs, no model or session names, no agent reasoning.
- Dates as `5 december 2026`.

## Open questions

Each open question sits under Open vragen in the description, and the same numbered question in a review comment when there is one. Each question answers itself without opening another item:

```
Vraag <n> (bij punt <m>): <de vraag in gewone taal>
<context in 2-3 zinnen gewone taal>
- Optie A: <wat>. Gevolg: <wat de gebruiker merkt>.
- Optie B: <wat>. Gevolg: <wat de gebruiker merkt>.
Advies: optie <X>. Beslist door: <@mention of rol>, <voor wanneer>.
```

`standard.md` has two worked examples (#120, vraag 1 and 3). They are made up; follow their shape, not their content.

## Definition of Ready check

Claude may check a story before refinement and report which points are missing. Claude never decides an item is Ready. Set the tag Ready only when the user says the team agreed in refinement.

1. The goal is in the sentence Ik ben ..., wil ..., om ...
2. The acceptance criteria are in the Acceptance Criteria field, as Gegeven / Wanneer / Dan.
3. Every dependency is a Predecessor link, and no predecessor has the tag Blocked.
4. Open vragen is empty, or every question has an owner and does not hold up the build.
5. The team estimated the story and it fits in one sprint.
6. The testscript says how the business checks the story.

A Feature is Ready when Doel, Scope and Definition of Done are filled and the stories are linked as children. Report per point: met, missing (what exactly), or cannot tell from the board.

## Refinement review comment

Refinement happens together in the session. Prepare it by putting the questions under Open vragen in the description. Post a written review only when the user says a decision cannot wait for the session. Then the comment has this form:

1. **Oordeel** in one sentence: Ready, niet Ready (with the missing Definition of Ready point), or Blocked (and set the tag, see Blocked).
2. **Bevindingen**, numbered. Each at most 3 sentences: what we saw, why it matters, our proposal.
3. **Vragen**, numbered, in the open-question form above. The same questions go under Open vragen in the description, in the same write.
4. **Schatting** as a proposal, per task in hours. The team sets the estimate in refinement.

## Blocked

There is no Blocked field on Feature and User Story. A blocked item:

1. gets the tag `Blocked`;
2. gets a Predecessor link to the item that resolves the block;
3. gets a comment: what blocks, who resolves it, when we look again. When a decision blocks, the decider is an @mention.

When the block is gone: remove the tag and say so in one comment line.

## Mechanics (`az` CLI)

Board writes run in the main thread of the session that talks to the user; reads go through the story-reader agent. Put HTML in a file in the scratchpad and pass it as `"$(cat <file>)"`, so the shell does not break the quotes.

| Change | Command |
|---|---|
| Create | `az boards work-item create --type "User Story" --title "<titel> - M" --description "$(cat d.html)" --area "<area>" --iteration "<iteration>" --query id -o tsv` |
| Description | `az boards work-item update --id <id> --description "$(cat d.html)" -o none` |
| Acceptance criteria | `az boards work-item update --id <id> --fields "Microsoft.VSTS.Common.AcceptanceCriteria=$(cat ac.html)" -o none` |
| Remaining work (Task) | `az boards work-item update --id <id> --fields "Microsoft.VSTS.Scheduling.RemainingWork=<uren>" -o none` |
| Comment | `az boards work-item update --id <id> --discussion "$(cat c.html)" -o none` |
| Tags | `az boards work-item update --id <id> --fields "System.Tags=<all tags; separated>" -o none` |
| Link | `az boards work-item relation add --id <id> --relation-type <Parent\|Child\|Predecessor\|Successor\|Related> --target-id <other> -o none` |
| Remove link | `az boards work-item relation remove --id <id> --relation-type <type> --target-id <other> --yes -o none` |

- `System.Tags` replaces every tag. Write the current tags from the read plus the change, never only the new tag.
- `relation add --id A --relation-type Predecessor --target-id B` means: B must be done before A. Azure DevOps adds the Successor side on B itself; add one side only.
- Take area and iteration from the parent in the read. Never guess them.
- An @mention through the API is an anchor with the person's id: `<a href="#" data-vss-mention="version:2.0,<id>">@<Naam></a>`. Plain `@Naam` text notifies nobody. When you do not have the id, write the name or role in plain text and tell the user to turn it into a mention in the browser.
- `standard.md` checked on 5 december 2026 that a `#<nummer>` written through the API stays plain text. Check rendering again only when the user reports a change.

## Checklist before posting

Go through it for every draft, and say in the draft summary that it passed or what is still open:

1. Every item number is a clickable link with a title.
2. Every dependency is a Predecessor or Successor relation on the item, at the level where we plan, with one line of why under Afhankelijkheden.
3. A blocked item has the tag Blocked and a Predecessor link to the block.
4. Acceptance criteria are in the Acceptance Criteria field, as Gegeven / Wanneer / Dan.
5. Open questions are under Open vragen in the description, and each can be answered without opening another item.
6. No internal term without explanation.
7. Headings and lists, no block of text; HTML, not Markdown.
8. Decisions are in the description, not only in a comment.
9. The title is Dutch and names the outcome; a story title has its size.
10. Nothing in the text belongs in a task, the wiki or the PR instead.
