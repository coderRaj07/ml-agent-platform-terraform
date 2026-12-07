output "arn" {
  description = "Boundary policy ARN."
  value       = aws_iam_policy.this.arn
}

output "name" {
  description = "Boundary policy name."
  value       = aws_iam_policy.this.name
}
