# Lessons Learned

Accumulated patterns and anti-patterns. Each entry: what to notice → what to check → why it matters.

Read this before writing any utility, helper, external integration, or new abstraction.

---

## Explicit contracts over implicit ones

**The principle**: when correctness depends on knowledge that lives *outside the code* — in API docs,
tribal knowledge, or the caller's memory — that's an implicit contract. Make it explicit instead.

**Diagnostic**: can a reader verify correctness without leaving the file?
If they need to read external docs, find a matching handler elsewhere, or "just know" which values
are valid — the contract is implicit.

**Common forms and their fixes:**

| Implicit (fragile) | Explicit (enforced) |
|---|---|
| `map[string]any` with a known structure | define a typed struct |
| `if state == "processing"` | typed constant or enum |
| `data["skin_quality"]` map lookup | struct field access |
| HTTP payload built as raw map | typed request/response structs + doc link |
| `os.Getenv("MY_KEY")` scattered | single typed config struct loaded at startup |
| function takes `string` meaning "one of: a, b, c" | typed enum or interface |

**When you can't avoid implicit** (external API with no SDK, closed-source system):
use typed request/response structs with the API doc URL at the definition site.
That's the minimum — bring the implicit knowledge into the code itself.

**Example (Go, Kling API client):**
```go
// https://api.kie.ai/docs#createTask  ← doc link here
type klingCreateRequest struct {
    Model string         `json:"model"`
    Input klingTaskInput `json:"input"`
}
type klingTaskInput struct {
    ImageURLs []string `json:"image_urls"`  // field names compiler-checked
    Duration  string   `json:"duration"`    // string, not int — Kling requires it
}
```

---

## Silent contracts in test code

**The principle**: a test value, field, or comment that requires digging outside the file to
understand is a silent contract. It passes code review but breaks the next reader.

**Diagnostic**: can a reader verify the test's intent without leaving the file?

**Common forms:**

| Silent (fragile) | Explicit (self-contained) |
|---|---|
| `"test.mp4"` passed as a path arg with no comment | `const testVideoPath = "test.mp4" // placeholder — value irrelevant` |
| fake field `uploadedPath` with comment "so tests can assert" but no test does | assert on it or delete it |
| raw JSON string fixture that mirrors a real struct | comment that names the struct it simulates |
| hardcoded string slice `["skin_quality", …]` in test | range over the authoritative constant/map |

**Why it matters**: silent contracts compound — each one is minor, but three in a file means
a reader must hold a mental map of "which values matter and which don't" the whole time they read.

---

## Reinventing utilities

**The principle**: before writing any helper — env loading, file walking, retry logic, date parsing,
string manipulation, HTTP clients — stop and check in order:

1. Does the **stdlib** have this?
2. Is there a **canonical ecosystem library**?
3. Is it **already written in this codebase**?

First match wins. Write nothing.

**Diagnostic**: if the function you're about to write is shorter than a Google search query,
it almost certainly already exists.

**Classic examples by language:**

- Go `.env` loading → `github.com/joho/godotenv` (never hand-roll a walk-up parser)
- Go assertions in tests → `github.com/stretchr/testify`
- Python path handling → `pathlib` (never `os.path.join` chains)
- Python env loading → `python-dotenv` or `pydantic-settings`

**The duplication smell**: if you find the same utility written twice in a codebase, the third
instance is always wrong. Grep before you write.

---

## Test temp directories

**The principle**: use `t.TempDir()` in tests, never `os.TempDir()` (or `os.MkdirTemp`) directly.

**Why**: `os.TempDir()` returns the shared system temp directory (`/tmp`). Any directory you create
inside it persists after the test finishes — leftover state, parallel test collisions, disk accumulation.
`t.TempDir()` creates an isolated directory unique to that test run and deletes it automatically when
the test exits (pass or fail).

**Diagnostic**: grep for `os.TempDir()` or `os.MkdirTemp` in `_test.go` files — both are wrong.

```go
// wrong — leaks /tmp/myapp-test-output after every run
outDir := filepath.Join(os.TempDir(), "myapp-test-output")
os.MkdirAll(outDir, 0755)

// correct — cleaned up automatically
outDir := t.TempDir()
```

---

## DRY is about knowledge, not text

