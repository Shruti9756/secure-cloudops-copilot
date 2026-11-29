output "network_summary" {
  description = "Non-sensitive IDs for the staging network."

  value = {
    vpc_id             = module.network.vpc_id
    availability_zones = module.network.availability_zones
    public_subnet_ids  = module.network.public_subnet_ids
    private_subnet_ids = module.network.private_subnet_ids
    security_group_ids = module.security_groups.security_group_ids
  }
}

output "container_repository_urls" {
  description = "Private ECR URLs for application images."
  value       = module.container_registry.repository_urls
}

output "ecs_role_arns" {
  description = "IAM role ARNs reserved for staging ECS services."

  value = {
    execution = module.ecs_roles.execution_role_arns
    task      = module.ecs_roles.task_role_arns
  }
}

output "ecs_cluster_summary" {
  description = "Staging ECS cluster and per-service log destinations."

  value = {
    cluster_arn     = module.ecs_cluster.cluster_arn
    cluster_name    = module.ecs_cluster.cluster_name
    log_group_names = module.ecs_cluster.log_group_names
    log_group_arns  = module.ecs_cluster.log_group_arns
  }
}

output "api_task_definition_arn" {
  description = "Staging API task definition; the API service starts with zero running tasks."
  value       = try(aws_ecs_task_definition.api[0].arn, null)
}

output "database_bootstrap_task_definition_arn" {
  description = "One-off staging database bootstrap task definition; Terraform does not run it."
  value       = try(aws_ecs_task_definition.database_bootstrap[0].arn, null)
}

output "worker_task_definition_arn" {
  description = "Staging worker task definition; the worker service starts with zero running tasks."
  value       = try(aws_ecs_task_definition.worker[0].arn, null)
}

output "document_queue_summary" {
  description = "Staging document-processing queue and dead-letter queue addresses."

  value = {
    queue_url = aws_sqs_queue.document_processing.id
    queue_arn = aws_sqs_queue.document_processing.arn
    dlq_url   = aws_sqs_queue.document_processing_dlq.id
    dlq_arn   = aws_sqs_queue.document_processing_dlq.arn
  }
}

output "document_storage_summary" {
  description = "Optional private bucket for redacted staging document text."

  value = try({
    bucket_name = aws_s3_bucket.document_store[0].bucket
    bucket_arn  = aws_s3_bucket.document_store[0].arn
  }, null)
}

output "publisher_task_definition_arn" {
  description = "Staging outbox publisher task definition; the publisher service starts with zero running tasks."
  value       = try(aws_ecs_task_definition.publisher[0].arn, null)
}

output "api_load_balancer" {
  description = "Private API entry identifiers for later CloudFront VPC-origin wiring."

  value = try({
    arn               = aws_lb.api[0].arn
    dns_name          = aws_lb.api[0].dns_name
    target_group_arn  = aws_lb_target_group.api[0].arn
    listener_arn      = aws_lb_listener.api_http[0].arn
    security_group_id = aws_security_group.api_private_alb[0].id
  }, null)
}

output "identity_seed_task_definition_arn" {
  description = "One-off staging identity seed task definition; Terraform does not run it."
  value       = try(aws_ecs_task_definition.identity_seed[0].arn, null)
}
