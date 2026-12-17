// CI pipeline for the Assignment Submission Portal.
// Runs only on the Jenkins Agent (label fa23-bai-052-linux); the Controller has
// 0 executors, so it schedules the build but never runs it.
pipeline {
    agent { label 'fa23-bai-052-linux' }

    // Check GitHub for new commits about every 2 minutes (SCM polling).
    triggers {
        pollSCM('H/2 * * * *')
    }

    options {
        skipDefaultCheckout(true)   // the Checkout stage below does it explicitly
        timestamps()
        timeout(time: 15, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '50'))
        disableConcurrentBuilds()
    }

    environment {
        // The report receiver runs on the host computer, outside Docker.
        REPORT_URL = 'http://host.docker.internal:5001/report'
    }

    stages {
        stage('Checkout') {
            steps {
                // Gets the exact revision that triggered this build.
                script {
                    def scmVars = checkout scm
                    // An explicit checkout does not set these automatically.
                    env.GIT_COMMIT = scmVars.GIT_COMMIT
                    env.GIT_BRANCH = scmVars.GIT_BRANCH
                    env.GIT_URL = scmVars.GIT_URL
                }
                sh 'git log -1 --format="Commit %H by %an: %s"'
            }
        }

        stage('Environment Check') {
            steps {
                echo "Job name     : ${env.JOB_NAME}"
                echo "Build number : ${env.BUILD_NUMBER}"
                echo "Agent name   : ${env.NODE_NAME}"
                echo "Workspace    : ${env.WORKSPACE}"
                sh '''
                    echo "Container    : $(hostname)"
                    echo "Node.js      : $(node --version)"
                    echo "npm          : $(npm --version)"
                '''
            }
        }

        stage('Install Dependencies') {
            steps {
                sh 'npm ci --no-audit --no-fund'
            }
        }

        stage('Test') {
            steps {
                script {
                    sh 'rm -rf reports && mkdir -p reports'
                    def exitCode = sh(script: 'npm run test:ci', returnStatus: true)
                    env.TEST_OUTCOME = exitCode == 0 ? 'success' : 'failure'
                    if (exitCode != 0) {
                        // Marks the stage and the build as FAILED but lets the
                        // report, archive and send stages still run.
                        catchError(buildResult: 'FAILURE', stageResult: 'FAILURE') {
                            error("Automated tests failed (exit code ${exitCode})")
                        }
                    }
                }
            }
        }

        stage('Generate Report') {
            steps {
                sh 'node scripts/generate-report.js'
                sh 'cat reports/test-report.json'
            }
        }

        stage('Archive Artifacts') {
            steps {
                junit allowEmptyResults: true, testResults: 'reports/junit.xml'
                archiveArtifacts artifacts: 'reports/**', allowEmptyArchive: true, fingerprint: true
            }
        }

        stage('Send Report') {
            steps {
                // A delivery problem never hides a test failure: the build is
                // only downgraded to UNSTABLE if it would otherwise be green.
                catchError(buildResult: 'UNSTABLE', stageResult: 'FAILURE') {
                    sh 'node scripts/send-report.js'
                }
                script { env.REPORT_SENT = 'true' }
            }
        }
    }

    post {
        always {
            script {
                // If an earlier stage (for example Install Dependencies) failed,
                // the report stages were skipped. Still report the failed build.
                if (env.REPORT_SENT != 'true') {
                    echo 'Report stages were skipped, sending a failure report now.'
                    sh 'node scripts/generate-report.js || true'
                    archiveArtifacts artifacts: 'reports/**', allowEmptyArchive: true
                    sh 'node scripts/send-report.js || true'
                }
            }
            echo "Build ${env.BUILD_NUMBER} finished with result ${currentBuild.currentResult} on ${env.NODE_NAME}"
        }
    }
}
