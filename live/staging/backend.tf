terraform {
  backend "s3" {
    key = "staging/terraform.tfstate"
    # bucket, region, encrypt, use_lockfile → ../backend.hcl
  }
}
