/**
 * An optional customer-managed encryption key (CMEK).
 *
 * GCS always encrypts at rest with Google-managed keys; CMEK adds an independent
 * audit trail, your own rotation schedule, and the ability to make the data
 * unreadable by disabling the key.
 */

resource "google_kms_key_ring" "main" {
  count = var.use_cmek ? 1 : 0

  name     = "kr-${local.name_prefix}-${random_id.suffix.hex}"
  project  = var.project_id
  location = var.location
}

resource "google_kms_crypto_key" "bucket" {
  count = var.use_cmek ? 1 : 0

  name     = "key-${local.name_prefix}"
  key_ring = google_kms_key_ring.main[0].id

  rotation_period = var.kms_rotation_period

  lifecycle {
    # A key ring can never be deleted, and destroying a key makes every object
    # encrypted with it permanently unreadable.
    prevent_destroy = true
  }
}

# Without this the bucket creation fails: the Cloud Storage service agent must be
# able to encrypt and decrypt with the key.
resource "google_kms_crypto_key_iam_member" "storage_agent" {
  count = var.use_cmek ? 1 : 0

  crypto_key_id = google_kms_crypto_key.bucket[0].id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = local.storage_service_agent
}
