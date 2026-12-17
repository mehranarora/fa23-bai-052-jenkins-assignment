// Posts reports/test-report.json to the local report receiver. Inside the
// Jenkins agent container the receiver on the host computer is reached through
// http://host.docker.internal:5001/report.
const fs = require('node:fs');
const path = require('node:path');

const reportFile = path.join(__dirname, '..', 'reports', 'test-report.json');
const receiverUrl = process.env.REPORT_URL || 'http://127.0.0.1:5001/report';
const deliveryAttempts = 5;
const retryDelayMs = 2000;

async function deliverReport(body) {
  let lastProblem;
  for (let attempt = 1; attempt <= deliveryAttempts; attempt += 1) {
    try {
      const response = await fetch(receiverUrl, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body,
      });
      if (response.ok) return;
      lastProblem = `the receiver answered ${response.status}: ${await response.text()}`;
    } catch (error) {
      lastProblem = error.cause?.message ?? error.message;
    }
    if (attempt < deliveryAttempts) await new Promise((resolve) => setTimeout(resolve, retryDelayMs));
  }
  throw new Error(lastProblem);
}

async function main() {
  const body = fs.readFileSync(reportFile, 'utf8');
  const { summary } = JSON.parse(body);

  try {
    await deliverReport(body);
    console.log(`Report (${summary.status.toUpperCase()}, ${summary.passed}/${summary.total} passed) delivered to ${receiverUrl}`);
  } catch (error) {
    console.error(`The report could not be delivered to ${receiverUrl}: ${error.message}. Is the receiver running?`);
    process.exitCode = 1;
  }
}

main();
