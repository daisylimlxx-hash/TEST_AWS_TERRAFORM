variable "aws_region" {
  type    = string
  default = "us-east-1"
}
variable "environment" {
  type = string
}
variable "vpc_cidr" {
  type    = string
  default = "10.30.0.0/16"
}
variable "instance_profile_name" {
  type    = string
  default = "LabInstanceProfile"
}
variable "s3_bucket_prefix" {
  type    = string
  default = "assignment-s3-uploads"
}
variable "app_artifact_key" {
  type    = string
  default = "artifacts/poscrm-application.zip"
}
variable "schema_key" {
  type    = string
  default = "db-init/schema.sql"
}
variable "db_username" {
  type    = string
  default = "appadmin"
}
variable "rms_db_name" {
  type    = string
  default = "rmsdb"
}
variable "crm_db_name" {
  type    = string
  default = "crmdb"
}
variable "ec2_instance_type" {
  type    = string
  default = "t3.micro"
}
variable "asg_desired_capacity" {
  type    = number
  default = 1
}
variable "asg_min_size" {
  type    = number
  default = 1
}
variable "asg_max_size" {
  type    = number
  default = 2
}
