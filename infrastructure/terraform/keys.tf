resource "aws_key_pair" "kp-cicd" {
  key_name   = "${var.project_name}-cicd-key"
  public_key = file(pathexpand(var.key_path_cicd))
}

resource "aws_key_pair" "kp-web" {
  key_name   = "${var.project_name}-web-key"
  public_key = file(pathexpand(var.key_path_web))
}

resource "aws_key_pair" "kp-monitoring" {
  key_name   = "${var.project_name}-monitoring-key"
  public_key = file(pathexpand(var.key_path_monitoring))
}