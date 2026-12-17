terraform {
  # Partial configuration: bucket, region and key come at init time.
  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
}
