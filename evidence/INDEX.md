# Evidence: DevOps Assignment 3 (fa23-bai-052)

**Mehran Khan, FA23-BAI-052.** Screenshots of my own Jenkins setup, taken on 17 Dec 2026. Every Docker and Jenkins resource uses my registration number `fa23-bai-052`.

Repository: https://github.com/mehranarora/fa23-bai-052-jenkins-assignment

Everything below is also combined, with explanations, in `DevOps-Assignment-3-Submission-FA23-BAI-052.pdf`.

## Task 1: The existing application

| File | Shows |
|---|---|
| `t1-01-portal-empty.png` | The portal: form with name, registration number, title and URL |
| `t1-02-valid-submission-saved-and-listed.png` | Complete details and a valid URL: saved and listed |
| `t1-03-missing-registration-number-rejected.png` | Missing registration number: rejected, nothing saved |
| `t1-04-invalid-url-rejected-not-saved.png` | Invalid URL: rejected, still only 1 saved submission |
| `t1-05-automated-tests-pass-locally.png` | `npm run test:ci`: the required test cases pass |

## Task 2: GitHub repository

| File | Shows |
|---|---|
| `t2-01-github-repository.png` | Repository with the code, tests, Jenkinsfile, receiver, README and Docker files |
| `t2-02-github-commit-history.png` | Commit history, including the deliberate defect and the fix |

## Task 3: Jenkins Controller and Agent setup

| File | Shows |
|---|---|
| `t3-01-jenkins-dashboard.png` | Controller dashboard: the job, and Build Executor Status listing only the Agent |
| `t3-02-nodes-list.png` | Nodes: Built-In Node and Agent `fa23-bai-052-linux` |
| `t3-03-builtin-node-0-executors.png` | Built-In Node configuration: **Number of executors = 0** |
| `t3-04-agent-node-status.png` | Agent `fa23-bai-052-linux` connected |
| `t3-05-agent-node-config.png` | Agent configuration: 1 executor, remote root `/home/jenkins/agent`, labels `fa23-bai-052-linux linux` |
| `t3-06-docker-containers.png` | `docker ps`: Controller and Agent in separate containers |
| `t3-07-docker-cpu-memory-limits.png` | Limits: Controller 1.5 CPU / 2 GiB, Agent 1 CPU / 1 GiB |
| `t3-08-docker-volumes-network.png` | Volumes `fa23-bai-052-jenkins-home`, `fa23-bai-052-agent-workspace`; network `fa23-bai-052-jenkins-network` |
| `t3-09-agent-connected-to-controller-log.png` | Agent log: connects to `fa23-bai-052-jenkins-controller:50000`, "Connected" |

## Task 4: Pipeline automation

| File | Shows |
|---|---|
| `t4-01-pipeline-job-page.png` | Job `fa23-bai-052-assignment-pipeline` with its builds |
| `t4-02-pipeline-job-config.png` | Job configuration: Pipeline script from SCM (GitHub), SCM polling trigger |
| `t4-03-pipeline-stages-graph.png` | Build #3 stages: Checkout → Environment Check → Install Dependencies → Test → Generate Report → Archive Artifacts → Send Report |

## Task 5: Architecture and workflow

| # | Requirement | File |
|---|---|---|
| 1 | Controller and Agent in separate containers | `t3-06-docker-containers.png` |
| 2 | Built-in executors = 0 | `t3-03-builtin-node-0-executors.png` |
| 3 | Agent connected | `t3-04-agent-node-status.png`, `t3-09-agent-connected-to-controller-log.png` |
| 4 | Pipeline runs on the Agent | `t6-02-pass-build1-console.png` ("Running on fa23-bai-052-linux") |
| 5 | Agent workspace has the job's files | `t5-03-agent-workspace-files.png`, `t5-05-workspace-files-browser.png` |
| 6 | Build history and archived artifacts kept | `t5-06-build-history.png`, `t6-06…`, `t6-11…` |
| 7 | Agent stopped, Controller still running | `t5-07-stop-agent-controller-still-running.png`, `t5-08b-agent-offline-nodes.png` |
| 8 | Build waits in the queue | `t5-08-build-waiting-in-queue-dashboard.png` (Build Queue (1), agent offline), `t5-08d-build4-console-waiting-for-agent.png`, `t5-08e-job-page-build4-pending.png` |
| 9 | Agent restarted, queued build runs | `t5-09-restart-agent.png`, `t5-09b-build4-console-ran-after-restart.png` ("is offline" → "Running on fa23-bai-052-linux" → SUCCESS), `t5-09c-dashboard-queue-empty-agent-online.png` |
| 10 | CPU and memory monitoring | `t5-10-docker-stats-resource-monitoring.png` |

> "on built-in" in a stage graph header is the Pipeline's lightweight flyweight coordinator, which always lives on the Controller and does not use an executor. Every stage ran on `fa23-bai-052-linux`.

## Task 6: Passing, failing and corrected builds

| Step | Build | Files |
|---|---|---|
| 1. Working code pushed → success | #1 (started by an SCM change) | `t6-01-pass-build1-summary.png`, `t6-02-pass-build1-console.png` |
| 2–3. Defect pushed (invalid URLs accepted) → failed test, build FAILED | #2 | `t6-03-fail-build2-summary.png`, `t6-04-fail-build2-console.png`, `t6-04b-fail-build2-stages-graph.png`, `t6-05-fail-build2-test-result.png` |
| Report still generated and archived for the failed build | #2 | `t6-06-fail-build2-archived-artifacts.png`, `t6-07-fail-build2-archived-json-report.png` |
| 4. Failed report received by the local receiver | #2 | `t6-13-receiver-log.png` (`report-history/…-failed.json`: 4 passed, 1 failed) |
| 5–6. Fix pushed → success, updated JSON report | #3 | `t6-08-fix-build3-summary.png`, `t6-09-fix-build3-console.png`, `t6-10-fix-build3-test-result.png`, `t6-11-fix-build3-archived-artifacts.png` |
| Latest report on the host | #4 | `t6-15-latest-json-report.png` |

The defect was in `public/validation.js`, `isValidSubmissionUrl`: `return false;` in the `catch` block was changed to `return true;`, then changed back.