**The principle**: duplicating *text* is cheap; duplicating *knowledge* (a fact or decision that must
change in lockstep across places) is what DRY actually protects against. Deduplicate facts, not characters.

**Diagnostic**: "if this changes, how many places must change — and can they drift *silently*?"

- Two variants of a statement, adjacent (same function, < ~100 lines apart), each readable in full:
  **duplicate them**. A reader sees both; drift is caught on sight. Extract only at 3+ variants or
  once they stop being adjacent.
- The same *fact* stated in two systems (a hardcoded string in code that must match values in a DB
  table or external config): **knowledge duplication** — drifts silently, fails at runtime. The fix
  is not a shared constant; it's deriving the value from the canonical source.

| Looked like | Actually was | Right move |
|---|---|---|
| two near-identical SQL statements in an if/else | text duplication, adjacent | write both in full, psql-pastable — never mash fragments (`f"{base_sql} AND …{group_by}"`) |
| `DAMBLE_HUB88_OPERATOR = "damble_eu"` constant + comment warning that `"dambles"` returns 0 rows | knowledge duplication: the operator value lives in the rtps table AND in code | derive the lookup key from the row data (`operator_name`) — constant deleted, failure class gone |

**The tell**: a comment explaining why a literal must hold a specific value to match data living
elsewhere. That comment is the duplicated knowledge apologizing for itself — derive, don't restate.

---

## Use human language — NOT robotic

**The principle**: write docs and comments for a person reading them, not a spec sheet. Decode the jargon, cut long sentences in half, and illustrate with a concrete example instead of more abstract prose.

**Robotic word → plain English.** LLMs reach for vocabulary the reader then has to decode:

| Robotic (to avoid) | Plain English (to use) |
|---|---|
| high fidelity | nothing is lost / accurate |
| multimodal model | a model that reads text and images together |
| prose | the words / the writing |
| transcription | turning the picture into text |
| free-form caption | a chatty one-line description |
| leverage / utilise | use |
| "the categorisation of expected error" | "the expected category" |
| "frontmatter" (to a lay reader) | "the info at the top of the file" |
| "generative video from content combined ref A overlay B" | "a video made by overlaying one image on top of the other" |

**Long sentence → short.** If a sentence has two "because" / "which means" / em-dashes, split it.

- ❌ "Highest fidelity: nothing is lost to a description step, so a subtle mismatch (the route diagram showing an 8-hour drive while the spec says 30 minutes) is visible to the same mind that reads the spec."
- ✅ "One model reads the words and the picture together. Most accurate — nothing is lost. Example: it sees the diagram says '8 hours' while the spec says '30 minutes'."

**Examples illustrate — they don't ramble.** A concrete example replaces a paragraph of abstraction. The example must carry the point.

- ❌ "Guard against its lossiness by prompting the vision model for a structured extraction rather than a free-form caption."
- ✅ "Prompt for a structured list, not a caption. Force the label `airport → 6 hours → hotel` so it can be checked against the spec's 'drive under 2 hours' and flagged."

**Describe a feature by what it does, not the technique behind it.** This bites hardest in UI copy and page explainers, where the reader wants the plain action, not the ML-pipeline term. Name the visible result.

- ❌ "generative video from content combined ref A + overlay B"
- ✅ "a video made by overlaying one image on top of the other"

**The tell**: if you would never say the sentence out loud to a colleague, rewrite it.

---

## Formatting: break the wall of text

**The principle**: this is as much about *shape on the page* as wording. Before shipping a paragraph, squint at it: does it read as a **wall of text** or as **short, scannable statements**? Good prose crammed into one dense block still reads badly. The fix is usually formatting, not rewriting.

**The devices** (Markdown / MDX):

| Use | For |
|---|---|
| a blank line between ideas | one thought per paragraph — let each breathe |
| a **bold lead** sentence | the claim, so a skimmer gets it without reading on |
| a `>` blockquote | a concrete example, set apart from the claim |
| a callout (`:::note` / `!!!`) | an aside or caveat (a "Downside", a "Catch") — lifts it out of the flow |

**Diagnostic**: three-plus sentences with no break, or a sentence carrying a claim *and* an example *and* a caveat at once → split it.

