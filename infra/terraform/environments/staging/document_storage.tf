locals {
  staging_document_storage_enabled = var.staging_document_storage_backend == "s3"
}

resource "aws_s3_bucket" "document_store" {
  count = local.staging_document_storage_enabled ? 1 : 0

  bucket        = "secure-cloudops-${var.environment}-documents-${var.aws_account_id}-${var.aws_region}"
  force_destroy = false

  tags = {
    Name               = "secure-cloudops-${var.environment}-document-store"
    DataClassification = "RedactedStagingDocuments"
  }
}

resource "aws_s3_bucket_public_access_block" "document_store" {
  count = length(aws_s3_bucket.document_store)

  bucket                  = aws_s3_bucket.document_store[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "document_store" {
  count = length(aws_s3_bucket.document_store)

  bucket = aws_s3_bucket.document_store[0].id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "document_store" {
  count = length(aws_s3_bucket.document_store)

  bucket = aws_s3_bucket.document_store[0].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "document_store" {
  count = length(aws_s3_bucket.document_store)

  bucket = aws_s3_bucket.document_store[0].id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "document_store" {
  count = length(aws_s3_bucket.document_store)

  bucket = aws_s3_bucket.document_store[0].id

  rule {
    id     = "expire-noncurrent-redacted-document-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }

  rule {
    id     = "abort-incomplete-multipart-uploads"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

data "aws_iam_policy_document" "document_store_tls_only" {
  count = length(aws_s3_bucket.document_store)

  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.document_store[0].arn, "${aws_s3_bucket.document_store[0].arn}/*"]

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
}

resource "aws_s3_bucket_policy" "document_store_tls_only" {
  count = length(aws_s3_bucket.document_store)

  bucket = aws_s3_bucket.document_store[0].id
  policy = data.aws_iam_policy_document.document_store_tls_only[0].json
}

data "aws_iam_policy_document" "api_document_store_access" {
  count = var.runtime_enabled && local.staging_document_storage_enabled ? 1 : 0

  statement {
    sid = "WriteAndIssueVersionPinnedReadsForRedactedDocuments"
    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion",
      "s3:PutObject",
    ]
    resources = ["${aws_s3_bucket.document_store[0].arn}/tenants/*/redacted-documents/*"]
  }
}

resource "aws_iam_role_policy" "api_document_store_access" {
  count = var.runtime_enabled && local.staging_document_storage_enabled ? 1 : 0

  name   = "secure-cloudops-${var.environment}-api-document-store-access"
  role   = module.ecs_roles.task_role_names["api"]
  policy = data.aws_iam_policy_document.api_document_store_access[0].json
}
