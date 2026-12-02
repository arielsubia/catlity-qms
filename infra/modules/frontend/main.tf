locals {
  bucket_name       = "${var.project_name}-${var.environment}-frontend"
  use_custom_domain = var.domain_name != ""
  origin_id         = "frontend-s3"
  api_origin_id     = "backend-task"
  forward_api       = var.api_origin_domain != ""
  # Managed-AllViewerExceptHostHeader. The id is the same in every account.
  # Looking it up by name needs cloudfront:ListOriginRequestPolicies, which the
  # deploy group does not have until this module is applied.
  all_viewer_except_host_policy_id = "b689b0a8-53d0-40ab-baf2-68738e2966ac"
}

# --- Private bucket. CloudFront is the only reader. ---

resource "aws_s3_bucket" "frontend" {
  bucket        = local.bucket_name
  force_destroy = var.environment == "dev"

  tags = merge(var.tags, {
    Name = local.bucket_name
  })
}

resource "aws_s3_bucket_server_side_encryption_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# This resource has no tags argument in the AWS provider. The bucket and the
# distribution carry common_tags.
resource "aws_cloudfront_origin_access_control" "frontend" {
  name                              = local.bucket_name
  description                       = "Read ${local.bucket_name} from CloudFront"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# Managed CachingOptimized. Each deploy invalidates /*, so index.html
# does not need its own behavior.
data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

data "aws_cloudfront_cache_policy" "caching_disabled" {
  name = "Managed-CachingDisabled"
}

# React routes have no file in the bucket. This runs only on the S3 behavior,
# so a 404 from /api/* stays a 404. A distribution-wide error page would hide it.
resource "aws_cloudfront_function" "spa_routes" {
  name    = "${var.project_name}-${var.environment}-spa-routes"
  runtime = "cloudfront-js-2.0"
  comment = "Serve index.html for React routes"
  publish = true
  code    = <<-EOT
    function handler(event) {
      var request = event.request;
      var uri = request.uri;
      if (uri === "/" || uri.lastIndexOf(".") > uri.lastIndexOf("/")) {
        return request;
      }
      request.uri = "/index.html";
      return request;
    }
  EOT

  depends_on = [aws_iam_group_policy.deploy]
}

resource "aws_cloudfront_distribution" "frontend" {
  enabled             = true
  is_ipv6_enabled     = true
  comment             = local.bucket_name
  default_root_object = "index.html"
  price_class         = "PriceClass_100"
  aliases             = local.use_custom_domain ? [var.domain_name] : []

  # aliases and viewer_certificate update in place. A later domain does not
  # replace this distribution or the bucket.
  lifecycle {
    precondition {
      condition = (
        (var.domain_name == "" && var.acm_certificate_arn == "") ||
        (var.domain_name != "" && var.acm_certificate_arn != "")
      )
      error_message = "Set domain_name and acm_certificate_arn together, or leave both empty."
    }
  }
  origin {
    domain_name              = aws_s3_bucket.frontend.bucket_regional_domain_name
    origin_id                = local.origin_id
    origin_access_control_id = aws_cloudfront_origin_access_control.frontend.id
  }

  # The task has a public IPv4 and no certificate. CloudFront is the HTTPS
  # endpoint the browser calls. The DNS changes when the task is replaced.
  dynamic "origin" {
    for_each = local.forward_api ? [var.api_origin_domain] : []

    content {
      domain_name = origin.value
      origin_id   = local.api_origin_id

      custom_origin_config {
        http_port              = 8000
        https_port             = 443
        origin_protocol_policy = "http-only"
        origin_ssl_protocols   = ["TLSv1.2"]
        origin_read_timeout    = 60
      }
    }
  }

  dynamic "ordered_cache_behavior" {
    for_each = local.forward_api ? [1] : []

    content {
      path_pattern             = "/api/*"
      target_origin_id         = local.api_origin_id
      viewer_protocol_policy   = "redirect-to-https"
      allowed_methods          = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
      cached_methods           = ["GET", "HEAD"]
      compress                 = true
      cache_policy_id          = data.aws_cloudfront_cache_policy.caching_disabled.id
      origin_request_policy_id = local.all_viewer_except_host_policy_id
    }
  }

  default_cache_behavior {
    target_origin_id       = local.origin_id
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true
    cache_policy_id        = data.aws_cloudfront_cache_policy.caching_optimized.id

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.spa_routes.arn
    }
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  dynamic "viewer_certificate" {
    for_each = local.use_custom_domain ? [] : [1]

    content {
      cloudfront_default_certificate = true
      minimum_protocol_version       = "TLSv1"
    }
  }

  dynamic "viewer_certificate" {
    for_each = local.use_custom_domain ? [1] : []

    content {
      acm_certificate_arn      = var.acm_certificate_arn
      ssl_support_method       = "sni-only"
      minimum_protocol_version = "TLSv1.2_2021"
    }
  }

  tags = merge(var.tags, {
    Name = local.bucket_name
  })
}

data "aws_iam_policy_document" "frontend" {
  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.frontend.arn,
      "${aws_s3_bucket.frontend.arn}/*",
    ]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }

  statement {
    sid       = "AllowCloudFrontRead"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.frontend.arn}/*"]

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [aws_cloudfront_distribution.frontend.arn]
    }
  }
}

resource "aws_s3_bucket_policy" "frontend" {
  bucket = aws_s3_bucket.frontend.id
  policy = data.aws_iam_policy_document.frontend.json

  depends_on = [
    aws_s3_bucket_public_access_block.frontend,
    aws_s3_bucket_ownership_controls.frontend,
  ]
}
