# DevSpace — Cloud Infrastructure & Automated CI/CD on AWS

DevSpace is a Cloud and DevOps project that automates infrastructure provisioning, configuration, application deployment, and monitoring on AWS using Terraform, Ansible, Jenkins, and Docker.

The application source code and Jenkinsfile are maintained in the separate [devspace-app repository](https://github.com/Asma-Chaouch/devspace-app).

## 1. Architecture

![DevSpace AWS architecture — initial Blue-Green state, route table and security groups](docs/devspace-architecture.png)


## 2. Technology stack

| Technology | Purpose |
| --- | --- |
| AWS EC2, VPC, ALB, S3 | Cloud compute, networking, traffic routing and remote state |
| Terraform | Declarative infrastructure provisioning and state management |
| Ansible | Repeatable server configuration, application deployment and platform roles |
| Jenkins, JCasC, Job DSL | CI/CD orchestration and reproducible controller configuration |
| GitHub, GHCR | Source control, webhook integration and versioned container image distribution |
| Docker, Docker Compose, Nginx | Containerized services and static application delivery |
| SonarQube | Static code analysis integration |
| Prometheus, Node Exporter, cAdvisor | Infrastructure and container metrics |
| Grafana | Provisioned performance and availability dashboards |
| Bash, AWS CLI, jq, yq, SSH | Bootstrap, validation, configuration generation and lab automation |

## 3. Engineering decisions and lab constraints

The architecture is adapted to a resource-constrained KodeKloud AWS lab with temporary credentials and limited IAM permissions.
The available EC2 instance type in the KodeKloud lab was `t3.micro`, and some AWS IAM operations were restricted.

1. **Run SonarQube locally.** SonarQube requires more memory than the available EC2 instance can provide.
2. **Run containers on EC2 rather than using ECS or EKS.** ECS and EKS are not accessible in the lab due to IAM restrictions, Jenkins Controller, Jenkins Agent, monitoring services, and the web application run in Docker containers on dedicated EC2 instances.
3. **Use public subnets with restrictive Security Groups.** A public NAT Gateway for private-subnet internet access requires an Elastic IP, which the lab does not allow us to allocate. Incoming traffic is restricted by Security Groups; administrative interfaces are accessible through SSH tunnels. The ALB currently exposes HTTP rather than HTTPS for this lab.
4. **Handle restricted target-group attribute modifications.** The lab allows target-group creation and attachment but denies `ModifyTargetGroupAttributes`, which can interrupt Terraform provisioning. [provision_infrastructure.sh](scripts/infrastructure_configuration/provision_infrastructure.sh) verifies the existing target-group configuration and performs controlled Terraform state recovery before retrying the plan.

## 4. Infrastructure and configuration automation

Terraform provisions the AWS infrastructure and stores its state in an encrypted, versioned S3 backend with native state locking. 
Ansible configures the EC2 instances, deploys the platform services, and protects sensitive configuration using Ansible Vault. 
[init.sh](init.sh) orchestrates initialization, local SonarQube, infrastructure provisioning, server configuration, SSH tunnels, and readiness checks.

## 5. CI/CD and Blue-Green deployment

Jenkins is self-hosted and configured using JCasC and Job DSL, with a dedicated agent to execute application jobs.

- **First deployment:** open Jenkins, select `DEPLOYMENT_MODE=simple` in the `devspace-app-ci` job, and run **Build with Parameters**.
- **Subsequent deployments:** each push to the application's `main` branch triggers the automated Blue-Green pipeline through a GitHub webhook.

The pipeline implementation is documented in the [devspace-app repository](https://github.com/Asma-Chaouch/devspace-app).

## 6. Monitoring and observability

Prometheus collects EC2 metrics through Node Exporter and container metrics through cAdvisor. Grafana dashboards display availability, uptime, CPU, memory, disk usage (EC2), and network traffic.

Monitoring is dynamic: Prometheus target files are generated from Terraform outputs and automatically refreshed when a candidate instance is provisioned and after cleanup or rollback.

### Monitoring results

**Initial deployment:** the application and cAdvisor are monitored on `web_instance_a`.

![Initial deployment — application container metrics](docs/monitoring/initial-container-dashboard.png)

**Blue/Green deployment:** five EC2 targets are UP, including both web instances. Both application containers appear in the monitoring dashboard.

![Blue/Green — EC2 availability and resource usage](docs/monitoring/blue-green-infrastructure-dashboard.png)

![Blue/Green — metrics for both application instances](docs/monitoring/blue-green-container-dashboard.png)

**Rollback test:** the candidate `web_instance_b` stops responding to cAdvisor while `web_instance_a` remains UP. [During rollback](docs/monitoring/rollback-in-progress.png). After target refresh, only the restored instance remains in the container dashboard.

![After rollback — original instance monitored](docs/monitoring/after-rollback.png)

**Successful deployment and cleanup:** in a separate test run, the new application instance `web_instance_b` remains monitored after the old instance is removed.

![After cleanup — new instance monitored](docs/monitoring/after-successful-cleanup.png)

These screenshots show monitoring target changes across real lab runs.

## 7. Repository structure

```text
.
├── .gitignore                          # Excludes secrets and generated files
├── cicd/
│   ├── controller/
│   │   ├── dockerfile                  # Builds the Jenkins controller image
│   │   ├── compose.yaml                # Runs the Jenkins controller
│   │   ├── plugins.txt                 # Defines required Jenkins plugins
│   │   ├── jenkins_jcasc.yaml           # Configures Jenkins as code
│   │   └── jobs/
│   │       └── devspace-app-ci.groovy    # Creates the application pipeline job
│   ├── agent/
│   │   ├── dockerfile                  # Installs build and deployment tools
│   │   └── compose.yaml                # Runs the dedicated Jenkins agent
│   └── sonarqube/
│       ├── compose.yaml                # Runs SonarQube locally
│       └── init.sh                     # Initializes project and analysis token
├── configuration/ansible/
│   ├── ansible.cfg                     # Defines Ansible execution settings
│   ├── requirements.yaml               # Declares required Ansible collections
│   ├── site.yaml                       # Configures the base EC2 instances
│   ├── jenkins.yaml                    # Deploys Jenkins controller and agent
│   ├── deploy.yaml                     # Deploys a versioned application image
│   ├── monitoring.yaml                 # Deploys Prometheus and Grafana
│   ├── monitoring_targets.yaml         # Updates Prometheus discovery targets
│   ├── group_vars/
│   │   ├── automation.yaml             # Automation host settings
│   │   ├── cicd.yaml                   # CI/CD host settings
│   │   ├── monitoring.yaml             # Monitoring host settings
│   │   └── servers.yaml                # Shared server connection settings
│   ├── vars/
│   │   └── vault.yaml.example          # Example secret configuration
│   └── roles/
│       ├── common/                     # Installs common system packages
│       ├── docker/                     # Installs Docker and Compose
│       ├── swap/                       # Configures memory swap
│       ├── app_deployment/             # Runs and health-checks the app
│       ├── jenkins/
│       │   ├── jenkins_controller/     # Configures the Jenkins controller
│       │   └── jenkins_agent/          # Registers and deploys the agent
│       └── monitoring/
│           ├── node_exporter/          # Installs EC2 metrics exporter
│           ├── cadvisor/               # Installs container metrics exporter
│           ├── monitoring_stack/       # Deploys the monitoring stack
│           └── targets/                # Synchronizes monitoring target files
├── infrastructure/terraform/
│   ├── bootstrap/
│   │   ├── main.tf                     # Creates the S3 backend bucket
│   │   └── .terraform.lock.hcl          # Locks bootstrap provider versions
│   ├── .terraform.lock.hcl              # Locks infrastructure provider versions
│   ├── backend.tf                      # Configures remote state and locking
│   ├── provider.tf                     # Configures AWS provider and tags
│   ├── versions.tf                     # Defines Terraform/provider requirements
│   ├── network.tf                      # Creates VPC, subnets, IGW and route table
│   ├── compute.tf                      # Provisions EC2 instances
│   ├── data.tf                         # Looks up Ubuntu AMI and EBS key
│   ├── keys.tf                         # Registers EC2 SSH public keys
│   ├── alb.tf                          # Creates ALB, listeners and target groups
│   ├── sg_alb.tf                       # Restricts ALB access
│   ├── sg_cicd.tf                      # Restricts Jenkins controller access
│   ├── sg_automation.tf                # Restricts Jenkins agent access
│   ├── sg_web.tf                       # Restricts application host access
│   ├── sg_monitoring.tf                # Restricts monitoring host access
│   ├── outbound_rules.tf               # Defines Security Group egress rules
│   ├── locals.tf                       # Defines computed infrastructure values
│   ├── variables.tf                    # Defines and validates inputs
│   ├── outputs.tf                      # Exposes infrastructure outputs
│   └── terraform.tfvars.example        # Example lab configuration
├── monitoring/
│   ├── compose.yaml                    # Runs Prometheus and Grafana
│   ├── prometheus/
│   │   └── prometheus.yaml              # Configures scraping and discovery
│   └── grafana/
│       ├── dashboard-src/
│       │   ├── base.json               # Defines dashboard defaults
│       │   ├── definitions/           # Defines infrastructure/container dashboards
│       │   ├── panels/                # Defines reusable metric panels
│       │   └── templates/             # Defines reusable panel templates
│       └── provisioning/
│           ├── dashboards/
│           │   └── provider.yaml       # Loads generated dashboards
│           └── datasources/
│               └── prometheus.yaml     # Configures the Prometheus datasource
├── scripts/
│   ├── initialize_infrastructure.sh    # Orchestrates infrastructure setup
│   ├── configure_ssh.sh                 # Generates SSH aliases and jump settings
│   ├── deploy_platform.sh               # Runs Ansible platform playbooks
│   ├── check_platform.sh                # Checks platform service readiness
│   ├── common_scripts/
│   │   ├── common_directories.sh        # Defines shared repository paths
│   │   └── common_outputs.sh           # Reads Terraform outputs
│   ├── infrastructure_configuration/
│   │   ├── provision_infrastructure.sh # Provisions and recovers infrastructure
│   │   ├── bootstrap.sh                # Bootstraps Ansible and SSH access
│   │   ├── generate_inventory.sh        # Generates dynamic Ansible inventory
│   │   └── sync_ansible.sh              # Transfers configuration to CI/CD host
│   ├── application_ci_configuration/
│   │   ├── start_sonarqube.sh           # Starts local SonarQube
│   │   ├── sonarqube_cleanup.sh         # Cleans up temporary secret variables
│   │   ├── start_tunnels.sh             # Opens local and reverse SSH tunnels
│   │   └── stop_tunnels.sh              # Closes the SSH tunnels
│   ├── deployment/
│   │   ├── load_deployment_config.sh   # Loads deployment state from Terraform
│   │   └── blue_instance_deployment.sh  # Prepares the candidate instance
│   └── monitoring/
│       ├── generate_monitoring_targets.sh # Generates Prometheus target files
│       └── generate_dashboards.sh         # Generates Grafana dashboards
├── docs/
│   ├── devspace-one-page.png           # AWS architecture diagram
│   └── devspace-aws.drawio              # Editable architecture diagram
├── init.sh                             # Initializes the complete platform
└── README.md                          # Project documentation
```

## 8. Getting started

Prerequisites: an authorized AWS lab session with temporary credentials, GitHub/GHCR access, Terraform, AWS CLI, Docker Compose, Ansible, SSH, jq, yq, and curl on the workstation.

1. Prepare the required SSH key pairs for CI/CD, web, monitoring, and deployment. Use matching public-key paths in Terraform, and prepare `~/terraform-public-keys.tar.gz` containing public keys only.
2. Copy [vault.yaml.example](configuration/ansible/vars/vault.yaml.example) to `configuration/ansible/vars/vault.yaml`, complete the required secret values, and encrypt it:

   ```bash
   ansible-vault encrypt configuration/ansible/vars/vault.yaml
   ```

3. Copy [terraform.tfvars.example](infrastructure/terraform/terraform.tfvars.example) to `infrastructure/terraform/terraform.tfvars`. Set `my_ip` to your current public IPv4 address and complete the lab configuration, key paths and GitHub webhook source ranges.
4. Initialize the platform:

   ```bash
   bash init.sh
   ```

5. Open Jenkins at `http://localhost:8080`. Manually add the temporary AWS lab credentials as `aws-lab-credentials` for the application pipeline, configure the GitHub webhook, and run the first deployment using the `simple` parameter.
6. After deployment, access the web application using the ALB DNS name:

   ```bash
   terraform -chdir=infrastructure/terraform output -raw alb_dns_name
   ```

## 9. Limitations and future improvements

1. **Monitoring:** add Blackbox Exporter for external HTTP availability probes and Alertmanager for alert notifications.
2. **Infrastructure CI/CD:** add a dedicated pipeline for Terraform validation, planning and controlled infrastructure changes.
3. **HTTPS:** configure TLS on the Application Load Balancer.

## 10. References

- [DevSpace application repository](https://github.com/Asma-Chaouch/devspace-app)
- KodeKloud hands-on lab — **Build a CI/CD Pipeline From Scratch**
- KodeKloud hands-on lab — **Blue-Green Deployment**
