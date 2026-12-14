# Lesson 1 lab files

These three exercises follow the lesson's three demos, in the same order, on your own copy of Pit Crew, the Contoso Automotive service app from the video. The files sit in [`lab/lesson-01-agent-architecture-sdlc/`](../../../lab/lesson-01-agent-architecture-sdlc/). Copilot rarely writes the same words twice, so your pull requests will read differently from the video. Look for the same outcome each time.

| Exercise | What you practice | Tier |
| --- | --- | --- |
| 1 | Write a task contract and assign it to Copilot | Paid Copilot plan |
| 2 | Plan, approve, then act in Copilot CLI | Paid Copilot plan |
| 3 | Build an implementation-planner custom agent | Paid Copilot plan (repository). Org or enterprise admin, watch the video (organization) |

**Paid Copilot plan** means Copilot Pro, Copilot Pro+, Copilot Max, Copilot Business or Copilot Enterprise. Copilot Student includes the same features. GitHub's plans table lists Copilot in the cloud as not included in Copilot Free ([Plans for GitHub Copilot](https://docs.github.com/en/copilot/get-started/plans), checked December 13, 2026). Each Copilot cloud agent session uses AI credits, and its compute draws on your account's monthly allowance, as the [lab setup's costs section](../../../lab/README.md#costs) explains.

## Files

| File | What it does |
| --- | --- |
| `vague-issue.md` | The one-line bug report from the first half of Demo 1 |
| `contract-issue.md` | The same bug as a task contract: goal, acceptance criteria and constraints |
| `Invoke-L01PlanGate.ps1` | Exercise 2: plans in Copilot CLI with writes denied, builds inside a fence, then runs lint, typecheck and the tests itself. Reads and changes only your clone. It never commits or pushes. |
| `implementation-planner.agent.md` | Exercise 3: the custom agent profile |
| `Get-PitCrewStatus.ps1` | Reads your fork and clone and prints PASS or DIFF for each Lesson 1 starting condition. Changes nothing. |
| `Reset-PitCrewFork.ps1` | Returns your fork and clone to the starting point. It shows what it would change, then waits for you to type `RESET L01`. |

## Before you start

Do the [one-time lab setup](../../../lab/README.md) first. You also need [PowerShell 7](https://learn.microsoft.com/powershell/scripting/install/installing-powershell), [Node.js 24](https://nodejs.org/en/download), and [GitHub Copilot CLI](https://docs.github.com/en/copilot/how-tos/copilot-cli/set-up-copilot-cli/install-copilot-cli) for Exercise 2.

Work from one folder that holds two clones side by side: this repository and your fork of Pit Crew. Every command below runs from that folder.

1. Clone this repository and fork Pit Crew. [`gh repo fork`](https://cli.github.com/manual/gh_repo_fork) creates the fork under your account and clones it into `./pit-crew`.

   ```shell
   gh repo clone timothywarner-org/gh600
   gh repo fork contoso-automotive/pit-crew --clone
   ```

2. Turn on Issues in your fork, because GitHub turns them off in new forks. Replace `<your-github-account>` with your account name here and in every later command.

   ```shell
   gh repo edit <your-github-account>/pit-crew --enable-issues
   ```

3. Install Pit Crew's packages and run its tests.

   ```shell
   cd pit-crew
   npm ci
   npm test
   cd ..
   ```

4. Confirm the starting point. Every line should read PASS.

   ```shell
   pwsh -NoProfile -File ./gh600/lab/lesson-01-agent-architecture-sdlc/Get-PitCrewStatus.ps1 -Repo <your-github-account>/pit-crew -Clone ./pit-crew
   ```

### See the bug first (optional)

Pit Crew returns a server error for a well-formed VIN that isn't on file, on the recalls API and on the check-in page alike. Build and start it in one terminal:

```shell
cd pit-crew
npm run build
npm start
```

Then, in a second terminal, both requests below return `500`:

```shell
curl -i http://localhost:8080/recalls/5NWEC0042RA000099
curl -i "http://localhost:8080/checkin?vin=5NWEC0042RA000099"
```

Press Ctrl+C in the first terminal to stop Pit Crew.

## Exercise 1: Write a task contract and assign it

**Tier:** Paid Copilot plan. GitHub marks assigning an issue to Copilot as public preview, so the sidebar can look different from the video ([Assigning an issue to Copilot](https://docs.github.com/en/copilot/how-tos/use-copilot-agents/cloud-agent/use-cloud-agent-on-github#assigning-an-issue-to-copilot)).

1. File the vague issue:

   ```shell
   gh issue create -R <your-github-account>/pit-crew --title "Recall check is broken for some VINs" --body-file ./gh600/lab/lesson-01-agent-architecture-sdlc/vague-issue.md
   ```

2. Open the issue on GitHub. In the right sidebar, under **Assignees**, assign it to **Copilot** with the base branch on `main`, and leave the optional prompt empty.
3. Wait until the issue links a pull request whose title no longer starts with `[WIP]`. Copilot requests your review when it finishes.
4. File the contract issue the same way, then assign it to Copilot:

   ```shell
   gh issue create -R <your-github-account>/pit-crew --title "Return 404, not 500, for an unknown VIN" --body-file ./gh600/lab/lesson-01-agent-architecture-sdlc/contract-issue.md
   ```

5. When both pull requests are ready, list the files each one changed. Replace `<number>` with each pull request's number.

   ```shell
   gh pr diff <number> -R <your-github-account>/pit-crew --name-only
   ```

**Look for:** the vague issue's pull request usually fixes the recalls API alone, so the check-in page still fails. The contract's pull request should touch both `src/recalls/` and `src/checkin/`, with a test in each. Leave the contract issue open for Exercise 3.

## Exercise 2: Plan, approve, then act in Copilot CLI

**Tier:** Paid Copilot plan. GitHub lists Copilot CLI in every plan, Copilot Free included, so this exercise may also run on Copilot Free within its allowance ([Using GitHub Copilot CLI](https://docs.github.com/en/copilot/how-tos/copilot-cli/use-copilot-cli/overview#use-plan-mode)).

This exercise changes only your local clone. In the video, plan mode is interactive: Shift+Tab cycles Copilot CLI into plan mode, or you start with `/plan`. The script below runs the same plan gate in Copilot CLI's programmatic mode, where tool permissions, not good intentions, hold the code until you approve.

1. Plan with file writes and shell commands denied. The plan prints and is saved to `pit-crew/.agent-runs/l01-plan.md`.

   ```shell
   pwsh -NoProfile -File ./gh600/lab/lesson-01-agent-architecture-sdlc/Invoke-L01PlanGate.ps1 -Phase Plan -Clone ./pit-crew
   ```

2. Read the plan against `contract-issue.md`. Delete any step that changes a file outside `src/recalls/` or `src/checkin/`, and save it.
3. Approve by running the build phase. File writes are allowed, shell commands are denied, and `package.json` and `package-lock.json` are write-protected. The script then runs lint, typecheck and the tests itself.

   ```shell
   pwsh -NoProfile -File ./gh600/lab/lesson-01-agent-architecture-sdlc/Invoke-L01PlanGate.ps1 -Phase Implement -Clone ./pit-crew
   ```

4. Check again any time without running Copilot:

   ```shell
   pwsh -NoProfile -File ./gh600/lab/lesson-01-agent-architecture-sdlc/Invoke-L01PlanGate.ps1 -Phase Check -Clone ./pit-crew
   ```

**Look for:** planning changes zero files, and the check reports lint, typecheck and tests as PASS with nothing outside the fence. Then discard this exercise's changes, so Exercise 3 starts from a clean clone:

```shell
git -C ./pit-crew restore .
git -C ./pit-crew clean -fd
```

## Exercise 3: Build an implementation-planner custom agent

In the video, the planner goes in the organization's `.github-private` repository, so every member of the organization gets it. That path needs an organization you own, the video's organization runs Copilot Enterprise, and GitHub marks organization custom agents as public preview ([Preparing to use custom agents in your organization](https://docs.github.com/en/copilot/how-tos/administer-copilot/manage-for-organization/prepare-for-custom-agents)). **Tier for that path:** Org or enterprise admin, watch the video.

The same profile works at repository level in your fork, where only that repository gets it ([Creating custom agents for Copilot cloud agent](https://docs.github.com/en/copilot/how-tos/copilot-on-github/customize-copilot/customize-cloud-agent/create-custom-agents)). **Tier for this path:** Paid Copilot plan.

1. Add the profile to your fork's `main`. GitHub reads repository custom agents from `.github/agents` on the default branch.

   ```shell
   New-Item -ItemType Directory -Force ./pit-crew/.github/agents
   Copy-Item ./gh600/lab/lesson-01-agent-architecture-sdlc/implementation-planner.agent.md ./pit-crew/.github/agents/
   git -C ./pit-crew add .github/agents/implementation-planner.agent.md
   git -C ./pit-crew commit -m "Add the implementation-planner custom agent"
   git -C ./pit-crew push
   ```

2. Open your fork's **Agents** tab at `https://github.com/<your-github-account>/pit-crew/agents`. Choose **implementation-planner** from the agent menu in the prompt box, paste this prompt, and start the task:

   ```text
   Write an implementation plan for the open issue titled "Return 404, not 500, for an unknown VIN". Save the plan as docs/plans/unknown-vin-404.md and open a pull request. Change no application code.
   ```

3. When the session finishes, read its last message. The profile's tools list holds only `read`, `search` and `edit`, so the session may report that it couldn't open a pull request. That's the tools list working. Click **Create pull request** on the session page.
4. List the pull request's files:

   ```shell
   gh pr diff <number> -R <your-github-account>/pit-crew --name-only
   ```

**Look for:** a single Markdown plan under `docs/plans/` and no change under `src/`. If it touched `src/`, drop `edit` from the profile's tools.

## Reset

Run the reset whenever you want to start the lesson again. See what it would change first:

```shell
pwsh -NoProfile -File ./gh600/lab/lesson-01-agent-architecture-sdlc/Reset-PitCrewFork.ps1 -Repo <your-github-account>/pit-crew -Clone ./pit-crew -ReadOnly
```

Then run it without `-ReadOnly` and type `RESET L01`. It closes your open pull requests and issues, deletes branches besides `main`, moves your fork's `main` back to the course's `main` (which removes the Exercise 3 profile), cleans your clone, and finishes with the status check.

[Lesson README](../README.md) | [Lab setup](../../../lab/README.md) | [Course README](../../../README.md)
