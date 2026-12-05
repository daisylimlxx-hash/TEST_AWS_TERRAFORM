terraform {
  backend "s3" {
    bucket         = "assignment-library-243710467576"
    key            = "production/poscrm/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "library-tf-lock"
    encrypt        = true
  }
}
