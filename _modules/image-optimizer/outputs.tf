output "function_name" {
  description = "Image optimizer Lambda function name."
  value       = aws_lambda_function.this.function_name
}

output "function_arn" {
  description = "Image optimizer Lambda function ARN."
  value       = aws_lambda_function.this.arn
}
