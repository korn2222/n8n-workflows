# n8n workflows

Three n8n workflows I built for the marketing and sales team of a UK education consultancy, in anonymised form. Each JSON file imports straight into n8n.

Bigger projects have their own repos:

- [speed-to-lead-voice-agent](https://github.com/korn2222/speed-to-lead-voice-agent): an AI voice agent that calls new leads and books calls.
- [ai-comment-assistant](https://github.com/korn2222/ai-comment-assistant): AI replies to Instagram and Facebook comments.

Company names, account IDs, credentials and contact details are removed. The JavaScript in the Code nodes was written with AI-assisted development (Claude Code).

| Workflow | Trigger | Services |
| --- | --- | --- |
| [Weekly lead quality check-in](workflows/weekly-lead-quality-check-in.json) | Schedule + n8n Form | Telegram, Supabase |
| [DOCX author metadata → email](workflows/docx-author-metadata.json) | n8n Form | Google Drive, Resend |
| [Error handler](workflows/error-handler.json) | Error Trigger + schedule | n8n API, Discord |

---

## Weekly lead quality check-in

**Why**: the consultants who call the leads know which ones were worth calling. This puts that knowledge in front of the people running the ads, every week, in numbers they can compare week to week.

**How it works**:

1. Every Saturday at 07:00 the form link goes to the team's Telegram chat.
2. Each consultant fills in a 3-page form: lead quality scores (0–100), best and worst countries, cities leads ask for that are not on offer, and their workload.
3. A Code node checks the answers and turns the country and city lists into arrays.
4. Valid answers are saved to Supabase, then a summary goes to the team chat.
5. The consultant sees one of three pages: thank you, fix your answers, or not saved.

![Weekly lead quality check-in in n8n](docs/weekly-lead-quality-check-in.png)

**Design choices**:

- **Saved before announced**: the Supabase insert runs before the Telegram message. A Telegram error is ignored, so it can never lose an answer.
- **Checked in code**: n8n form number fields have no minimum or maximum, so the 0–100 range and whole numbers are checked in the Code node. Out-of-range answers are not saved and the consultant sees what to fix.
- **Escaped for Telegram**: anything typed by a person is HTML-escaped before it goes into the HTML-formatted message.
- **One check-in per week**: the table has a unique key on consultant and week (Monday, UK time). A second check-in in the same week is rejected by the database and lands on the "Not saved" page.
- **Behind a login**: the form uses Basic Auth, so knowing the URL is not enough to send answers.
- **Weekly numbers in SQL**: [`sql/lead-quality-check-in.sql`](sql/lead-quality-check-in.sql) creates the table and two views, team averages per week and the best countries by mentions.

**Setup**:

1. Run [`sql/lead-quality-check-in.sql`](sql/lead-quality-check-in.sql) in the Supabase SQL editor.
2. Import the workflow and create the credentials: Telegram bot, Supabase, and a Basic Auth login for the form.
3. Replace `YOUR_TELEGRAM_CHAT_ID` (2 nodes) and the form link in **Post form link to the team** with your n8n host.
4. Change the consultant names in **Step 1: lead quality**.

---

## DOCX author metadata → email

**Why**: documents sent to clients should not carry internal staff names in their file properties.

**What it does**: a form takes a `.docx` file, an author name and a recipient email. A Code node unpacks the DOCX (a ZIP) with Node's built-in `zlib`, sets `dc:creator` and `cp:lastModifiedBy` in `docProps/core.xml` (and creates the file if it is missing), and repacks it. The file goes to a Google Drive folder and to the recipient by email. If anything fails, the error branch sends an error email instead.

![DOCX author metadata workflow in n8n](docs/docx-author-metadata.png)

**Fill in after import**: Google Drive and Resend credentials, `YOUR_FOLDER_ID`, the sender address. Resend uses the community node [`n8n-nodes-resend`](https://www.npmjs.com/package/n8n-nodes-resend), which must be installed first.

---

## Error handler

**Why**: a workflow that fails at night should not wait for someone to open n8n. And a new workflow should not need anyone to remember to set its error workflow.

**How it works**:

- **When any workflow fails**: the alert goes to a Discord channel with the workflow name, time, failed node, execution link and error text.
- **Every 4 hours**: it lists all workflows through the n8n API and sets itself as the error workflow on every workflow that has none.

![Error handler in n8n](docs/error-handler.png)

**Design choices**:

- **Trigger failures too**: when a workflow fails in its trigger (for example bad credentials on a polling trigger), there is no execution yet. The alert then says so instead of showing an empty link.
- **Fits in Discord**: Discord rejects messages over 2000 characters. Only the error text is shortened, so the link and the code block always survive.
- **No hardcoded ID**: the workflow uses its own ID (`$workflow.id`), so it works after import without editing.
- **Safe updates**: the n8n API update replaces the whole workflow. The handler skips workflows edited in the last 15 minutes, so it does not overwrite someone's work in an open editor. It also skips itself and archived workflows, and copies only the settings the API accepts.

Based on n8n template 2312.

**Setup**:

1. Import the workflow and create the credentials: n8n API key and Discord webhook.
2. Activate it. From then on, every workflow without an error workflow gets this one within 4 hours.

---

## Testing

Both workflows were run in n8n with test data in place of Telegram, Supabase, Discord and the n8n API:

- **Check-in**: valid answers (lists split into arrays, HTML escaped, saved before the summary) and invalid answers (150, empty, 15.5, −1 and no country: 5 errors, nothing saved).
- **Error handler**: a normal node error, a trigger failure with a long message (cut to 2000 characters), and a list of 5 workflows where only the one without a handler was picked.

## Import

1. In n8n: **Workflows → Import from File**, pick a JSON file.
2. Create the credentials listed for that workflow and select them in the nodes.
3. Search the workflow for `YOUR_` and replace every placeholder.
4. Test with the workflow inactive before you activate it.
