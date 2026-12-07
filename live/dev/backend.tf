terraform {
  backend "s3" {
    key = "dev/terraform.tfstate"
    # bucket, region, encrypt, use_lockfile → ../backend.hcl
  }
}
