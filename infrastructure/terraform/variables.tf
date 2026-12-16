variable "aws_region" {
  description = "AWS region where resources are created"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name, used to name and tag resources"
  type        = string
  default     = "devspace"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "lab"
}

variable "owner" {
  description = "Project Owner"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.20.0.0/16"
}

variable "subnets" {
  description = "List of subnets to create in the VPC"
  type = map(object({
    cidr_block        = string
    availability_zone = string
  }))
  default = {
    cicd = {
      cidr_block        = "10.20.1.0/24"
      availability_zone = "us-east-1a"
    }
    web_subnet = {
      cidr_block        = "10.20.2.0/24"
      availability_zone = "us-east-1b"
    }
    web_green_subnet = {
      cidr_block        = "10.20.3.0/24"
      availability_zone = "us-east-1c"
    }
  }
}
variable "my_ip" {
  description = "Admin public IP, allowed to SSH"
  type        = string
  # Find your public IP: curl https://checkip.amazonaws.com
}

variable "key_path_cicd" {
  description = "Path to the SSH public key used to access the EC2 instances"
  type        = string
}

variable "key_path_web" {
  description = "Path to the SSH public key used to access the EC2 instances"
  type        = string
}

variable "key_path_monitoring" {
  description = "Path to the SSH public key used to access the EC2 instances"
  type        = string
}

variable "key_path_deploy" {
  description = "Path to the CD SSH public key"
  type        = string
}


variable "provisioned_instances" {
  description = "Application EC2 instances to provision"
  type        = set(string)
  default     = ["web_instance_a"]

  validation {
    condition = (
      var.provisioned_instances == toset(["web_instance_a"]) ||
      var.provisioned_instances == toset(["web_instance_b"]) ||
      var.provisioned_instances == toset(["web_instance_a", "web_instance_b"])
    )

    error_message = "Allowed configurations are web_instance_a, web_instance_b, or both."
  }
}

variable "target_group_instances" {
  description = "Mapping of target groups to application EC2 instances"
  type        = map(string)

  default = {
    blue = "web_instance_a"
  }

  validation {
    condition = alltrue([
      for tg in keys(var.target_group_instances) :
      contains(["blue", "green"], tg)
    ])

    error_message = "Allowed target groups are blue and green."
  }

  validation {
    condition = alltrue([
      for instance in values(var.target_group_instances) :
      contains(var.provisioned_instances, instance)
    ])

    error_message = "Target groups must reference provisioned instances."
  }
}

variable "traffic_weight" {
  description = "Traffic distribution between Blue and Green"

  type = object({
    blue  = number
    green = number
  })

  default = {
    blue  = 100
    green = 0
  }

  validation {
    condition = (
      var.traffic_weight.blue + var.traffic_weight.green == 100 &&
      var.traffic_weight.blue >= 0 &&
      var.traffic_weight.green >= 0 &&
      floor(var.traffic_weight.blue) == var.traffic_weight.blue &&
      floor(var.traffic_weight.green) == var.traffic_weight.green
    )

    error_message = "Traffic weights must be non-negative integers and sum to 100."
  }

  validation {
    condition = (
      (var.traffic_weight.blue == 0 ||
        contains(keys(var.target_group_instances), "blue")) &&
      (var.traffic_weight.green == 0 ||
        contains(keys(var.target_group_instances), "green"))
    )

    error_message = "Traffic must only be routed to target groups with registered instances."
  }
}

variable "github_hook_cidrs" {
  description = "GitHub webhook IPv4 ranges, from https://api.github.com/meta"
  type        = list(string)
}
