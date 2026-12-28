# AI Email Triage

An n8n workflow reads customer emails, has Claude Haiku classify them, and shows in a Power BI dashboard what is urgent and what a person should check.
I built it on 28 December 2026 as a one-day challenge: how much can I build with AI tools in a day, and how well does it really work?

![Dashboard with inbox, urgent emails and review list](dashboard.png)

**Result:** In the first run, all six fields were correct for 11 of 20 emails, and the category for 19 of 20. After one prompt revision, all six fields were correct for 19 of 20. That second figure is probably too optimistic because it was measured on the same emails.

> All emails, companies and people are fictional. The project was built with AI assistance, see [What the AI did](#what-the-ai-did). The emails, the prompt and the dashboard are in German because the example company serves German customers.

## Problem

Orders, complaints, invoice questions and advertising all arrive in one shared inbox. Someone has to open every email to find out what it is about and what comes first.

The example is a fictional supplier of warehouse and workplace equipment. For each email, the workflow returns:

| Field | German name | Content |
|---|---|---|
| Category | `kategorie` | quote (`angebot`), order (`bestellung`), delivery (`lieferung`), complaint (`reklamation`), invoice (`rechnung`) or other (`sonstiges`) |
| Customer, product, quantity | `kunde`, `produkt`, `menge` | taken from the email; left empty if missing or contradictory |
| Urgency | `dringlichkeit` | high (`hoch`), medium (`mittel`) or low (`niedrig`) |
| Uncertain | `unsicher` | yes (`ja`) if a person should check the email, otherwise no (`nein`) |
| Reason | `begruendung` | one short sentence |

## How it works

![Workflow in n8n](workflow.png)

1. n8n runs locally in Docker and reads the emails from a table.
2. Each email is sent to Claude Haiku 5.5 separately. A fixed JSON schema defines the response format.
3. The workflow checks every response. If a response is invalid or the API fails, the email gets the status `manuell prüfen` (check manually) and the run continues.
4. The results are saved to a table and to a CSV file for Excel.
5. A script prepares the CSV for the Power BI dashboard.

Clicking an email in the dashboard shows its original text at the bottom right, as in the image above.

| Folder or file | Content |
|---|---|
| `data/` | 20 test emails and the approved solutions |
| `workflow/` | n8n workflow to import |
| `results/` | both runs and both prompt versions |
| `evaluate.ps1` | compares a run with the solutions |
| `powerbi-export.ps1`, `powerbi/` | dashboard data and dashboard |

## Results

Measured on 20 emails. The solutions were fixed before the evaluation, not changed afterwards, and never sent to the AI.

| Correct | Run 1 | Run 2 |
|---|---|---|
| Category | 19 of 20 | 20 of 20 |
| Customer | 17 of 20 | 20 of 20 |
| Product | 19 of 20 | 20 of 20 |
| Quantity | 19 of 20 | 19 of 20 |
| Urgency | 17 of 20 | 20 of 20 |
| Uncertain | 17 of 20 | 19 of 20 |
| **All six fields correct** | **11 of 20** | **19 of 20** |

Between the runs, the prompt was revised once, based on the errors in run 1. Run 2 therefore only shows how the revised prompt handles emails it was tuned on. Its accuracy on new emails has not been measured.

## Typical errors

- **Contradiction noticed but not flagged (email 14, run 1):** The subject says 25 shelves, the text says 52. The AI used 52 and did not mark the email as uncertain. In practice, that could mean a wrong order quantity.
- **Wrong category (email 19, run 1):** A customer wanted to cancel before dispatch. The AI classified this as a delivery instead of an order, but did mark it as uncertain.
- **New error after the revision (email 16, run 2):** 3 of 9 shelves are missing. The AI gave the quantity as 9 instead of 3. In run 1, this field was correct.

The AI does not reliably notice its own mistakes. In run 1, 7 emails contained wrong details, and only 2 of them were marked as uncertain. In run 2, the one email with a wrong detail was not marked.

## Run it yourself

You need Docker Desktop and your own Anthropic API key with credit. The evaluation and the dashboard also need Windows, and the dashboard needs Power BI Desktop.

1. Run `docker compose up -d` in the project folder, open <http://localhost:5678> and create a local n8n account.
2. In n8n, create a data table named `mails` from `data/mails.csv`. `mail_id` is a number, all other columns are text.
3. Import `workflow/kundenanfragen.json`.
4. In the node "Claude fragen", create and select your own Anthropic credentials. The key belongs only there, never in a file.
5. Run the workflow. The result is saved to `results/ergebnisse.csv`.

Calculate the accuracy and create the dashboard data:

```powershell
powershell -ExecutionPolicy Bypass -File evaluate.ps1 -Run results\run-1.csv
powershell -ExecutionPolicy Bypass -File powerbi-export.ps1
```

Then open `powerbi/dashboard.pbip`, choose "Transform data", set the parameter `Ordner` (folder) to your own `powerbi` folder (ending with `\`) and refresh.

The setting in `docker-compose.yml` makes n8n reachable only from your own computer.

## Limitations

- 20 fictional emails are too few to predict everyday performance. Real emails can be longer and messier, and can have attachments.
- There is no mailbox connection. The workflow is started by hand.
- Every email is sent to the Anthropic API. Data protection would have to be clarified before using real customer data.
- The dashboard does not refresh by itself.
- Whether an email counts as "uncertain" is partly a judgement call, for example with email 16.

## Next steps

1. Test the unchanged prompt on new emails to get a fair accuracy figure.
2. Define quantities for partial deliveries more clearly.
3. Generate draft replies for a person to check and approve.

## What the AI did

- **Claude Code** created the workflow, scripts, dashboard and this README to my specifications, ran the tests and analysed the errors.
- **A separate AI chat** drafted the test emails and the solutions.
- **I** defined the task, requirements and limits, approved the classification rules and the solutions, and decided that the dashboard should serve office staff rather than developers.
