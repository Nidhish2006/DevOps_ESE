output "backend_bucket" {
  description = "Use as the bucket in the workload S3 backend."
  value       = aws_s3_bucket.state.id
}

output "lock_table" {
  description = "Use as dynamodb_table in the workload S3 backend."
  value       = aws_dynamodb_table.locks.name
}

output "backend_region" {
  description = "Region shared by both backend resources."
  value       = var.region
}
