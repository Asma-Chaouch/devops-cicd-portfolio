
terraform {
  backend "s3" {
    bucket       = "bucket-devspace-lab-058264544314"
    key          = "lab/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
