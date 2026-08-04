/**
 * The bucket, its access model and lifecycle rules.
 */

resource "google_storage_bucket" "main" {
  name     = local.bucket_name
  project  = var.project_id
  location = var.location

  storage_class = var.storage_class

  # Uniform access disables per-object ACLs so IAM is the only access mechanism.
  # It is the single most important setting here: with ACLs enabled, an object
  # can be made public individually and no bucket-level policy will stop it.
  uniform_bucket_level_access = true

  # Blocks making this bucket public even by someone with permission to try.
  public_access_prevention = var.public_access_prevention

  # `terraform destroy` refuses to delete a bucket that still holds objects
  # unless this is true.
  force_destroy = var.force_destroy

  versioning {
    enabled = var.versioning_enabled
  }

  dynamic "encryption" {
    for_each = var.use_cmek ? [1] : []

    content {
      default_kms_key_name = google_kms_crypto_key.bucket[0].id
    }
  }

  # WORM retention. Mutually exclusive with versioning — see the check in main.tf.
  dynamic "retention_policy" {
    for_each = var.retention_period_days > 0 ? [1] : []

    content {
      retention_period = var.retention_period_days * 86400
      # Locking is irreversible and prevents ever shortening the period.
      is_locked = var.retention_policy_locked
    }
  }

  # ── Lifecycle ──

  # Move current objects into cheaper classes as they age.
  dynamic "lifecycle_rule" {
    for_each = var.enable_class_transitions ? [1] : []

    content {
      condition {
        age = var.nearline_after_days
      }

      action {
        type          = "SetStorageClass"
        storage_class = "NEARLINE"
      }
    }
  }

  dynamic "lifecycle_rule" {
    for_each = var.enable_class_transitions ? [1] : []

    content {
      condition {
        age = var.coldline_after_days
      }

      action {
        type          = "SetStorageClass"
        storage_class = "COLDLINE"
      }
    }
  }

  # Age out superseded versions, or versioning grows without bound.
  dynamic "lifecycle_rule" {
    for_each = var.versioning_enabled ? [1] : []

    content {
      condition {
        age                = var.noncurrent_version_expiry_days
        with_state         = "ARCHIVED"
        num_newer_versions = var.keep_newer_versions
      }

      action {
        type = "Delete"
      }
    }
  }

  # Abandoned resumable uploads are billed but invisible.
  lifecycle_rule {
    condition {
      days_since_noncurrent_time = 7
      with_state                 = "ARCHIVED"
    }

    action {
      type = "AbortIncompleteMultipartUpload"
    }
  }

  dynamic "logging" {
    for_each = var.access_log_bucket != null ? [1] : []

    content {
      log_bucket        = var.access_log_bucket
      log_object_prefix = "${local.bucket_name}/"
    }
  }

  labels = local.common_labels

  depends_on = [google_kms_crypto_key_iam_member.storage_agent]
}

# ── Access ───────────────────────────────────────────────────────────────────

# Authoritative IAM bindings would remove every binding not listed here,
# including ones GCP adds itself — `_member` adds without clobbering.
resource "google_storage_bucket_iam_member" "readers" {
  for_each = toset(var.reader_members)

  bucket = google_storage_bucket.main.name
  role   = "roles/storage.objectViewer"
  member = each.value
}

resource "google_storage_bucket_iam_member" "writers" {
  for_each = toset(var.writer_members)

  bucket = google_storage_bucket.main.name
  role   = "roles/storage.objectUser"
  member = each.value
}
