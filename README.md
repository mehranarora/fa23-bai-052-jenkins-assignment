# Assignment Submission Portal: Jenkins CI (fa23-bai-052)

**Student:** Mehran Khan  |  **Reg No:** FA23-BAI-052  |  **Course:** CSC418 DevOps for Cloud Computing

Students submit a link to their assignment. Every push to this repository is tested automatically by a **Jenkins pipeline**. The pipeline runs on a Jenkins **Agent** container, the **Controller** container only schedules it, and every build sends its JSON test report to a receiver on the developer's own computer.

This is the DevOps Lab Midterm project (Node.js + Express + Jest). In this version, Jenkins replaces GitHub Actions for CI. The application itself is unchanged.

> **Note:** the project is written in Node.js, so the *Install Dependencies* stage runs `npm ci` instead of `pip install`, and the report receiver is the project's own Node.js receiver instead of the Flask one. It meets the same rules: it runs outside Docker, listens on `0.0.0.0:5001` and accepts reports at `/report`.

## What is in this repository

| Path | Purpose |
|---|---|
| `src/` | Express server, API and submission storage |
| `public/` | The web page, including validation rules shared with the server |
| `tests/` | Automated tests (Jest + Supertest) |
| `receiver/` | Local report receiver; saves `test-report.json` and `report-history/` |
| `scripts/generate-report.js` | Builds `reports/test-report.json` from the real test results |
| `scripts/send-report.js` | Posts the report to the receiver |
| `Jenkinsfile` | The Jenkins pipeline |
| `docker-compose.yml` | Controller and Agent containers, volumes, network, CPU and memory limits |
| `jenkins/controller/` | Controller image: plugins + Configuration as Code (`casc/jenkins.yaml`) |
| `jenkins/agent/` | Agent image: official inbound agent + Node.js 20 |
| `jenkins/setup.ps1` | Starts the Controller, reads the Agent secret, starts the Agent |

## Architecture

```mermaid
flowchart LR
  GH[GitHub repository] -- SCM polling every ~2 min --> C
  subgraph Docker network fa23-bai-052-jenkins-network
    C[fa23-bai-052-jenkins-controller<br/>0 executors<br/>jobs, queue, history] -- schedules build --> A[fa23-bai-052-jenkins-agent<br/>node fa23-bai-052-linux<br/>1 executor]
  end
  C --- V1[(fa23-bai-052-jenkins-home)]
  A --- V2[(fa23-bai-052-agent-workspace)]
  A -- POST report --> R[Report receiver on host<br/>host.docker.internal:5001/report]
```

| Component | Name |
|---|---|
| Jenkins Controller container | `fa23-bai-052-jenkins-controller` (1.5 CPU, 2 GB RAM) |
| Jenkins Agent container | `fa23-bai-052-jenkins-agent` (1 CPU, 1 GB RAM) |
| Jenkins Agent node name and label | `fa23-bai-052-linux` (also labelled `linux`) |
| Jenkins Pipeline job | `fa23-bai-052-assignment-pipeline` |
| Controller volume | `fa23-bai-052-jenkins-home` |
| Agent workspace volume | `fa23-bai-052-agent-workspace` |
| Docker network | `fa23-bai-052-jenkins-network` |

- **Controller:** manages jobs, the build queue, scheduling, job configuration and build history. Its built-in node has **0 executors**, so it never runs a build itself.
- **Agent:** an inbound agent that connects to the Controller over the Docker network (port 50000). It has 1 executor and its own workspace volume, and it runs every build.

## Requirements

- Windows 11 with Docker Desktop (WSL 2 backend), or Linux with Docker Engine
- Node.js 20 or newer and Git (to run the app and the receiver on the host)

## 1. Run the application

```powershell
npm install
npm start
```

Open http://localhost:3000. Submissions are saved in `data/submissions.json`.

Run the tests:

```powershell
npm test
```

| Test | Expected result |
|---|---|
| Complete details and a valid submission URL | Saved and shown in the list |
| Missing registration number | Rejected with a validation message |
| Invalid submission URL | Rejected and not saved |
| Unsafe `javascript:` link | Rejected and not saved |
| Saved submissions after a restart | Still listed |

## 2. Start the report receiver (before any build)

```powershell
npm run receiver
```

It listens on `http://0.0.0.0:5001/report`. Each report replaces `test-report.json` in this folder, and a dated copy is kept in `report-history/`. If Windows Firewall asks, allow Node.js on private networks so the Agent container can reach it.

