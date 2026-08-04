output "bucket_name" {
  description = "Name of the bucket."
  value       = google_storage_bucket.main.name
}

output "bucket_url" {
  description = "gs:// URL of the bucket."
  value       = google_storage_bucket.main.url
}

output "bucket_self_link" {
  description = "Self link of the bucket."
  value       = google_storage_bucket.main.self_link
}

output "location" {
  description = "Where the bucket lives. Cannot be changed after creation."
  value       = google_storage_bucket.main.location
}

output "storage_class" {
  description = "Default storage class for new objects."
  value       = google_storage_bucket.main.storage_class
}

output "versioning_enabled" {
  description = "Whether object versioning is active."
  value       = google_storage_bucket.main.versioning[0].enabled
}

output "kms_key_id" {
  description = "CMEK key protecting the bucket, or null when using Google-managed keys."
  value       = var.use_cmek ? google_kms_crypto_key.bucket[0].id : null
}

output "retention_period_days" {
  description = "WORM retention in days, or 0 when no retention policy is set."
  value       = var.retention_period_days
}

output "gsutil_upload_example" {
  description = "Copy a file into the bucket."
  value       = "gcloud storage cp ./example.txt gs://${google_storage_bucket.main.name}/"
}
