// Builds reports/test-report.json from Jest's JSON output. The Jenkins pipeline
// runs this after passing and failing tests alike, and it still writes a
// "failed" report when the tests could not run at all.
const fs = require('node:fs');
const path = require('node:path');
const { stripVTControlCharacters } = require('node:util');

const root = path.join(__dirname, '..');
const reportsDirectory = path.join(root, 'reports');
const jestOutputFile = path.join(reportsDirectory, 'test-results.json');
const reportFile = path.join(reportsDirectory, 'test-report.json');

function readJestResults() {
  try {
    return JSON.parse(fs.readFileSync(jestOutputFile, 'utf8'));
  } catch {
    return null;
  }
}

// Jest appends a stack trace to each failure; the report only needs the reason.
function cleanFailureMessage(message) {
  return stripVTControlCharacters(message ?? '').split(/\n\s+at /)[0].trim();
}

function readTests(jestResults) {
  return jestResults.testResults.flatMap((file) => {
    // A test file that crashes before any test starts has no individual results.
    if (file.assertionResults.length === 0) {
      return [{
        name: `Test file could not run: ${path.basename(file.name)}`,
        result: 'failed',
        failureMessage: cleanFailureMessage(file.message),
      }];
    }

    return file.assertionResults.map((test) => ({
      name: test.fullName,
      result: test.status,
      failureMessage: test.failureMessages.length > 0 ? cleanFailureMessage(test.failureMessages.join('\n')) : null,
    }));
  });
}

function buildReport(jestResults, env) {
  const tests = jestResults ? readTests(jestResults) : [];

  // TEST_OUTCOME is set by the pipeline's Test stage: "success" or "failure".
  const testStepFailed = env.TEST_OUTCOME !== undefined && env.TEST_OUTCOME !== 'success';
  if (tests.length === 0 || (testStepFailed && !tests.some((test) => test.result === 'failed'))) {
    tests.push({
      name: 'Test run',
      result: 'failed',
      failureMessage: `The test stage did not complete normally (outcome: ${env.TEST_OUTCOME ?? 'not run'}). See the Jenkins console log.`,
    });
  }

  const passed = tests.filter((test) => test.result === 'passed').length;
  const failed = tests.filter((test) => test.result === 'failed').length;

  return {
    repository: env.GIT_URL ?? 'unknown',
    branch: (env.GIT_BRANCH ?? 'unknown').replace(/^origin\//, ''),
    commitSha: env.GIT_COMMIT ?? 'unknown',
    pipelineRunId: `${env.JOB_NAME ?? 'local'}#${env.BUILD_NUMBER ?? '0'}`,
    pipelineRunUrl: env.BUILD_URL ?? null,
    jobName: env.JOB_NAME ?? null,
    buildNumber: Number(env.BUILD_NUMBER) || null,
    agentName: env.NODE_NAME ?? null,
    executedAt: new Date(jestResults?.startTime ?? Date.now()).toISOString(),
    tests,
    summary: {
      total: tests.length,
      passed,
      failed,
      status: failed === 0 && passed > 0 ? 'passed' : 'failed',
    },
  };
}

const report = buildReport(readJestResults(), process.env);
fs.mkdirSync(reportsDirectory, { recursive: true });
fs.writeFileSync(reportFile, `${JSON.stringify(report, null, 2)}\n`);

const { status, passed, failed, total } = report.summary;
console.log(`Test report: ${status.toUpperCase()} (${total} total, ${passed} passed, ${failed} failed)`);
console.log(`Written to ${path.relative(root, reportFile)}`);
