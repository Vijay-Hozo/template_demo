# Cloud Storage Bucket

A private, versioned GCS bucket with uniform IAM access, public access
prevention, and lifecycle rules that keep versioning from growing without bound.

## What it creates

| Resource | Purpose |
|---|---|
| `google_storage_bucket` | The bucket, with uniform access and public access prevention |
| `google_storage_bucket_iam_member` | Reader / writer grants (additive) |
| `google_kms_key_ring` + `crypto_key` | CMEK encryption (optional) |
| `google_kms_crypto_key_iam_member` | Lets the storage service agent use the key |

## Security posture

Three settings here matter more than the rest:

1. **`uniform_bucket_level_access = true`.** This disables per-object ACLs so IAM
   is the *only* access mechanism. It is the most important line in the file: with
   ACLs enabled, an individual object can be made public and no bucket-level
   policy will stop it.
2. **`public_access_prevention = "enforced"`.** Blocks making the bucket public at
   all, even by someone who otherwise has permission to try.
3. **IAM bindings use `_member`, not `_binding`.** An authoritative
   `google_storage_bucket_iam_binding` would remove every binding not listed in
   Terraform — including ones Google adds itself — which is a well-known way to
   break a bucket. `_member` adds without clobbering.

## Versioning vs retention — pick one

GCS does **not** allow object versioning and a retention policy on the same
bucket. A `check` block enforces this at plan time rather than letting the apply
fail:

| | Use when |
|---|---|
| `versioning_enabled = true` | You want to recover overwritten or deleted objects |
| `retention_period_days > 0` | You need WORM compliance — nothing can be deleted until it ages out |

**`retention_policy_locked = true` is irreversible.** Once locked, the period can
never be shortened and the bucket cannot be deleted until every object inside it
has aged past it. That is the point of a lock, but there is no undo.

## Getting started

```bash
gcloud services enable storage.googleapis.com
# only if use_cmek = true:
gcloud services enable cloudkms.googleapis.com

cd terraform
cp terraform.tfvars.example terraform.tfvars   # then edit project_id
terraform init
terraform validate
terraform plan
terraform apply
```

`project_id` is the only input with no default.

## Notes

- **`location` cannot be changed after creation.** Moving data between a region
  and a multi-region means creating a new bucket and copying. Decide before the
  first apply — a multi-region (`US`) costs more but survives a regional outage.
- **Class transitions are off by default.** Nearline bills a **30-day minimum**
  storage duration and Coldline a **90-day** one, plus per-GB retrieval fees. Tier
  data that is genuinely cold; tiering hot data costs *more* than leaving it in
  Standard. The variable validations enforce those minimums.
- **Versioning grows without bound** unless something expires old versions. The
  lifecycle rule combines `age` with `num_newer_versions`, so at least
  `keep_newer_versions` recent versions always survive regardless of age.
- **`force_destroy = false`** means `terraform destroy` fails on a bucket that
  still holds objects. Deliberate; flip it only for throwaway environments.
- **CMEK requires the storage service agent to have key access** before the bucket
  can be created — `google_kms_crypto_key_iam_member.storage_agent` plus a
  `depends_on` handles the ordering. Without it, bucket creation fails with a
  confusing permission error.
- **KMS key rings can never be deleted**, and destroying a crypto key makes every
  object encrypted with it permanently unreadable. Hence `prevent_destroy` on the
  key.
- `access_log_bucket` must be a *different* bucket, or logging writes recurse.

## Before production

| Setting | Change to | Why |
|---|---|---|
| `location` | `NAM4` or `US` | Dual/multi-region survives a regional outage |
| `use_cmek` | `true` | Independent audit trail and revocable access |
| `access_log_bucket` | a dedicated log bucket | Audit trail of every request |
| `retention_policy_locked` | `true` (WORM buckets only) | Compliance — **irreversible** |
| Remote state | Uncomment `backend "gcs"` in `providers.tf` | Team-safe state with locking |

## Cost

At defaults: Standard multi-region storage is ~$0.026/GB/month, Standard regional
~$0.020/GB/month; Class A operations ~$0.005 per 1,000. An empty bucket is free.
A CMEK key adds ~$1/month plus $0.03 per 10,000 operations.

**Versioning bills retained versions at the full rate** — a 90-day window on a
high-churn bucket can quietly multiply your storage bill, which is exactly what
the noncurrent-version lifecycle rule is there to prevent.