**Before → after** (real, from ADR 0003):

❌ One dense block:
> **Approach A — one model sees both.** A single model reads the words and the picture at once and judges them together. Most accurate, because nothing is lost turning the picture into words. Example: it can see the route diagram says "8 hours" while the spec says "30 minutes" — one mind, both facts. Downside: you swap the text model for a multimodal one, and you can't easily save-and-test what it "saw".

✅ Same words, broken to scan:
```markdown
**Approach A — one model sees both.** A single model reads words and picture together and judges them in one go.

Most accurate: nothing is lost turning the picture into words.

> **Example:** it sees the diagram says "8 hours" *and* the spec says "30 minutes" in one pass.

:::note Downside
Harder to tell what it actually "saw" in the image.
:::
```

Same sentences. The claim, the example, and the caveat each get their own line and their own visual weight — so the eye lands on the point instead of drowning in the block.

---

## Rules files: intent, not recipe
An example says 1000 words...
In this case I was updating `AGENTS.md` for some rules about logging to aid the LLM in a svelte project

NEW (my version)
- for context, LOG_LEVEL=info is commited in code so doesn't need an explicit point
- not logging secrets is basic knowledge
- other points are not simply too verbose - not necessary - the points below I added cover everything thats needed in a concise manner in human language
- even the title should be simple and easy to follow (notice just "logging" and not more prose)
- rules, not descriptions

