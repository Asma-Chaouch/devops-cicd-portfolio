pipelineJob('devspace-app-ci') {

    description('DevSpace Application CI Pipeline')


    parameters {
        choiceParam(
            'DEPLOYMENT_MODE',
            ['blue_green', 'simple'],
            'Select the application deployment strategy'
        )
    }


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