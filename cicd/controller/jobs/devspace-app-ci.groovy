pipelineJob('devspace-app-ci') {

    description('DevSpace Application CI Pipeline')

    properties {
        pipelineTriggers {
            triggers {
                githubPush()
            }
        }
    }

    definition {
        cpsScm {
            scm {
                git {
                    remote {
                        url('https://github.com/Asma-Chaouch/devspace-app.git')
                        credentials('github-app-read')
                    }

                    branch('*/main')
                }
            }

            scriptPath('Jenkinsfile')
            lightweight(true)
        }
    }
}