## 3. Start Jenkins (Controller + Agent)

```powershell
powershell -ExecutionPolicy Bypass -File jenkins\setup.ps1
```

The script:

1. Creates `.env` with a generated admin password and the repository URL (see `.env.example`). `.env` is not committed.
2. Builds and starts the Controller. Configuration as Code sets 0 built-in executors, creates the Agent node `fa23-bai-052-linux` and creates the job `fa23-bai-052-assignment-pipeline`.
3. Reads the Agent's connection secret from the Controller and saves it in `.env`.
4. Starts the Agent, which connects to the Controller.

Open http://localhost:8080 and sign in with `JENKINS_ADMIN_ID` / `JENKINS_ADMIN_PASSWORD` from `.env`.

To use a different repository: `powershell -ExecutionPolicy Bypass -File jenkins\setup.ps1 -RepoUrl https://github.com/<you>/<repo>.git` (only used when `.env` has no `REPO_URL` yet).

## 4. The pipeline

The job reads the `Jenkinsfile` from the `main` branch. It runs on the Agent (`agent { label 'fa23-bai-052-linux' }`) and checks GitHub for new commits about every 2 minutes (**SCM polling**), so every push starts a build without needing a public URL or a webhook.

| Stage | What it does |
|---|---|
| Checkout | Checks out the revision that triggered the build |
| Environment Check | Prints the job name, build number, Agent name, workspace, Node.js version |
| Install Dependencies | `npm ci` |
| Test | `npm run test:ci` (Jest JSON + JUnit XML). A failed test marks the build **FAILED**, but the later stages still run |
| Generate Report | Builds `reports/test-report.json` from the real results: passed and failed counts, each test, commit, build number, Agent |
| Archive Artifacts | Publishes the JUnit results and archives `reports/**` in Jenkins |
| Send Report | Posts the report to `http://host.docker.internal:5001/report` |

If a stage before *Test* fails (for example `npm ci`), the `post { always }` block still generates, archives and sends a failure report. A report is therefore sent after every build.

## 5. Demonstrations

**Architecture**

```powershell
docker ps --filter name=fa23-bai-052
```

- *Manage Jenkins → Nodes*: Built-In Node shows 0 executors; `fa23-bai-052-linux` is connected.
- A build's console log shows `Running on fa23-bai-052-linux`.
- Workspace files on the Agent:
  ```powershell
  docker exec fa23-bai-052-jenkins-agent ls -la /home/jenkins/agent/workspace/fa23-bai-052-assignment-pipeline
  ```
- Build history and archived artifacts: the job page and each build's *Build Artifacts* / *Test Result* links.

**Queue while the Agent is down**

```powershell
docker stop fa23-bai-052-jenkins-agent
```

Click **Build Now**. The build waits in the *Build Queue* ("Waiting for next available executor on fa23-bai-052-linux") while the Controller keeps running.

```powershell
docker start fa23-bai-052-jenkins-agent
```

The Agent reconnects and the queued build runs.

**Resource usage**

```powershell
docker stats fa23-bai-052-jenkins-controller fa23-bai-052-jenkins-agent
```

**Pass, fail, fix** (with the receiver running)

1. **Pass:** push working code. The build is green and `test-report.json` shows `"status": "passed"`.
2. **Fail:** in `public/validation.js`, inside `isValidSubmissionUrl`, change `return false;` in the `catch` block to `return true;`, then commit and push. The build is red, the *Invalid submission URL* test fails, and the receiver still saves a `"failed"` report.
3. **Fix:** change it back to `return false;`, then commit and push. The build is green again with an updated report.

## Stop or reset

```powershell
docker compose stop
```

```powershell
docker compose down
```

`docker compose down -v` also deletes both volumes, including the Jenkins build history.

## Settings

| Environment variable | Default | Used by |
|---|---|---|
| `PORT` | `3000` | Portal |
| `DATA_FILE` | `data/submissions.json` | Portal |
| `RECEIVER_PORT` | `5001` | Receiver |
| `RECEIVER_HOST` | `0.0.0.0` | Receiver |
| `REPORT_FILE` | `test-report.json` | Receiver |
| `REPORT_URL` | `http://127.0.0.1:5001/report` (`host.docker.internal` in Jenkins) | Send Report stage |
