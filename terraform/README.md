# RDS for PostgreSQL

A private PostgreSQL instance in its own VPC, with encrypted storage, automated
backups, and a service-managed master password.

```
   ┌──────────────────────────────────────────┐
   │ VPC 10.0.0.0/16 — no IGW, no NAT         │
   │                                          │
   │  ┌─────────────┐      ┌─────────────┐    │
   │  │ data subnet │      │ data subnet │    │
   │  │    AZ-a     │      │    AZ-b     │    │
   │  └──────┬──────┘      └──────┬──────┘    │
   │         └────────┬───────────┘           │
   │              ┌───▼────┐                  │
   │              │  RDS   │  :5432           │
   │              │postgres│  encrypted, gp3  │
   │              └───▲────┘                  │
   │                  │ sg-to-sg              │
   │           ┌──────┴───────┐               │
   │           │ client SG    │  ← attach to  │
   │           └──────────────┘    your app   │
   └──────────────────────────────────────────┘
```

## What it creates

- **VPC** (`vpc.tf`) with two private subnets in different AZs — RDS requires a
  subnet group spanning at least two, even for a single-AZ instance. **No
  internet gateway and no NAT gateway**, because nothing here needs the internet.
- **DB subnet group** across those subnets.
- **Two security groups**: one on the database, and a `client` group you attach
  to whatever needs access.
- **Parameter group** with `rds.force_ssl = 1` and slow-query logging.
- **RDS instance** with encrypted gp3 storage, storage autoscaling, automated
  backups, and CloudWatch log export.
- **Enhanced monitoring role**, only when `monitoring_interval > 0`.

## How access works

Access is granted by **security group membership**, not by CIDR:

```hcl
# In your application's Terraform:
vpc_security_group_ids = [module.database.client_security_group_id]
```

Anything in the `client` group can reach port 5432; nothing else can. This stays
correct as instances come and go, with no CIDR list to maintain.

## The password

There is **no password variable and no password in state**.
`manage_master_user_password = true` hands generation and rotation to RDS, which
stores it in AWS Secrets Manager. Retrieve it with:

```bash
aws secretsmanager get-secret-value \
  --secret-id "$(terraform output -raw master_user_secret_arn)" \
  --query SecretString --output text
```

## Getting started

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # then edit
terraform init
terraform validate
terraform plan
terraform apply
```

`terraform validate` needs no AWS credentials. Expect `apply` to take 5-10
minutes — RDS provisioning is slow.

## Before production

| Setting | Change to | Why |
|---|---|---|
| `multi_az` | `true` | Automatic failover to a standby |
| `deletion_protection` | `true` | Prevents accidental teardown |
| `skip_final_snapshot` | `false` | Keeps a recovery point on destroy |
| `backup_retention_period` | `30` | Longer point-in-time recovery window |
| `performance_insights_enabled` | `true` | Query-level diagnostics |
| `monitoring_interval` | `60` | OS-level metrics |
| Remote state | Uncomment `backend "s3"` in `providers.tf` | Team-safe state with locking |

`environments/prod.tfvars.example` already reflects these.

## Notes

- **`parameter_group_family` must match the major version** of
  `engine_version` — `16.4` goes with `postgres16`. A mismatch fails at apply.
- **`backup_retention_period` cannot be 0** here; the variable validates for
  1-35. Zero silently disables point-in-time recovery.
- `backup_window` and `maintenance_window` must not overlap.
- `apply_immediately = false`, so disruptive changes wait for the maintenance
  window instead of restarting the instance mid-afternoon.
- `db.t4g.micro` does not support Performance Insights. Move to `db.t4g.small`
  or larger before enabling it.
- Because there is no NAT gateway, the instance cannot reach the internet — this
  is correct for a database, but means features needing egress (e.g. some
  extensions) will not work without adding one.

## Cost

At defaults in `us-east-1`: `db.t4g.micro` single-AZ is ~$12/mo, 20 GiB gp3
storage ~$2.30/mo, backups free up to the size of the instance. `multi_az = true`
roughly doubles the compute cost. There is no NAT gateway, which is what keeps
this template cheap compared with the 3-tier one.
