# ── Project & naming ─────────────────────────────────────────────────────────

variable "project_id" {
  description = "GCP project to create the bucket in."
  type        = string
}

variable "project_name" {
  description = "Short name used to prefix every resource."
  type        = string
  default     = "synfra-app"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,18}$", var.project_name))
    error_message = "project_name must be 2-19 characters, start with a lowercase letter, and contain only lowercase letters, digits or hyphens."
  }
}

variable "environment" {
  description = "Deployment environment. Also used in resource names."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "test", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, test, staging, prod."
  }
}

variable "region" {
  description = "Default provider region. The bucket's own placement is var.location."
  type        = string
  default     = "us-central1"
}

variable "labels" {
  description = "Extra labels merged onto every resource."
  type        = map(string)
  default     = {}
}

# ── Bucket ───────────────────────────────────────────────────────────────────

variable "bucket_name" {
  description = "Exact bucket name. Leave null to generate one — GCS bucket names share a single global namespace across all of Google Cloud."
  type        = string
  default     = null

  validation {
    condition = var.bucket_name == null || can(
      regex("^[a-z0-9][a-z0-9._-]{1,61}[a-z0-9]$", var.bucket_name)
    )
    error_message = "bucket_name must be 3-63 characters of lowercase letters, digits, hyphens, underscores or dots."
  }
}

variable "location" {
  description = "Bucket location: a region (us-central1), dual-region (NAM4) or multi-region (US). Cannot be changed after creation."
  type        = string
  default     = "US"
}

variable "storage_class" {
  description = "Default storage class for new objects."
  type        = string
  default     = "STANDARD"

  validation {
    condition     = contains(["STANDARD", "NEARLINE", "COLDLINE", "ARCHIVE"], var.storage_class)
    error_message = "storage_class must be STANDARD, NEARLINE, COLDLINE or ARCHIVE."
  }
}

variable "force_destroy" {
  description = "Allow `terraform destroy` to delete a bucket that still holds objects. Leave false for anything you care about."
  type        = bool
  default     = false
}

# ── Access control ───────────────────────────────────────────────────────────

variable "public_access_prevention" {
  description = "'enforced' blocks making the bucket public at all; 'inherited' defers to the org policy. Keep enforced unless you are deliberately serving public content."
  type        = string
  default     = "enforced"

  validation {
    condition     = contains(["enforced", "inherited"], var.public_access_prevention)
    error_message = "public_access_prevention must be 'enforced' or 'inherited'."
  }
}

variable "reader_members" {
  description = "Principals granted read access, e.g. [\"serviceAccount:app@project.iam.gserviceaccount.com\"]."
  type        = list(string)
  default     = []
}

variable "writer_members" {
  description = "Principals granted read and write access."
  type        = list(string)
  default     = []
}

# ── Data protection ──────────────────────────────────────────────────────────

variable "versioning_enabled" {
  description = "Keep previous versions of every object. Mutually exclusive with a retention policy."
  type        = bool
  default     = true
}

variable "retention_period_days" {
  description = "WORM retention in days — objects cannot be deleted or overwritten until it elapses. Zero disables it. Mutually exclusive with versioning_enabled."
  type        = number
  default     = 0
}

variable "retention_policy_locked" {
  description = "Lock the retention policy. IRREVERSIBLE — the period can then never be shortened and the bucket cannot be deleted until every object ages out."
  type        = bool
  default     = false
}

variable "access_log_bucket" {
  description = "Existing bucket to write access logs into. Null disables logging. Must not be this bucket."
  type        = string
  default     = null
}

# ── Encryption ───────────────────────────────────────────────────────────────

variable "use_cmek" {
  description = "Encrypt with a customer-managed KMS key instead of Google-managed keys. Adds an audit trail and revocable access at ~$1/month per key."
  type        = bool
  default     = false
}

variable "kms_rotation_period" {
  description = "How often the key rotates, as a duration in seconds, e.g. 7776000s for 90 days. Minimum 86400s."
  type        = string
  default     = "7776000s"
}

# ── Lifecycle ────────────────────────────────────────────────────────────────

variable "enable_class_transitions" {
  description = "Move current objects into cheaper storage classes as they age. Leave off for data read often — Nearline and Coldline have minimum storage durations and retrieval fees."
  type        = bool
  default     = false
}

variable "nearline_after_days" {
  description = "Days before an object moves to NEARLINE. Nearline has a 30-day minimum storage duration."
  type        = number
  default     = 30

  validation {
    condition     = var.nearline_after_days >= 30
    error_message = "nearline_after_days should be at least 30 — Nearline bills a 30-day minimum, so moving sooner costs more."
  }
}

variable "coldline_after_days" {
  description = "Days before an object moves to COLDLINE. Coldline has a 90-day minimum storage duration."
  type        = number
  default     = 90

  validation {
    condition     = var.coldline_after_days >= 90
    error_message = "coldline_after_days should be at least 90 — Coldline bills a 90-day minimum."
  }
}

variable "noncurrent_version_expiry_days" {
  description = "Days before a superseded version is deleted."
  type        = number
  default     = 90
}

variable "keep_newer_versions" {
  description = "Always retain at least this many newer versions, regardless of age."
  type        = number
  default     = 3
}