```
## Logging
- Never `console.log/error` etc, instead use `$lib/server/logger`. exceptions are `scripts`, and scaffolding (e.g. tests setup)
- use structured logging for parameters, e.g. `log.debug('task created', {taskId})` over `log.debug("task " + taskId + " created"`
- route invokations and database are already tracked via sentry so do not need logging
- the most prominent use of logs is tracking use of external API invokations which otherwise would not be tracked (other than errors caught by sentry)

OLD (claudes style)

## Logging & tracing (LogTape `logger` -> stdout JSON + Sentry; log records inside a span carry its trace id automatically)
- 
- Bind context once: `const log = logger.with({ job, jobId, taskId })`; pass `log` down or re-`with` — never re-type ids in messages.
- Background jobs: wrap the body in `Sentry.startSpan({ name: 'job <type>', op: 'job', forceTransaction: true, attributes: { jobId } })`; `log.info` at start and finish.
- Every catch that persists or swallows an error calls `log.error('<what failed>', { err: error, ...ids })` BEFORE `updateJob`/return. A message on a DB row is not logging.
- Every external HTTP client has exactly one request helper; it logs `{ url, payload }` at `debug` (prompt truncated to 500 chars) and `{ url, status, body: text.slice(0, 4000) }` at `error` on non-2xx or schema mismatch.
- Log properties, not string interpolation: `log.info('task created', { taskId })`, not `` `task ${taskId} created` ``.
- Never log secrets (api keys, tokens, auth headers), base64/binary bodies, or full prompts above `debug`.
- Remote functions and routes need no extra logging (already spanned) unless they catch an error — then the catch rule applies.
- NOTE: prod runs at `LOG_LEVEL=info` (config.ts default when NODE_ENV=production) so `debug` records are dropped unless `LOG_LEVEL=debug` is set on the box.
```


---

## Test fixtures: say what you're making
A fixture that takes a count and decides the rest for you is unreadable at the call site.
Found this reviewing e2e seed helpers. `seedAssets(6)` — six of what? Turns out 3 images and 3 videos, alternating, because of `index % 2`.

The rules
- a fixture name says what it makes, not what it does. `seedImageAssets` / `seedVideoAssets`, not `seedAssets`
- anything the test's assertions depend on (file type, job type, status, order) is an argument, not a constant hidden in the body
- if you need both kinds, call the function twice. two explicit calls beat one clever loop
- never derive variety from the loop index
- name it after the thing in the database, not the reason you wrote it. `createSegmentationPreJob` (the type it inserts), not `createProbeDisplayJob` (the test that needed it)

OLD

```ts
export async function seedAssets(total: number) {
	for (let index = 0; index < total; index++) {
		const isImage = index % 2 === 0;
		await db.insert(assets).values({
			contentType: isImage ? 'image/png' : 'video/mp4',
			category: isImage ? 'upload' : 'asset',
			...
		});
	}
}
// call site — no idea what you get
const seeded = await seedAssets(6);
```

NEW

```ts
export async function seedAssets(kind: 'image' | 'video', total: number) { ... }
// call site — obvious
const images = await seedAssets('image', 3);
const videos = await seedAssets('video', 3);
```

One more thing that bit here: the seed writes a database row with an `r2Key` but never puts any bytes in storage. That's fine, but only if the name or a comment says so — otherwise the next person writes a test that reads the file and spends an hour wondering why it 404s.

---

## Tests should read like the behaviour

**The principle**: a reader should know what a test protects without reverse-engineering the assertion.
Name the domain thing being checked. "No links anywhere" is not "no exercise cards".

**Diagnostic**: can you say which user-visible thing this assertion is about, in one sentence?

| Vague (fragile) | Readable (intentional) |
|---|---|
| `expect($('a')).toHaveLength(0)` | check the exercise list, or the links inside it |
| `expect(page.locator('.card')).toHaveCount(3)` | find cards by their heading or `data-testid="exercise-card"` |
| asserting a styling tag such as `<strong>` | assert the text, role or value the person sees |

Adding a help link should not break a test about exercises. Swapping two exercises' dates should.

---

## Test the promise, not incidental wording

**The principle**: before asserting a detail, ask what promise it protects. A harmless copy edit,
markup change or internal rename should not break a behaviour test.

For a failed history request: check that the error state appears, incomplete exercises are absent,
and private details stay hidden. Don't require the exact sentence "Could not load exercises" unless
that wording is a requirement.

Find the error by its `alert` role or a stable test id, then check the actual outcome. Finding an id
alone does not prove the error is visible or useful.

| Avoid | Prefer |
|---|---|
| matching an entire human error sentence | the failure outcome, plus a documented error code |
| expecting a private helper to run N times | its observable effect, unless the count is the contract |
| a whole HTML or log snapshot for one small behaviour | the relevant state, output or side effect |

Exact values still matter when they define behaviour: an id, an amount, a destination, a specified
date format. Don't replace meaningful assertions with "something exists".

---

## Check upstream before writing more code

**The principle**: before grouping, sorting, filtering or fetching everything, check whether the
installed API or library already supplies the result or guarantees the order. Prefer that contract
over rebuilding it, and record the source near the code that depends on it.

Example: the exercise-history API already returns newest-first. Keep the first session per exercise
instead of searching for a later date and sorting again. You still need every page: an exercise may
only appear in older history, and a "recent exercises" endpoint is no substitute if it drops dates.

---

## Validate external data at the boundary

**The principle**: treat JSON from an API as unknown. Parse the fields you depend on with a runtime
schema and derive the TypeScript type from that schema. Never turn unchecked JSON into trusted data
with `as` or a hand-written interface.

Check the real response variants, not one successful sample: history can contain both individual
exercises and grouped workouts. A missing `hasMore` must be an error, not an accidental end to
pagination. Test malformed data as well as success. Type-aware linting catches unsafe `any`, but it
cannot prove a schema covers every business rule.

---

## Start from the language and framework defaults

**The principle**: check whether the project uses maintained type-checking, linting, formatting and
testing tools for its language and framework. Start from their recommended presets, then justify
exceptions. Don't build a small custom checklist from only the mistakes already noticed.

For TypeScript: strict checking, type-aware ESLint defaults, framework support for component files,
and runtime parsing at external boundaries. Verify which files the checks actually cover — a TS-only
lint command does not check Svelte scripts.

---

## Give tests inputs that expose mistakes

**The principle**: use independent expected answers, and examples where a plausible bug changes the
result. To check that tied exercises keep their order, use ids such as `z-squat, a-press`;
alphabetical input would not reveal an accidental alphabetical sort.

Try a relevant deliberate bug in a temporary copy. When reviewing UI tests, also try a harmless
markup change. Good tests reject the bug and tolerate the harmless change.

---

## Verify the installed interface

**The principle**: check the installed framework and service version before using or recommending an
API. Don't rely on remembered syntax, and don't keep a workaround without checking whether it is
still needed.

A type annotation does not verify a live response. A passing unit test does not verify the real
server. Keep those checks distinct.
