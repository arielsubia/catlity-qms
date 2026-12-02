locals {
  # The CloudFront hostname from US-14.3. A custom domain replaces this string.
  app_public_url = "https://du16aw70e7t3w.cloudfront.net"

  common_tags = {
    Project     = "catlity-qms"
    Environment = var.environment
    ManagedBy   = "terraform"
    Owner       = "phil-dev"
  }
}
