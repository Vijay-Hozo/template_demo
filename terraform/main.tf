/**
 * Data sources and locals only. Resources live in bucket.tf and kms.tf.
 */

data "google_project" "current" {
  project_id = var.project_id
}

# Bucket names share one global namespace across all of GCP, so derive a suffix
# rather than asking the user to find one that isn't taken.
resource "random_id" "suffix" {
  byte_length = 4
}

locals {
  name_prefix = "${var.project_name}-${var.environment}"

  bucket_name = coalesce(
    var.bucket_name,
    "${local.name_prefix}-${random_id.suffix.hex}",
  )

  common_labels = merge(
    {
      project     = var.project_name
      environment = var.environment
      managed_by  = "terraform"
      template    = "gcp-gcs-bucket"
    },
    var.labels,
  )

  # The Cloud Storage service agent, which needs permission to use the CMEK key.
  storage_service_agent = "serviceAccount:service-${data.google_project.current.number}@gs-project-accounts.iam.gserviceaccount.com"
}

# Retention policy and versioning are mutually exclusive in GCS.
check "retention_and_versioning_exclusive" {
  assert {
    condition     = !(var.retention_period_days > 0 && var.versioning_enabled)
    error_message = "GCS does not allow a retention policy and object versioning on the same bucket. Choose one."
  }
}
