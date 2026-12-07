terraform {
  backend "s3" {
    key = "global/terraform.tfstate"
    # bucket, region, encrypt, use_lockfile → ../backend.hcl
  }
}
