terraform {
  backend "s3" {
    key = "prod/terraform.tfstate"
    # bucket, region, encrypt, use_lockfile → ../backend.hcl
  }
}
